using System.Text.Json;

namespace AiAssistant.Api.Gemini;

/// <summary>
/// Reads one line of Gemini's SSE stream (<c>streamGenerateContent?alt=sse</c>).
/// A useful line looks like: <c>data: {"candidates":[{"content":{"parts":[{"text":"Hi"}]}}]}</c>
/// </summary>
public static class GeminiSseParser
{
    private const string DataPrefix = "data:";

    /// <summary>
    /// Returns the text parts in the line, in order. Skips "thought" parts (the model's hidden reasoning),
    /// non-data lines, and lines that are not valid JSON.
    /// </summary>
    public static IReadOnlyList<string> ParseLine(string? line)
    {
        if (line is null || !line.StartsWith(DataPrefix, StringComparison.Ordinal))
        {
            return [];
        }

        var json = line[DataPrefix.Length..].Trim();
        if (json.Length == 0)
        {
            return [];
        }

        try
        {
            using var document = JsonDocument.Parse(json);
            return ReadTexts(document.RootElement);
        }
        catch (JsonException)
        {
            return [];
        }
    }

    private static List<string> ReadTexts(JsonElement root)
    {
        var texts = new List<string>();
        if (!root.TryGetProperty("candidates", out var candidates)
            || candidates.ValueKind != JsonValueKind.Array
            || candidates.GetArrayLength() == 0)
        {
            return texts;
        }

        if (!candidates[0].TryGetProperty("content", out var content)
            || !content.TryGetProperty("parts", out var parts)
            || parts.ValueKind != JsonValueKind.Array)
        {
            return texts;
        }

        foreach (var part in parts.EnumerateArray())
        {
            var isThought = part.TryGetProperty("thought", out var thought) && thought.ValueKind == JsonValueKind.True;
            if (isThought)
            {
                continue;
            }

            if (part.TryGetProperty("text", out var text) && text.ValueKind == JsonValueKind.String)
            {
                var value = text.GetString();
                if (!string.IsNullOrEmpty(value))
                {
                    texts.Add(value);
                }
            }
        }

        return texts;
    }
}
