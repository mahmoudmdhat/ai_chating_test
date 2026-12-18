# Feature 01 — Backend: Chat stream (الأيام 1–2)

> الحالة: **متفق عليها**. المتطلبات: BE-1 … BE-9، IM-6 (413)، QA-1، NF-1، NF-2 من [01-srs.md](../01-srs.md).

## 1. الهدف

سيرفر ‎.NET صغير شغال local على `:5080`، بياخد المحادثة من التطبيق، ويكلم Gemini، ويرجّع الرد **كلمة بكلمة** (SSE)، والمفتاح عمره ما بيخرج من السيرفر.

## 2. الصورة

```mermaid
sequenceDiagram
  participant App as Flutter
  participant API as ChatEndpoints
  participant V as ChatRequestValidator
  participant G as GeminiClient
  participant Gem as Gemini

  App->>API: POST /api/chat/stream {messages}
  Note over API: Rate limit (20/min/IP) → 429<br/>Body > 15 MB → 413
  API->>V: Validate(request)
  V-->>API: errors? → 400 {message}
  API-->>App: 200 text/event-stream
  API->>G: StreamAsync(messages, RequestAborted)
  G->>Gem: POST :streamGenerateContent?alt=sse<br/>header x-goog-api-key
  loop كل chunk
    Gem-->>G: data: {candidates[0].content.parts}
    G-->>API: text (من غير "thought")
    API-->>App: data: {"type":"delta","text":"..."}
  end
  API-->>App: data: {"type":"done"}
  Note over App,Gem: Stop = التطبيق يقفل الاتصال → RequestAborted → إلغاء طلب Gemini
```

**ليه SSE؟** الـ SSE (Server-Sent Events) هو رد HTTP عادي بيفضل مفتوح، والسيرفر بيكتب فيه سطور `data: ...` كل ما يوصله جزء جديد. أبسط من WebSocket لأن الكلام رايح في اتجاه واحد بس.

## 3. القرارات ✅ (2026-12-18)

- **‎.NET 10** (LTS، مدعومة لحد نوفمبر 2028). ‎.NET 8 دعمها انتهى نوفمبر 2026.
- NuGet: `Microsoft.AspNetCore.Mvc.Testing` في مشروع التيستات بس.

**تسطيب الـ SDK** (محتاج باسورد الماك):

```bash
brew install --cask dotnet-sdk
```

## 4. الملفات

```text
backend/
 ├── AiAssistant.slnx
 ├── src/AiAssistant.Api/
 │    ├── Program.cs                    DI, options, rate limit, body limit, endpoints
 │    ├── appsettings.json              Model, limits, Urls=http://0.0.0.0:5080
 │    ├── Chat/
 │    │    ├── ChatModels.cs            ChatRequest, ChatMessageDto, ImageDto, ChatEvent
 │    │    ├── ChatOptions.cs           MaxMessages, MaxImageBytes, MaxRequestBytes, RequestsPerMinute
 │    │    ├── ChatRequestValidator.cs
 │    │    └── ChatEndpoints.cs         /health + /api/chat/stream
 │    └── Gemini/
 │         ├── IGeminiClient.cs
 │         ├── GeminiClient.cs          HTTP + SSE reading
 │         ├── GeminiRequestBuilder.cs  our messages → Gemini "contents"
 │         ├── GeminiSseParser.cs       one "data:" line → text parts
 │         ├── GeminiOptions.cs         ApiKey, Model, SystemPrompt, BaseUrl
 │         └── GeminiException.cs       upstream status → safe message
 └── tests/AiAssistant.Api.Tests/
      ├── GeminiSseParserTests.cs
      ├── GeminiRequestBuilderTests.cs
      ├── GeminiClientTests.cs          fake HttpMessageHandler
      ├── ChatRequestValidatorTests.cs
      └── ChatEndpointTests.cs          WebApplicationFactory + FakeGeminiClient
```

**NuGet (موافق عليه):** `Microsoft.AspNetCore.Mvc.Testing` في مشروع التيستات بس (علشان `WebApplicationFactory`). باقي الحاجات (HttpClient، System.Text.Json، Rate limiting) جوه ‎.NET نفسه. والـ xUnit بييجي مع قالب `dotnet new xunit`.

## 5. الخطوات

