namespace AiAssistant.Api.Chat;

/// <summary>Limits for the chat endpoint. Bound from the "Chat" config section.</summary>
public sealed class ChatOptions
{
    /// <summary>Most messages (history included) accepted in one request.</summary>
    public int MaxMessages { get; set; } = 30;

    /// <summary>Largest single image, in decoded bytes.</summary>
    public int MaxImageBytes { get; set; } = 4_000_000;

    /// <summary>Largest request body, in bytes. Gemini accepts about 20 MB of inline data per request.</summary>
    public long MaxRequestBytes { get; set; } = 15_000_000;

    /// <summary>Chat requests allowed per client IP per minute.</summary>
    public int RequestsPerMinute { get; set; } = 20;
}
