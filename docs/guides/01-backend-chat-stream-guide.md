# Guide 01 — إزاي عملنا الـ Backend (Chat stream)

> الخطة: [features/01-backend-chat-stream-plan.md](../features/01-backend-chat-stream-plan.md) · الكود: [`backend/`](../../backend) · commit `201be37`

## 1. عملنا إيه في سطرين

سيرفر ‎.NET 10 صغير بياخد المحادثة من التطبيق، ويكلم Gemini، ويرجّع الرد **كلمة بكلمة** بـ SSE.
المفتاح على السيرفر بس، والأخطاء بترجع رسايل آمنة، وقفل الاتصال بيلغي طلب Gemini.

## 2. رحلة الطلب

```mermaid
sequenceDiagram
  participant App as App / curl
  participant K as Kestrel + RateLimiter
  participant E as ChatEndpoints
  participant V as Validator
  participant C as GeminiClient
  participant G as Gemini

  App->>K: POST /api/chat/stream
  K-->>App: 429 لو عدّى 20/دقيقة
  K->>E: الطلب
  E-->>App: 413 / 415 / 400 (JSON body)
  E->>V: Validate
  E->>C: StreamAsync(messages, RequestAborted)
  C->>G: streamGenerateContent?alt=sse + x-goog-api-key
  loop كل سطر data:
    G-->>C: chunk
    C-->>E: yield text
    E-->>App: data: {"type":"delta",...} + Flush
  end
  E-->>App: data: {"type":"done"}
```

## 3. الأفكار المهمة (اللي اتعلمناها)

### 3.1 SSE = رد HTTP عادي بيفضل مفتوح

بدل ما السيرفر يستنى الرد كله، بيكتب سطر كل ما يوصله جزء، ويعمل `Flush` علشان السطر يخرج حالاً:

```csharp
await http.Response.WriteAsync($"data: {json}\n\n", ct);
await http.Response.Body.FlushAsync(ct); // ابعت دلوقتي
```

السطر الفاضي (`\n\n`) هو اللي بيقفل كل حدث.

### 3.2 نقرا Gemini وهو بيكتب

```csharp
await http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, ct);
```

من غير `ResponseHeadersRead`، الـ `HttpClient` كان هيستنى الرد **كله** قبل ما يرجع، والـ streaming كان هيبوظ.

### 3.3 `IAsyncEnumerable` + `yield return`

`GeminiClient.StreamAsync` بيرجّع النص قطعة قطعة، والـ endpoint بيستهلكه بـ `await foreach`.
قيد في C#: مينفعش `yield return` جوه `try` ليه `catch`. فحطينا الـ `try/catch` في دوال صغيرة (`SendAsync`، `ReadLineAsync`) والـ iterator نفسه فضل نضيف.

### 3.4 Stop = `CancellationToken`

```mermaid
flowchart LR
  A[التطبيق يقفل الاتصال] --> B[Kestrel يلغي RequestAborted]
  B --> C[ReadLineAsync يرمي OperationCanceledException]
  C --> D[طلب Gemini يتقفل]
  D --> E["log: the Gemini call was cancelled"]
```

نفس الـ token (`http.RequestAborted`) بيتباصى لحد `HttpClient`، فإلغاء واحد بيقفل السلسلة كلها.
وفرّقنا بين **إلغاء من المستخدم** (مش خطأ) و **timeout أو مشكلة شبكة** (خطأ):

```csharp
OperationCanceledException => !cancellationToken.IsCancellationRequested,
```

### 3.5 المفتاح: Options pattern + user-secrets

| المصدر | إمتى |
|---|---|
| `dotnet user-secrets` (`Gemini:ApiKey`) | على جهازك في Development. بيتحفظ برّه الريبو |
| `GEMINI_API_KEY` env var | أي بيئة تانية |
| `appsettings.json` | **أبداً** |

والمفتاح بيروح في header `x-goog-api-key` مش في الـ URL، لأن الـ URLs بتتكتب في الـ logs والـ proxies.

### 3.6 الأخطاء الآمنة

أي رد غلط من Gemini بيتكتب كامل في الـ log بتاع السيرفر، والتطبيق بيوصله رسالة قصيرة بس:

