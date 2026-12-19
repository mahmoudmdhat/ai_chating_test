using System.Text.Json;
using AiAssistant.Api.Chat;
using AiAssistant.Api.Gemini;
using Microsoft.Extensions.Options;

namespace AiAssistant.Api.Transcribe;

/// <summary>
/// <c>POST /api/transcribe</c>: the app sends a recording, Gemini detects the language,
/// writes down what was said and tidies it, and the app puts the text in the input field.
/// </summary>
public static class TranscribeEndpoints
{
    private static readonly HashSet<string> AllowedAudioTypes =
    [
        "audio/wav", "audio/x-wav", "audio/mp4", "audio/m4a", "audio/aac",
        "audio/mpeg", "audio/mp3", "audio/ogg", "audio/flac",
    ];

    /// <summary>What Gemini is asked, next to the recording. The system prompt says how.</summary>
    private const string Instruction = "Transcribe the speech in this audio, if there is any.";

    public static IEndpointRouteBuilder MapTranscribeEndpoints(this IEndpointRouteBuilder app)
    {
        // Shares the chat rate limit: both spend the same Gemini quota.
        app.MapPost("/api/transcribe", TranscribeAsync).RequireRateLimiting(ChatEndpoints.RateLimitPolicy);
        return app;
    }

    private static async Task<IResult> TranscribeAsync(
        HttpContext http,
        IGeminiClient gemini,
        IOptions<TranscribeOptions> options,
        ILoggerFactory loggerFactory)
    {
        var cancellationToken = http.RequestAborted;
        var maxAudioBytes = options.Value.MaxAudioBytes;

        // base64 is 4/3 of the bytes; leave room for the JSON around it.
        if (http.Request.ContentLength > Base64Length(maxAudioBytes) + 1_000)
        {
            return TooLarge();
        }

        if (!http.Request.HasJsonContentType())
        {
            return Error("Send the request as JSON.", StatusCodes.Status415UnsupportedMediaType);
        }

        TranscribeRequest? request;
        try
        {
            request = await http.Request.ReadFromJsonAsync<TranscribeRequest>(cancellationToken);
        }
        catch (JsonException)
        {
            return Error("The request body is not valid JSON.", StatusCodes.Status400BadRequest);
        }
        catch (BadHttpRequestException ex) when (ex.StatusCode == StatusCodes.Status413PayloadTooLarge)
        {
            return TooLarge();
        }

        if (Validate(request?.Audio, maxAudioBytes) is { } error)
        {
            return error;
        }

        try
        {
            var message = new ChatMessageDto(ChatRoles.User, Instruction, request!.Audio);
            var parts = new List<string>();
            await foreach (var text in gemini.StreamAsync([message], cancellationToken, options.Value.Prompt))
            {
                parts.Add(text);
            }

            // Empty text is a valid answer: the recording had no speech. The app says so.
            var transcript = string.Concat(parts).Trim();
            if (transcript.Contains(TranscribeOptions.NoSpeech, StringComparison.OrdinalIgnoreCase))
            {
                transcript = "";
            }

            return Results.Ok(new { text = transcript });
        }
        catch (GeminiException ex)
        {
            return Error(ex.Message, StatusCodes.Status502BadGateway);
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            return Results.Empty; // the app gave up waiting
        }
        catch (Exception ex)
        {
            loggerFactory.CreateLogger(typeof(TranscribeEndpoints))
                .LogError(ex, "Unexpected error while transcribing.");
            return Error("Something went wrong. Try again.", StatusCodes.Status500InternalServerError);
        }
    }

    private static IResult? Validate(MediaDto? audio, int maxAudioBytes)
    {
        if (audio is null || string.IsNullOrEmpty(audio.Base64))
        {
            return Error("Send a recording in \"audio\".", StatusCodes.Status400BadRequest);
        }

        if (audio.MimeType is null || !AllowedAudioTypes.Contains(audio.MimeType))
        {
            return Error("Recordings must be WAV, M4A, AAC, MP3, OGG or FLAC.", StatusCodes.Status400BadRequest);
        }

        // Check the length before decoding, so a huge string is never decoded.
        if (audio.Base64.Length > Base64Length(maxAudioBytes))
        {
            return TooLarge();
        }

        var buffer = new byte[audio.Base64.Length * 3 / 4];
        if (!Convert.TryFromBase64String(audio.Base64, buffer, out var decoded) || decoded == 0)
        {
            return Error("The recording is not valid base64.", StatusCodes.Status400BadRequest);
        }

        return null;
    }

    private static long Base64Length(int bytes) => (bytes + 2L) / 3 * 4;

    private static IResult TooLarge() =>
        Error("The recording is too long. Keep it under a minute.", StatusCodes.Status413PayloadTooLarge);

    private static IResult Error(string message, int statusCode) =>
        Results.Json(new { message }, statusCode: statusCode);
}
