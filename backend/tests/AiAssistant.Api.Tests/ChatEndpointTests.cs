using System.Net;
using System.Net.Http.Json;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.Json;
using AiAssistant.Api.Chat;
using AiAssistant.Api.Gemini;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;

namespace AiAssistant.Api.Tests;

public class ChatEndpointTests
{
    private static readonly object HelloRequest = new { messages = new[] { new { role = "user", text = "Hi" } } };

    [Fact]
    public async Task Streams_deltas_then_done()
    {
        using var http = CreateClient(new FakeGeminiClient("قطة", " نايمة"));

        var response = await http.PostAsJsonAsync("/api/chat/stream", HelloRequest);

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal("text/event-stream", response.Content.Headers.ContentType?.MediaType);
        var events = await ReadEventsAsync(response);
        Assert.Equal(["delta", "delta", "done"], events.Select(e => e.GetProperty("type").GetString()));
        Assert.Equal("قطة", events[0].GetProperty("text").GetString());
        Assert.Equal(" نايمة", events[1].GetProperty("text").GetString());
    }

    [Fact]
    public async Task Sends_one_error_event_when_gemini_fails()
    {
        using var http = CreateClient(new FakeGeminiClient(GeminiException.FromStatus(HttpStatusCode.TooManyRequests)));

        var response = await http.PostAsJsonAsync("/api/chat/stream", HelloRequest);

        var error = Assert.Single(await ReadEventsAsync(response));
        Assert.Equal("error", error.GetProperty("type").GetString());
        Assert.Contains("busy", error.GetProperty("message").GetString());
    }

    [Fact]
    public async Task Keeps_text_already_sent_when_gemini_fails_mid_reply()
    {
        using var http = CreateClient(new FakeGeminiClient(GeminiException.Unavailable(), "Hello"));

        var events = await ReadEventsAsync(await http.PostAsJsonAsync("/api/chat/stream", HelloRequest));

        Assert.Equal(["delta", "error"], events.Select(e => e.GetProperty("type").GetString()));
    }

    [Fact]
    public async Task An_empty_reply_is_an_error()
    {
        using var http = CreateClient(new FakeGeminiClient());

        var events = await ReadEventsAsync(await http.PostAsJsonAsync("/api/chat/stream", HelloRequest));

        Assert.Equal("error", Assert.Single(events).GetProperty("type").GetString());
    }

    [Fact]
    public async Task Invalid_request_returns_400_with_a_message()
    {
        using var http = CreateClient(new FakeGeminiClient("unused"));

        var response = await http.PostAsJsonAsync("/api/chat/stream", new { messages = Array.Empty<object>() });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.False(string.IsNullOrEmpty(await ReadMessageAsync(response)));
    }

    [Fact]
    public async Task Malformed_json_returns_400()
    {
        using var http = CreateClient(new FakeGeminiClient("unused"));

        var response = await http.PostAsync(
            "/api/chat/stream", new StringContent("{ nope", Encoding.UTF8, "application/json"));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Body_over_the_limit_returns_413()
    {
        using var http = CreateClient(new FakeGeminiClient("unused"), ("Chat:MaxRequestBytes", "100"));
        var bigRequest = new { messages = new[] { new { role = "user", text = new string('a', 500) } } };

        var response = await http.PostAsJsonAsync("/api/chat/stream", bigRequest);

        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, response.StatusCode);
        Assert.Contains("too large", await ReadMessageAsync(response));
    }

    [Fact]
    public async Task Too_many_requests_returns_429()
    {
        using var http = CreateClient(new FakeGeminiClient("ok"), ("Chat:RequestsPerMinute", "2"));

        await http.PostAsJsonAsync("/api/chat/stream", HelloRequest);
        await http.PostAsJsonAsync("/api/chat/stream", HelloRequest);
        var third = await http.PostAsJsonAsync("/api/chat/stream", HelloRequest);

        Assert.Equal(HttpStatusCode.TooManyRequests, third.StatusCode);
        Assert.Contains("Too many requests", await ReadMessageAsync(third));
    }

    [Fact]
    public async Task Health_reports_the_key_without_revealing_it()
    {
        using var http = CreateClient(new FakeGeminiClient(), ("Gemini:ApiKey", "secret-key-xyz"));

        var response = await http.GetAsync("/health");
        var body = await response.Content.ReadAsStringAsync();

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.DoesNotContain("secret-key-xyz", body);
        Assert.True(JsonDocument.Parse(body).RootElement.GetProperty("keyConfigured").GetBoolean());
    }

    private static HttpClient CreateClient(IGeminiClient gemini, params (string Key, string Value)[] settings)
    {
        var factory = new WebApplicationFactory<Program>().WithWebHostBuilder(host =>
        {
            foreach (var (key, value) in settings)
            {
                host.UseSetting(key, value);
            }

            host.ConfigureServices(services => services.AddSingleton(gemini));
        });
        return factory.CreateClient();
    }

    private static async Task<List<JsonElement>> ReadEventsAsync(HttpResponseMessage response)
    {
        var body = await response.Content.ReadAsStringAsync();
        return body
            .Split("\n\n", StringSplitOptions.RemoveEmptyEntries)
            .Select(block => block.Trim())
            .Where(block => block.StartsWith("data: ", StringComparison.Ordinal))
            .Select(block => JsonDocument.Parse(block["data: ".Length..]).RootElement.Clone())
            .ToList();
    }

    private static async Task<string?> ReadMessageAsync(HttpResponseMessage response)
    {
        using var document = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return document.RootElement.GetProperty("message").GetString();
    }

    /// <summary>Yields the given texts, then throws <paramref name="failAtEnd"/> if one is set.</summary>
    private sealed class FakeGeminiClient(GeminiException? failAtEnd, params string[] texts) : IGeminiClient
    {
        public FakeGeminiClient(params string[] texts) : this(null, texts)
        {
        }

        public async IAsyncEnumerable<string> StreamAsync(
            IReadOnlyList<ChatMessageDto> messages,
            [EnumeratorCancellation] CancellationToken cancellationToken,
            string? systemPrompt = null)
        {
            foreach (var text in texts)
            {
                await Task.Yield();
                yield return text;
            }

            if (failAtEnd is not null)
            {
                throw failAtEnd;
            }
        }
    }
}