| من Gemini | للمستخدم |
|---|---|
| 429 | "The AI service is busy..." |
| 401 / 403 / 404 / 400 + `API_KEY_INVALID` | "...not configured correctly." |
| 400 | "...could not process this message." |
| غير كده / شبكة | "...unavailable right now..." |
| رد فاضي | "...returned an empty reply..." |

### 3.7 الحماية قبل ما نكلم Gemini

- **Rate limit** جوه ‎.NET (`AddRateLimiter`): 20 طلب/دقيقة لكل IP ← `429`.
- **حجم الطلب**: `Content-Length` > 15 MB ← `413`، و Kestrel `MaxRequestBodySize` كحماية زيادة.
- **Validator**: رسايل موجودة، ≤ 30، `user`/`model` بس، آخر رسالة `user`، الصورة نوعها مسموح و ≤ 4 MB.
  بنحسب حجم الـ base64 **قبل** ما نفكّه، علشان string ضخم ما يتحمّلش في الذاكرة.

### 3.8 التيستات من غير إنترنت

```mermaid
flowchart LR
  T1[GeminiSseParserTests] --> P[Parser]
  T2[GeminiRequestBuilderTests] --> B[Builder]
  T3["GeminiClientTests<br/>StubHandler مكان الشبكة"] --> C[GeminiClient]
  T4[ChatRequestValidatorTests] --> V[Validator]
  T5["ChatEndpointTests<br/>WebApplicationFactory + FakeGeminiClient"] --> E[السيرفر كله]
```

`WebApplicationFactory<Program>` بيشغّل السيرفر جوه التيست، و `services.AddSingleton<IGeminiClient>(fake)` بيبدّل Gemini بواحد وهمي. وعلشان كده كتبنا `public partial class Program;` في آخر `Program.cs`.

## 4. مشاكل قابلتنا وحليناها

| المشكلة | السبب | الحل |
|---|---|---|
| `brew install dotnet-sdk` سطّب 11 | من غير رقم بيجيب أحدث نسخة | `dotnet-sdk@10` + `global.json` يثبّت 10 |
| `Mvc.Testing` مرضيش يتسطّب | آخر نسخة (11.x) مش شغالة مع net10.0 | ثبّتناه على `10.0.16` |
| مفتاح غلط ← "could not process" | Gemini بيرجّع **400** مش 401 للمفتاح الغلط | نقرا `API_KEY_INVALID` من نص الرد |
| `404` بمفتاح سليم | `gemini-2.5-flash` اتقفل للمستخدمين الجدد | الموديل بقى `gemini-3.5-flash-lite` |

**الدرس:** التيستات بـ Gemini وهمي بتثبت إن **كودنا** صح؛ التجربة على الـ API الحقيقي هي اللي كشفت آخر مشكلتين.

## 5. تشغيل وتجربة

```bash
cd backend
dotnet user-secrets set "Gemini:ApiKey" "<your-key>" --project src/AiAssistant.Api
dotnet run --project src/AiAssistant.Api          # تاب 1
```

```bash
# تاب 2
curl -N -X POST http://localhost:5080/api/chat/stream \
  -H "Content-Type: application/json" \
  -d '{"messages":[{"role":"user","text":"اكتبلي فقرة عن القطط"}]}'
```

```bash
dotnet test   # 48 تيست
```

## 6. خريطة الملفات

```text
backend/src/AiAssistant.Api/
 ├── Program.cs                   Options، Kestrel limit، HttpClient، RateLimiter
 ├── Chat/ChatEndpoints.cs        /health + /api/chat/stream (SSE)
 ├── Chat/ChatRequestValidator.cs
 ├── Chat/ChatModels.cs · ChatOptions.cs
 └── Gemini/
      ├── GeminiClient.cs         HTTP + قراية السطور + الإلغاء
      ├── GeminiRequestBuilder.cs رسايلنا ← contents (الصورة قبل النص)
      ├── GeminiSseParser.cs      سطر data: ← نصوص (من غير thoughts)
      └── GeminiException.cs      رسايل آمنة
```

## 7. الجاي

المرحلة 02: تطبيق Flutter (Chat بالـ streaming + Stop + Retry + Hive + RTL + Markdown).