### خطوة 1 — إنشاء الـ solution

```bash
cd backend
dotnet new sln -n AiAssistant
dotnet new web   -n AiAssistant.Api       -o src/AiAssistant.Api
dotnet new xunit -n AiAssistant.Api.Tests -o tests/AiAssistant.Api.Tests
dotnet sln add src/AiAssistant.Api tests/AiAssistant.Api.Tests
dotnet add tests/AiAssistant.Api.Tests reference src/AiAssistant.Api
dotnet add tests/AiAssistant.Api.Tests package Microsoft.AspNetCore.Mvc.Testing
```

### خطوة 2 — الإعدادات والمفتاح (BE-1، NF-1)

```jsonc
// src/AiAssistant.Api/appsettings.json
{
  "Urls": "http://0.0.0.0:5080",
  "Gemini": {
    "Model": "gemini-3.5-flash-lite",
    "BaseUrl": "https://generativelanguage.googleapis.com/v1beta/",
    "SystemPrompt": "Reply in the same language the user writes in."
  },
  "Chat": { "MaxMessages": 30, "MaxImageBytes": 4000000, "MaxRequestBytes": 15000000, "RequestsPerMinute": 20 }
}
```

```csharp
// Program.cs — المفتاح من GEMINI_API_KEY أو user-secrets، مش من appsettings
builder.Services.AddOptions<GeminiOptions>()
    .Bind(builder.Configuration.GetSection("Gemini"))
    .PostConfigure(o => o.ApiKey ??= builder.Configuration["GEMINI_API_KEY"]);
```

### خطوة 3 — من رسايلنا لطلب Gemini (BE-3، BE-9)

```csharp
// Gemini/GeminiRequestBuilder.cs
public static object Build(IReadOnlyList<ChatMessageDto> messages, string systemPrompt) => new
{
    systemInstruction = new { parts = new[] { new { text = systemPrompt } } },
    contents = messages.Select(m => new
    {
        role = m.Role,                                   // "user" | "model"
        parts = BuildParts(m),                           // image (inline_data) ثم text
    }),
};
```

الصور القديمة بتتبعت عادي في الـ history (IM-5)، وحجم الطلب كله متحكم فيه في خطوة 6.

### خطوة 4 — قراية الـ stream من Gemini (BE-2، BE-4، BE-5)

```csharp
// Gemini/GeminiClient.cs
public async IAsyncEnumerable<string> StreamAsync(
    IReadOnlyList<ChatMessageDto> messages, [EnumeratorCancellation] CancellationToken ct)
{
    using var request = new HttpRequestMessage(HttpMethod.Post,
        $"models/{_options.Model}:streamGenerateContent?alt=sse")   // مفيش key في الـ URL
    {
        Content = JsonContent.Create(GeminiRequestBuilder.Build(messages, _options.SystemPrompt)),
    };
    request.Headers.Add("x-goog-api-key", _options.ApiKey);          // المفتاح في الـ header بس

    using var response = await _http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, ct);
    if (!response.IsSuccessStatusCode) throw GeminiException.FromStatus(response.StatusCode);

    using var reader = new StreamReader(await response.Content.ReadAsStreamAsync(ct));
    while (await reader.ReadLineAsync(ct) is { } line)
        foreach (var text in GeminiSseParser.ParseLine(line))          // بيتجاهل thought: true
            yield return text;
}
```

`ResponseHeadersRead` معناها: ابدأ اقرا أول ما الـ headers توصل، ما تستناش الرد كله. ده اللي بيخلّي الكلام يوصل كلمة بكلمة.

### خطوة 5 — الأخطاء الآمنة (BE-7، NF-2)

```csharp
// Gemini/GeminiException.cs
public static GeminiException FromStatus(HttpStatusCode status) => status switch
{
    HttpStatusCode.TooManyRequests                  => new("The AI service is busy. Try again in a minute."),
    HttpStatusCode.Unauthorized or HttpStatusCode.Forbidden
                                                    => new("The AI service is not configured correctly."),
    HttpStatusCode.BadRequest                       => new("The AI service could not process this message."),
    _                                               => new("The AI service is unavailable right now."),
};
```

رد Gemini الخام بيتكتب في الـ log بس، من غير المفتاح، وعمره ما بيوصل للتطبيق.

