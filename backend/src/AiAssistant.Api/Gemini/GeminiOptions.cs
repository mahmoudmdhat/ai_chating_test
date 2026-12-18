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

    public string SystemPrompt { get; set; } = "Always reply in the same language the user writes in.";

    public bool HasApiKey => !string.IsNullOrWhiteSpace(ApiKey);
}
