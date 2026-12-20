using AiAssistant.Api.Gemini;

namespace AiAssistant.Api.Tests;

public class GeminiOptionsTests
{
    [Fact]
    public void Default_prompt_keeps_the_user_language()
    {
        Assert.Contains("same language the user writes in", new GeminiOptions().SystemPrompt);
    }

    [Fact]
    public void Default_prompt_points_to_the_pdf_button_instead_of_refusing()
    {
        var prompt = new GeminiOptions().SystemPrompt;

        Assert.Contains("Save as PDF", prompt);
        Assert.Contains("حفظ PDF", prompt);
        Assert.Contains("Never say that you cannot create files", prompt);
    }

    [Fact]
    public void Default_prompt_draws_images_as_svg()
    {
        var prompt = new GeminiOptions().SystemPrompt;

        Assert.Contains("```svg", prompt);
        Assert.Contains("no scripts", prompt);
        Assert.Contains("Never say that you cannot draw", prompt);
    }
}
