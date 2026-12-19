using AiAssistant.Api.Chat;
using Microsoft.Extensions.Options;

namespace AiAssistant.Api.Tests;

public class ChatRequestValidatorTests
{
    private static readonly ChatRequestValidator Validator = new(Options.Create(new ChatOptions
    {
        MaxMessages = 3,
        MaxImageBytes = 10,
    }));

    [Fact]
    public void Accepts_a_normal_conversation()
    {
        var request = new ChatRequest(
        [
            new ChatMessageDto("user", "Hi"),
            new ChatMessageDto("model", "Hello"),
            new ChatMessageDto("user", "اكتبلي جملة"),
        ]);

        Assert.Null(Validator.Validate(request));
    }

    [Fact]
    public void Accepts_an_image_without_text()
    {
        var request = new ChatRequest([new ChatMessageDto("user", null, Image(bytes: 10))]);

        Assert.Null(Validator.Validate(request));
    }

    [Fact]
    public void Rejects_a_missing_or_empty_message_list()
    {
        Assert.NotNull(Validator.Validate(null));
        Assert.NotNull(Validator.Validate(new ChatRequest(null)));
        Assert.NotNull(Validator.Validate(new ChatRequest([])));
    }

    [Fact]
    public void Rejects_too_many_messages()
    {
        var request = new ChatRequest(Enumerable.Repeat(new ChatMessageDto("user", "Hi"), 4).ToList());

        Assert.Contains("at most 3", Validator.Validate(request));
    }

    [Theory]
    [InlineData("assistant")]
    [InlineData("system")]
    [InlineData(null)]
    public void Rejects_an_unknown_role(string? role)
    {
        Assert.NotNull(Validator.Validate(new ChatRequest([new ChatMessageDto(role, "Hi")])));
    }

    [Fact]
    public void Rejects_a_message_with_no_text_and_no_image()
    {
        Assert.NotNull(Validator.Validate(new ChatRequest([new ChatMessageDto("user", "   ")])));
    }

    [Fact]
    public void Rejects_when_the_last_message_is_not_from_the_user()
    {
        var request = new ChatRequest([new ChatMessageDto("user", "Hi"), new ChatMessageDto("model", "Hello")]);

        Assert.Contains("last message", Validator.Validate(request));
    }

    [Fact]
    public void Rejects_an_image_over_the_limit()
    {
        var request = new ChatRequest([new ChatMessageDto("user", "?", Image(bytes: 11))]);

        Assert.Contains("too large", Validator.Validate(request));
    }

    [Theory]
    [InlineData("image/gif", "AAAA")]
    [InlineData(null, "AAAA")]
    [InlineData("image/jpeg", "")]
    [InlineData("image/jpeg", "not base64!")]
    public void Rejects_a_bad_image(string? mimeType, string base64)
    {
        var request = new ChatRequest([new ChatMessageDto("user", "?", new MediaDto(mimeType, base64))]);

        Assert.NotNull(Validator.Validate(request));
    }

    private static MediaDto Image(int bytes) => new("image/jpeg", Convert.ToBase64String(new byte[bytes]));
}
