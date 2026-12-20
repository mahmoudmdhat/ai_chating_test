namespace AiAssistant.Api.Gemini;

/// <summary>Settings for the Gemini API. Bound from the "Gemini" config section.</summary>
public sealed class GeminiOptions
{
    /// <summary>
    /// The API key. Comes from user-secrets ("Gemini:ApiKey") or the GEMINI_API_KEY environment variable.
    /// Never put it in appsettings.json.
    /// </summary>
    public string? ApiKey { get; set; }

    public string Model { get; set; } = "gemini-3.5-flash-lite";

    /// <summary>Must end with "/" so relative paths are appended to it.</summary>
    public string BaseUrl { get; set; } = "https://generativelanguage.googleapis.com/v1beta/";

    /// <summary>
    /// Sent with every chat. Kept here, not in appsettings.json, so tests check the real prompt.
    /// EX-3: the app has a "Save as PDF" button under each reply, so the model writes the
    /// content and points to the button instead of saying it can't make files.
    /// EX-2: drawings come as an SVG code block, which the app shows as a picture.
    /// </summary>
    public string SystemPrompt { get; set; } = DefaultSystemPrompt;

    public const string DefaultSystemPrompt =
        "You are a helpful assistant. Always reply in the same language the user writes in. " +
        "Use Markdown when it helps. " +
        "If the user asks for a PDF, a document or a file, write the full content in your reply " +
        "as well-structured Markdown, then tell them to tap \"Save as PDF\" under the reply " +
        "(in Arabic: \"حفظ PDF\"). Never say that you cannot create files or PDFs. " +
        "If the user asks for an image, drawing, logo, icon or diagram, draw it as SVG: " +
        "one ```svg code block with a viewBox and a background rect, no scripts, no external links " +
        "and no embedded images, then one short line describing it. " +
        "Never say that you cannot draw or create images.";

    public bool HasApiKey => !string.IsNullOrWhiteSpace(ApiKey);
}
