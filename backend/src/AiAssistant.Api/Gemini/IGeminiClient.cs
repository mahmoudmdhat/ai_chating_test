using AiAssistant.Api.Chat;

namespace AiAssistant.Api.Gemini;

/// <summary>Streams a model reply. Tests swap this for a fake, so the endpoint never needs the network.</summary>
public interface IGeminiClient
{
    /// <summary>
    /// Yields the reply text piece by piece. Throws <see cref="GeminiException"/> with a safe message on failure.
    /// Cancelling <paramref name="cancellationToken"/> stops the upstream call.
    /// <paramref name="systemPrompt"/> replaces the configured chat prompt (used by /api/transcribe).
    /// </summary>
    IAsyncEnumerable<string> StreamAsync(
        IReadOnlyList<ChatMessageDto> messages,
        CancellationToken cancellationToken,
        string? systemPrompt = null);
}