### خطوة 6 — الـ endpoint والـ validation والحدود (BE-6، BE-8، IM-6)

```csharp
// Chat/ChatEndpoints.cs
app.MapPost("/api/chat/stream", async (HttpContext http, IGeminiClient gemini,
        IOptions<ChatOptions> chat, ChatRequestValidator validator) =>
{
    if (http.Request.ContentLength > chat.Value.MaxRequestBytes)
        return Results.Json(new { message = "The request is too large." }, statusCode: 413);

    var request = await http.Request.ReadFromJsonAsync<ChatRequest>(http.RequestAborted);
    if (validator.Validate(request) is { } error)
        return Results.BadRequest(new { message = error });

    http.Response.ContentType = "text/event-stream";
    try
    {
        await foreach (var text in gemini.StreamAsync(request!.Messages, http.RequestAborted))
            await WriteEventAsync(http, new { type = "delta", text });
        await WriteEventAsync(http, new { type = "done" });
    }
    catch (OperationCanceledException) when (http.RequestAborted.IsCancellationRequested) { } // Stop
    catch (GeminiException ex) { await WriteEventAsync(http, new { type = "error", message = ex.Message }); }
    return Results.Empty;
}).RequireRateLimiting("chat");
```

```csharp
static async Task WriteEventAsync(HttpContext http, object payload)
{
    await http.Response.WriteAsync($"data: {JsonSerializer.Serialize(payload)}\n\n");
    await http.Response.Body.FlushAsync();     // ابعت دلوقتي، ما تستناش
}
```

- Rate limit: `AddRateLimiter` بـ fixed window لكل IP، و `OnRejected` بيرجّع `429` + `{ message }`.
- `Kestrel MaxRequestBodySize = MaxRequestBytes`: حماية زيادة لو الطلب جه من غير `Content-Length`.
- `System.Text.Json` بيكتب العربي escaped (`ق`)، والتطبيق بيفكّه عادي. ولو حبينا نقراه في `curl`، نستخدم `JavaScriptEncoder.UnsafeRelaxedJsonEscaping`.

### خطوة 7 — التيستات (QA-1)

| ملف التيست | بيختبر |
|---|---|
| `GeminiSseParserTests` | سطر عادي، أكتر من part، تجاهل `thought: true`، سطر فاضي، JSON بايظ |
| `GeminiRequestBuilderTests` | الأدوار، والصورة كـ `inline_data`، والـ system prompt |
| `GeminiClientTests` | المفتاح في الـ header **ومش** في الـ URL، وكل status بيتحول لرسالة آمنة |
| `ChatRequestValidatorTests` | فاضي، وآخر رسالة مش `user`، و role غلط، وصورة كبيرة أو نوعها غلط، وأكتر من 30 رسالة |
| `ChatEndpointTests` | ترتيب `delta` ثم `done`، وحدث `error`، و 400، و 413، و `/health` مبيرجعش المفتاح |

```csharp
// ChatEndpointTests.cs — Gemini وهمي، من غير إنترنت
factory.WithWebHostBuilder(b => b.ConfigureServices(s =>
    s.AddSingleton<IGeminiClient>(new FakeGeminiClient("قطة", " نايمة"))));
```

## 6. إمتى نقول خلصت؟

- [x] `dotnet test` كله ناجح.
- [x] `curl -N` على `/api/chat/stream` بمفتاح حقيقي بيطبع `delta` ورا بعض وبعدهم `done`.
- [x] `Ctrl+C` في `curl` وسط الرد بيوقف طلب Gemini (بيظهر في الـ log).
- [x] `git grep -i "AIza"` مبيلاقيش أي مفتاح في الريبو.

> **ملاحظة (2026-12-18):** `gemini-2.5-flash` بقى يرجّع 404 للمستخدمين الجدد، فغيّرنا الموديل لـ `gemini-3.5-flash-lite`. وGemini بيرجّع **400** (مش 401) للمفتاح الغلط، فبقينا نقرا `API_KEY_INVALID` من نص الرد.

## 7. بعد ما نخلص

- نحدّث [backend/README.md](../../backend/README.md): `MaxRequestBytes` والـ 413.
- نكتب `docs/guides/01-backend-chat-stream-guide.md` ("إزاي عملناها").
