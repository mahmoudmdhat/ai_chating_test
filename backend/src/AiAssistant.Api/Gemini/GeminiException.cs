using System.Net;

namespace AiAssistant.Api.Gemini;

/// <summary>
/// A Gemini failure. <see cref="Exception.Message"/> is short and safe to show to users:
/// it never contains upstream details, URLs or the API key.
/// </summary>
public sealed class GeminiException(string message) : Exception(message)
{
    public static GeminiException NotConfigured() => new("The AI service is not configured correctly.");

    public static GeminiException Unavailable() => new("The AI service is unavailable right now. Try again.");

    public static GeminiException EmptyReply() => new("The AI service returned an empty reply. Try rephrasing.");

    /// <summary>Gemini answers a wrong key with 400 (reason API_KEY_INVALID), not 401, so the body is checked too.</summary>
    public static GeminiException FromResponse(HttpStatusCode status, string? body) =>
        body?.Contains("API_KEY_INVALID", StringComparison.Ordinal) == true ? NotConfigured() : FromStatus(status);

    public static GeminiException FromStatus(HttpStatusCode status) => status switch
    {
        HttpStatusCode.TooManyRequests => new("The AI service is busy. Try again in a minute."),
        HttpStatusCode.Unauthorized or HttpStatusCode.Forbidden => NotConfigured(),
        HttpStatusCode.BadRequest => new("The AI service could not process this message."),
        HttpStatusCode.NotFound => NotConfigured(),
        _ => Unavailable(),
    };
}
