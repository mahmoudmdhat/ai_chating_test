using System.Net.Http.Json;
using System.Runtime.CompilerServices;
using AiAssistant.Api.Chat;
using Microsoft.Extensions.Options;

namespace AiAssistant.Api.Gemini;

/// <summary>Calls Gemini's <c>streamGenerateContent?alt=sse</c> and yields the reply text as it arrives.</summary>
public sealed class GeminiClient(HttpClient http, IOptions<GeminiOptions> options, ILogger<GeminiClient> logger)
    : IGeminiClient
{
    private const string ApiKeyHeader = "x-goog-api-key";
    private const int MaxLoggedErrorChars = 500;

    private readonly GeminiOptions _options = options.Value;

    public async IAsyncEnumerable<string> StreamAsync(
        IReadOnlyList<ChatMessageDto> messages,
        [EnumeratorCancellation] CancellationToken cancellationToken,
        string? systemPrompt = null)
    {
        if (!_options.HasApiKey)
        {
            logger.LogError("Gemini API key is missing. Set GEMINI_API_KEY or the Gemini:ApiKey user-secret.");
            throw GeminiException.NotConfigured();
        }

        using var response = await SendAsync(messages, systemPrompt ?? _options.SystemPrompt, cancellationToken);
        using var reader = new StreamReader(await ReadBodyAsync(response, cancellationToken));

        while (await ReadLineAsync(reader, cancellationToken) is { } line)
        {
            foreach (var text in GeminiSseParser.ParseLine(line))
            {
                yield return text;
            }
        }
    }

    private async Task<HttpResponseMessage> SendAsync(
        IReadOnlyList<ChatMessageDto> messages, string systemPrompt, CancellationToken cancellationToken)
    {
        // The key goes in a header, never in the URL, so it can't leak into logs or proxies.
        using var request = new HttpRequestMessage(
            HttpMethod.Post, $"models/{Uri.EscapeDataString(_options.Model)}:streamGenerateContent?alt=sse")
        {
            Content = JsonContent.Create(GeminiRequestBuilder.Build(messages, systemPrompt)),
        };
        request.Headers.Add(ApiKeyHeader, _options.ApiKey);

        HttpResponseMessage response;
        try
        {
            // ResponseHeadersRead: start reading as soon as headers arrive, don't wait for the whole reply.
            response = await http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
        }
        catch (Exception ex) when (IsNetworkFailure(ex, cancellationToken))
        {
            logger.LogWarning(ex, "Gemini request failed before a response.");
            throw GeminiException.Unavailable();
        }

        if (response.IsSuccessStatusCode)
        {
            return response;
        }

        using (response)
        {
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            logger.LogWarning(
                "Gemini returned {StatusCode}: {Body}",
                (int)response.StatusCode,
                body.Length > MaxLoggedErrorChars ? body[..MaxLoggedErrorChars] : body);
            throw GeminiException.FromResponse(response.StatusCode, body);
        }
    }

    private async Task<Stream> ReadBodyAsync(HttpResponseMessage response, CancellationToken cancellationToken)
    {
        try
        {
            return await response.Content.ReadAsStreamAsync(cancellationToken);
        }
        catch (Exception ex) when (IsNetworkFailure(ex, cancellationToken))
        {
            logger.LogWarning(ex, "Gemini stream could not be opened.");
            throw GeminiException.Unavailable();
        }
    }

    private async Task<string?> ReadLineAsync(StreamReader reader, CancellationToken cancellationToken)
    {
        try
        {
            return await reader.ReadLineAsync(cancellationToken);
        }
        catch (Exception ex) when (IsNetworkFailure(ex, cancellationToken))
        {
            logger.LogWarning(ex, "Gemini stream broke in the middle of a reply.");
            throw GeminiException.Unavailable();
        }
    }

    /// <summary>A network error or an HttpClient timeout. A cancel from the caller (Stop) is not a failure.</summary>
    private static bool IsNetworkFailure(Exception ex, CancellationToken cancellationToken) => ex switch
    {
        HttpRequestException or IOException => true,
        OperationCanceledException => !cancellationToken.IsCancellationRequested,
        _ => false,
    };
}
