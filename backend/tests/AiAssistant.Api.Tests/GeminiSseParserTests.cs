using AiAssistant.Api.Gemini;

namespace AiAssistant.Api.Tests;

public class GeminiSseParserTests
{
    [Fact]
    public void Reads_text_from_a_data_line()
    {
        const string line = """data: {"candidates":[{"content":{"parts":[{"text":"قطة"}],"role":"model"}}]}""";

        Assert.Equal(["قطة"], GeminiSseParser.ParseLine(line));
    }

    [Fact]
    public void Reads_every_text_part_in_order()
    {
        const string line = """data: {"candidates":[{"content":{"parts":[{"text":"Hello"},{"text":" world"}]}}]}""";

        Assert.Equal(["Hello", " world"], GeminiSseParser.ParseLine(line));
    }

    [Fact]
    public void Skips_thought_parts()
    {
        const string line =
            """data: {"candidates":[{"content":{"parts":[{"text":"thinking...","thought":true},{"text":"Answer"}]}}]}""";

        Assert.Equal(["Answer"], GeminiSseParser.ParseLine(line));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("event: message")]
    [InlineData("data:")]
    [InlineData("data: {not json")]
    [InlineData("""data: {"candidates":[]}""")]
    [InlineData("""data: {"candidates":[{"finishReason":"STOP"}]}""")]
    [InlineData("""data: {"usageMetadata":{"totalTokenCount":5}}""")]
    public void Returns_nothing_for_lines_without_text(string? line)
    {
        Assert.Empty(GeminiSseParser.ParseLine(line));
    }
}
