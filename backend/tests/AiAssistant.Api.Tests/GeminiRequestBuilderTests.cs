using System.Text.Json.Nodes;
using AiAssistant.Api.Chat;
using AiAssistant.Api.Gemini;

namespace AiAssistant.Api.Tests;

public class GeminiRequestBuilderTests
{
    [Fact]
    public void Keeps_roles_and_order()
    {
        var body = GeminiRequestBuilder.Build(
        [
            new ChatMessageDto("user", "Hi"),
            new ChatMessageDto("model", "Hello!"),
            new ChatMessageDto("user", "اكتبلي جملة"),
        ], "prompt");

        var contents = body["contents"]!.AsArray();
        Assert.Equal(["user", "model", "user"], contents.Select(c => c!["role"]!.GetValue<string>()));
        Assert.Equal("اكتبلي جملة", contents[2]!["parts"]![0]!["text"]!.GetValue<string>());
    }

    [Fact]
    public void Puts_the_image_before_the_text()
    {
        var body = GeminiRequestBuilder.Build(
            [new ChatMessageDto("user", "What is this?", new ImageDto("image/jpeg", "AAAA"))], "prompt");

        var parts = body["contents"]![0]!["parts"]!.AsArray();
        Assert.Equal(2, parts.Count);
        Assert.Equal("image/jpeg", parts[0]!["inlineData"]!["mimeType"]!.GetValue<string>());
        Assert.Equal("AAAA", parts[0]!["inlineData"]!["data"]!.GetValue<string>());
        Assert.Equal("What is this?", parts[1]!["text"]!.GetValue<string>());
    }

    [Fact]
    public void Image_only_message_has_no_text_part()
    {
        var body = GeminiRequestBuilder.Build(
            [new ChatMessageDto("user", null, new ImageDto("image/png", "AAAA"))], "prompt");

        var parts = body["contents"]![0]!["parts"]!.AsArray();
        Assert.Single(parts);
        Assert.NotNull(parts[0]!["inlineData"]);
    }

    [Fact]
    public void Adds_the_system_prompt()
    {
        var body = GeminiRequestBuilder.Build([new ChatMessageDto("user", "Hi")], "Reply in the user's language.");

        Assert.Equal(
            "Reply in the user's language.",
            body["systemInstruction"]!["parts"]![0]!["text"]!.GetValue<string>());
    }

    [Fact]
    public void Leaves_out_an_empty_system_prompt()
    {
        JsonObject body = GeminiRequestBuilder.Build([new ChatMessageDto("user", "Hi")], " ");

        Assert.False(body.ContainsKey("systemInstruction"));
    }
}
