using System.Text.Json.Nodes;
using AiAssistant.Api.Chat;

namespace AiAssistant.Api.Gemini;

/// <summary>Turns our chat messages into the body Gemini's generateContent API expects.</summary>
public static class GeminiRequestBuilder
{
    public static JsonObject Build(IReadOnlyList<ChatMessageDto> messages, string systemPrompt)
    {
        var contents = new JsonArray();
        foreach (var message in messages)
        {
            contents.Add(new JsonObject
            {
                ["role"] = message.Role,
                ["parts"] = BuildParts(message),
            });
        }

        var body = new JsonObject { ["contents"] = contents };
        if (!string.IsNullOrWhiteSpace(systemPrompt))
        {
            body["systemInstruction"] = new JsonObject
            {
                ["parts"] = new JsonArray(new JsonObject { ["text"] = systemPrompt }),
            };
        }

        return body;
    }

    /// <summary>The image (if any) goes first, then the text: Gemini answers better about an image it has already seen.</summary>
    private static JsonArray BuildParts(ChatMessageDto message)
    {
        var parts = new JsonArray();
        if (message.Image is { MimeType: { } mimeType, Base64: { } data })
        {
            parts.Add(new JsonObject
            {
                ["inlineData"] = new JsonObject { ["mimeType"] = mimeType, ["data"] = data },
            });
        }

        if (!string.IsNullOrWhiteSpace(message.Text))
        {
            parts.Add(new JsonObject { ["text"] = message.Text });
        }

        return parts;
    }
}
