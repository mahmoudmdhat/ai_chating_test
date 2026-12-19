using System.Net;
using System.Net.Http.Json;
using System.Runtime.CompilerServices;
using System.Text.Json;
using AiAssistant.Api.Chat;
using AiAssistant.Api.Gemini;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;

namespace AiAssistant.Api.Tests;

public class TranscribeEndpointTests
{
    private static readonly string Wav = Convert.ToBase64String(new byte[1_000]);

    private static object Request(string mimeType = "audio/wav", string? base64 = null) =>
        new { audio = new { mimeType, base64 = base64 ?? Wav } };

    [Fact]
    public async Task Returns_the_text_trimmed()
    {
        var gemini = new FakeGeminiClient(" عايز أعمل", " deploy للـ backend\n");
        using var http = CreateClient(gemini);

        var response = await http.PostAsJsonAsync("/api/transcribe", Request());

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal("عايز أعمل deploy للـ backend", await ReadAsync(response, "text"));
    }

    [Fact]
    public async Task Sends_the_recording_with_the_transcription_prompt()
    {
        var gemini = new FakeGeminiClient("hi");
        using var http = CreateClient(gemini, ("Transcribe:Prompt", "transcribe-prompt"));

        await http.PostAsJsonAsync("/api/transcribe", Request());

        Assert.Equal("transcribe-prompt", gemini.SystemPrompt);
        var message = Assert.Single(gemini.Messages!);
        Assert.Equal("user", message.Role);
        Assert.Equal("audio/wav", message.Image?.MimeType);
        Assert.Equal(Wav, message.Image?.Base64);
    }

    [Theory]
    [InlineData]
    [InlineData("[no speech]")]
    [InlineData("[No Speech]\n")]
    public async Task No_speech_returns_empty_text(params string[] reply)
    {
        using var http = CreateClient(new FakeGeminiClient(reply));

        var response = await http.PostAsJsonAsync("/api/transcribe", Request());

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal("", await ReadAsync(response, "text"));
    }

    [Theory]
    [InlineData("audio/wav", "")]           // empty
    [InlineData("image/png", null)]         // not audio
    [InlineData("audio/wav", "not base64!")] // broken
    public async Task Bad_recording_returns_400(string mimeType, string? base64)
    {
        using var http = CreateClient(new FakeGeminiClient("unused"));

        var response = await http.PostAsJsonAsync("/api/transcribe", Request(mimeType, base64));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.False(string.IsNullOrEmpty(await ReadAsync(response, "message")));
    }

    [Fact]
    public async Task Missing_audio_returns_400()
    {
        using var http = CreateClient(new FakeGeminiClient("unused"));

        var response = await http.PostAsJsonAsync("/api/transcribe", new { });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Too_long_recording_returns_413()
    {
        using var http = CreateClient(new FakeGeminiClient("unused"), ("Transcribe:MaxAudioBytes", "500"));

        var response = await http.PostAsJsonAsync("/api/transcribe", Request());

        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, response.StatusCode);
    }

    [Fact]
    public async Task Gemini_failure_returns_502_with_a_safe_message()
    {
        using var http = CreateClient(new FakeGeminiClient(GeminiException.FromStatus(HttpStatusCode.TooManyRequests)));

        var response = await http.PostAsJsonAsync("/api/transcribe", Request());

        Assert.Equal(HttpStatusCode.BadGateway, response.StatusCode);
        Assert.Contains("busy", await ReadAsync(response, "message"));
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

    private static async Task<string?> ReadAsync(HttpResponseMessage response, string property)
    {
        using var document = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return document.RootElement.GetProperty(property).GetString();
    }

    /// <summary>Remembers what it was asked; yields the texts, then throws <paramref name="fail"/> if set.</summary>
    private sealed class FakeGeminiClient(GeminiException? fail, params string[] texts) : IGeminiClient
    {
        public FakeGeminiClient(params string[] texts) : this(null, texts)
        {
        }

        public IReadOnlyList<ChatMessageDto>? Messages { get; private set; }

        public string? SystemPrompt { get; private set; }

        public async IAsyncEnumerable<string> StreamAsync(
            IReadOnlyList<ChatMessageDto> messages,
            [EnumeratorCancellation] CancellationToken cancellationToken,
            string? systemPrompt = null)
        {
            Messages = messages;
            SystemPrompt = systemPrompt;
            foreach (var text in texts)
            {
                await Task.Yield();
                yield return text;
            }

            if (fail is not null)
            {
                throw fail;
            }
        }
    }
}
