using Microsoft.Extensions.Options;

namespace AiAssistant.Api.Chat;

/// <summary>Checks a chat request before anything is sent to Gemini. Returns a safe message, or null when valid.</summary>
public sealed class ChatRequestValidator(IOptions<ChatOptions> options)
{
    private static readonly HashSet<string> AllowedImageTypes =
        ["image/jpeg", "image/png", "image/webp", "image/heic", "image/heif"];

    private readonly ChatOptions _options = options.Value;

    public string? Validate(ChatRequest? request)
    {
        var messages = request?.Messages;
        if (messages is null || messages.Count == 0)
        {
            return "Send at least one message.";
        }

        if (messages.Count > _options.MaxMessages)
        {
            return $"Too many messages. Send at most {_options.MaxMessages}.";
        }

        foreach (var message in messages)
        {
            if (message is null)
            {
                return "A message is empty.";
            }

            if (message.Role is not (ChatRoles.User or ChatRoles.Model))
            {
                return "Each message role must be \"user\" or \"model\".";
            }

            if (string.IsNullOrWhiteSpace(message.Text) && message.Image is null)
            {
                return "Each message needs text or an image.";
            }

            if (message.Image is { } image && ValidateImage(image) is { } imageError)
            {
                return imageError;
            }
        }

        if (messages[^1].Role != ChatRoles.User)
        {
            return "The last message must be from the user.";
        }

        return null;
    }

    private string? ValidateImage(MediaDto image)
    {
        if (image.MimeType is null || !AllowedImageTypes.Contains(image.MimeType))
        {
            return "Images must be JPEG, PNG, WebP or HEIC.";
        }

        if (string.IsNullOrEmpty(image.Base64))
        {
            return "The image is empty.";
        }

        // Decoded size is about 3/4 of the base64 length; check that first so a huge string is never decoded.
        var maxBase64Length = (_options.MaxImageBytes + 2) / 3 * 4;
        if (image.Base64.Length > maxBase64Length)
        {
            return ImageTooLarge();
        }

        var buffer = new byte[image.Base64.Length * 3 / 4];
        if (!Convert.TryFromBase64String(image.Base64, buffer, out var decodedBytes))
        {
            return "The image is not valid base64.";
        }

        return decodedBytes > _options.MaxImageBytes ? ImageTooLarge() : null;
    }

    private string ImageTooLarge() => $"The image is too large. The limit is {_options.MaxImageBytes / 1_000_000} MB.";
}
