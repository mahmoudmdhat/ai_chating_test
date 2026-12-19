using System.Threading.RateLimiting;
using AiAssistant.Api.Chat;
using AiAssistant.Api.Gemini;
using AiAssistant.Api.Transcribe;
using Microsoft.Extensions.Options;

var builder = WebApplication.CreateBuilder(args);

// Options. The key comes from user-secrets (Gemini:ApiKey) or the GEMINI_API_KEY env var, never appsettings.json.
builder.Services.AddOptions<GeminiOptions>()
    .Bind(builder.Configuration.GetSection("Gemini"))
    .PostConfigure(options =>
    {
        if (!options.HasApiKey)
        {
            options.ApiKey = builder.Configuration["GEMINI_API_KEY"];
        }
    });
builder.Services.AddOptions<ChatOptions>().Bind(builder.Configuration.GetSection("Chat"));
builder.Services.AddOptions<TranscribeOptions>().Bind(builder.Configuration.GetSection("Transcribe"));

// Kestrel refuses bodies over the limit even when the client sends no Content-Length.
builder.WebHost.ConfigureKestrel((context, kestrel) =>
    kestrel.Limits.MaxRequestBodySize = context.Configuration.GetValue("Chat:MaxRequestBytes", 15_000_000L));

builder.Services.AddSingleton<ChatRequestValidator>();
builder.Services.AddHttpClient<IGeminiClient, GeminiClient>((services, http) =>
{
    var gemini = services.GetRequiredService<IOptions<GeminiOptions>>().Value;
    http.BaseAddress = new Uri(gemini.BaseUrl);
});

// Rate limit per client IP: N chat requests per minute, no queue.
builder.Services.AddRateLimiter(limiter =>
{
    limiter.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    limiter.OnRejected = (context, cancellationToken) => new ValueTask(
        context.HttpContext.Response.WriteAsJsonAsync(
            new { message = "Too many requests. Try again in a minute." }, cancellationToken));

    limiter.AddPolicy(ChatEndpoints.RateLimitPolicy, http =>
    {
        var chat = http.RequestServices.GetRequiredService<IOptions<ChatOptions>>().Value;
        return RateLimitPartition.GetFixedWindowLimiter(
            http.Connection.RemoteIpAddress?.ToString() ?? "unknown",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = chat.RequestsPerMinute,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
            });
    });
});

var app = builder.Build();

app.UseRateLimiter();
app.MapChatEndpoints();
app.MapTranscribeEndpoints();

app.Run();

/// <summary>Visible to the test project's WebApplicationFactory.</summary>
public partial class Program;
