namespace AiAssistant.Api.Chat;

/// <summary>Body of POST /api/chat/stream. Everything is nullable because it comes from the client; the validator checks it.</summary>
public sealed record ChatRequest(IReadOnlyList<ChatMessageDto>? Messages);

/// <summary>One message. <see cref="Role"/> is "user" or "model".</summary>
public sealed record ChatMessageDto(string? Role, string? Text, ImageDto? Image = null);

/// <summary>An image sent inline as base64.</summary>
public sealed record ImageDto(string? MimeType, string? Base64);

public static class ChatRoles
{
    public const string User = "user";
    public const string Model = "model";
}
