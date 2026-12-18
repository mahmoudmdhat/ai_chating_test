using AiAssistant.Api.Chat;

namespace AiAssistant.Api.Gemini;

/// <summary>Streams a model reply. Tests swap this for a fake, so the endpoint never needs the network.</summary>
public interface IGeminiClient
{
    /// <summary>
    /// Yields the reply text piece by piece. Throws <see cref="GeminiException"/> with a safe message on failure.
    /// Cancelling <paramref name="cancellationToken"/> stops the upstream call.
    /// </summary>
    IAsyncEnumerable<string> StreamAsync(IReadOnlyList<ChatMessageDto> messages, CancellationToken cancellationToken);
}
