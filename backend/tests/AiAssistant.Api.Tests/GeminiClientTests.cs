using System.Net;
using System.Text;
using AiAssistant.Api.Chat;
using AiAssistant.Api.Gemini;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace AiAssistant.Api.Tests;

public class GeminiClientTests
{
    private const string ApiKey = "test-key-123";
    private static readonly ChatMessageDto[] Messages = [new("user", "Hi")];

    [Fact]
    public async Task Sends_the_key_in_a_header_and_never_in_the_url()
    {
        var handler = new StubHandler(_ => Sse("""{"candidates":[{"content":{"parts":[{"text":"Hi"}]}}]}"""));
        var client = CreateClient(handler);

        await client.StreamAsync(Messages, CancellationToken.None).ToListAsync();

        var request = Assert.Single(handler.Requests);
        Assert.Equal(ApiKey, Assert.Single(request.Headers.GetValues("x-goog-api-key")));
        Assert.DoesNotContain(ApiKey, request.RequestUri!.ToString());
        Assert.Equal(
            "https://gemini.test/v1beta/models/gemini-test:streamGenerateContent?alt=sse",
            request.RequestUri.ToString());
    }

    [Fact]
    public async Task Yields_text_from_every_chunk_in_order()
    {
        var handler = new StubHandler(_ => Sse(
            """{"candidates":[{"content":{"parts":[{"text":"قطة"}]}}]}""",
            """{"candidates":[{"content":{"parts":[{"text":"x","thought":true},{"text":" نايمة"}]}}]}"""));

        var texts = await CreateClient(handler).StreamAsync(Messages, CancellationToken.None).ToListAsync();

        Assert.Equal(["قطة", " نايمة"], texts);
    }

    [Theory]
    [InlineData(HttpStatusCode.TooManyRequests, "busy")]
    [InlineData(HttpStatusCode.Forbidden, "not configured")]
    [InlineData(HttpStatusCode.BadRequest, "could not process")]
    [InlineData(HttpStatusCode.InternalServerError, "unavailable")]
    public async Task Maps_upstream_errors_to_safe_messages(HttpStatusCode status, string expected)
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(status)
        {
            Content = new StringContent("""{"error":{"message":"internal detail key=test-key-123"}}"""),
        });

        var ex = await Assert.ThrowsAsync<GeminiException>(
            () => CreateClient(handler).StreamAsync(Messages, CancellationToken.None).ToListAsync().AsTask());

        Assert.Contains(expected, ex.Message, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("internal detail", ex.Message);
        Assert.DoesNotContain(ApiKey, ex.Message);
    }

    [Fact]
    public async Task Invalid_key_400_is_reported_as_not_configured()
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.BadRequest)
        {
            Content = new StringContent(
                """{"error":{"code":400,"status":"INVALID_ARGUMENT","details":[{"reason":"API_KEY_INVALID"}]}}"""),
        });

        var ex = await Assert.ThrowsAsync<GeminiException>(
            () => CreateClient(handler).StreamAsync(Messages, CancellationToken.None).ToListAsync().AsTask());

        Assert.Contains("not configured", ex.Message);
    }

    [Fact]
    public async Task Network_failure_becomes_unavailable()
    {
        var handler = new StubHandler(_ => throw new HttpRequestException("connection refused"));

        var ex = await Assert.ThrowsAsync<GeminiException>(
            () => CreateClient(handler).StreamAsync(Messages, CancellationToken.None).ToListAsync().AsTask());

        Assert.Contains("unavailable", ex.Message, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public async Task Missing_key_fails_without_calling_gemini()
    {
        var handler = new StubHandler(_ => Sse());

        await Assert.ThrowsAsync<GeminiException>(
            () => CreateClient(handler, apiKey: null).StreamAsync(Messages, CancellationToken.None).ToListAsync().AsTask());

        Assert.Empty(handler.Requests);
    }

    private static GeminiClient CreateClient(StubHandler handler, string? apiKey = ApiKey)
    {
        var http = new HttpClient(handler) { BaseAddress = new Uri("https://gemini.test/v1beta/") };
        var options = Options.Create(new GeminiOptions { ApiKey = apiKey, Model = "gemini-test" });
        return new GeminiClient(http, options, NullLogger<GeminiClient>.Instance);
    }

    private static HttpResponseMessage Sse(params string[] chunks)
    {
        var body = string.Concat(chunks.Select(chunk => $"data: {chunk}\r\n\r\n"));
        return new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent(body, Encoding.UTF8, "text/event-stream"),
        };
    }

    private sealed class StubHandler(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public List<HttpRequestMessage> Requests { get; } = [];

        protected override Task<HttpResponseMessage> SendAsync(
            HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Requests.Add(request);
            return Task.FromResult(respond(request));
        }
    }
}
