using System.Text.Encodings.Web;
using System.Text.Json;
using AiAssistant.Api.Gemini;
using Microsoft.AspNetCore.Http.Features;
using Microsoft.Extensions.Options;

namespace AiAssistant.Api.Chat;

public static class ChatEndpoints
{
    public const string RateLimitPolicy = "chat";

    /// <summary>
    /// SSE events are not HTML, so Arabic can be written as-is (readable in curl) instead of \uXXXX escapes.
    /// </summary>
    private static readonly JsonSerializerOptions EventJson = new(JsonSerializerDefaults.Web)
    {
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    public static IEndpointRouteBuilder MapChatEndpoints(this IEndpointRouteBuilder app)
    {
        app.MapGet("/health", (IOptions<GeminiOptions> gemini) => Results.Ok(new
        {
            status = "ok",
            model = gemini.Value.Model,
            keyConfigured = gemini.Value.HasApiKey,
        }));

        app.MapPost("/api/chat/stream", StreamChatAsync).RequireRateLimiting(RateLimitPolicy);

        return app;
    }

    private static async Task<IResult> StreamChatAsync(
        HttpContext http,
        IGeminiClient gemini,
        ChatRequestValidator validator,
        IOptions<ChatOptions> chatOptions,
        ILoggerFactory loggerFactory)
    {
        var logger = loggerFactory.CreateLogger(typeof(ChatEndpoints));
        var cancellationToken = http.RequestAborted;

        if (http.Request.ContentLength > chatOptions.Value.MaxRequestBytes)
        {
            return TooLarge();
        }

        if (!http.Request.HasJsonContentType())
        {
            return Error("Send the request as JSON.", StatusCodes.Status415UnsupportedMediaType);
        }

        ChatRequest? request;
        try
        {
            request = await http.Request.ReadFromJsonAsync<ChatRequest>(cancellationToken);
        }
        catch (JsonException)
        {
            return Error("The request body is not valid JSON.", StatusCodes.Status400BadRequest);
        }
        catch (BadHttpRequestException ex) when (ex.StatusCode == StatusCodes.Status413PayloadTooLarge)
        {
            return TooLarge();
        }

        if (validator.Validate(request) is { } validationError)
        {
            return Error(validationError, StatusCodes.Status400BadRequest);
        }

        StartEventStream(http);
        try
        {
            var gotText = false;
            await foreach (var text in gemini.StreamAsync(request!.Messages!, cancellationToken))
            {
                gotText = true;
                await WriteEventAsync(http, new { type = "delta", text }, cancellationToken);
            }

            if (!gotText)
            {
                throw GeminiException.EmptyReply();
            }

            await WriteEventAsync(http, new { type = "done" }, cancellationToken);
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            // The app closed the connection (Stop). Gemini's call is already cancelled; nothing to send.
            logger.LogInformation("Client closed the connection; the Gemini call was cancelled.");
        }
        catch (GeminiException ex)
        {
            await WriteEventAsync(http, new { type = "error", message = ex.Message }, cancellationToken);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Unexpected error while streaming a chat reply.");
            await WriteEventAsync(http, new { type = "error", message = "Something went wrong. Try again." }, cancellationToken);
        }

        return Results.Empty;
    }

    private static void StartEventStream(HttpContext http)
    {
        http.Response.StatusCode = StatusCodes.Status200OK;
        http.Response.ContentType = "text/event-stream; charset=utf-8";
        http.Response.Headers.CacheControl = "no-cache";
        http.Features.Get<IHttpResponseBodyFeature>()?.DisableBuffering();
    }

    private static async Task WriteEventAsync(HttpContext http, object payload, CancellationToken cancellationToken)
    {
        if (cancellationToken.IsCancellationRequested)
        {
            return;
        }

        try
        {
            await http.Response.WriteAsync($"data: {JsonSerializer.Serialize(payload, EventJson)}\n\n", cancellationToken);
            await http.Response.Body.FlushAsync(cancellationToken); // send now, don't wait for more
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            // Client left while we were writing.
        }
    }

    private static IResult TooLarge() =>
        Error("The request is too large. Send fewer or smaller images.", StatusCodes.Status413PayloadTooLarge);

    private static IResult Error(string message, int statusCode) =>
        Results.Json(new { message }, statusCode: statusCode);
}
