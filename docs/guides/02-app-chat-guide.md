# Guide 02 — إزاي عملنا شاشة الـ Chat في Flutter

> الخطة: [features/02-app-chat-plan.md](../features/02-app-chat-plan.md) · الكود: [`app/`](../../app)

## 1. عملنا إيه في سطرين

تطبيق Flutter فيه شاشة محادثة واحدة. بيبعت المحادثة للـ backend، ويستقبل الرد بـ SSE، ويكتبه **حرف بحرف مع fade**.
فيه Stop و Retry، والمحادثة بتتحفظ بـ Hive، والتطبيق عربي وإنجليزي، وكل رسالة باتجاهها.

## 2. الطبقات (Clean Architecture)

```mermaid
flowchart TB
  subgraph presentation
    Page[ChatPage] --> Cubit[ChatCubit]
    Page --> Bubble[MessageBubble → StreamingMarkdown]
  end
  subgraph domain
    Repo[ChatRepository<br/>contract]
    Msg[ChatMessage / ChatFailure]
  end
  subgraph data
    Impl[ChatRepositoryImpl] --> Remote[ChatRemoteDataSource<br/>http + SSE]
    Impl --> Local[ChatLocalDataSource<br/>Hive]
  end
  Cubit --> Repo
  Impl -. implements .-> Repo
  Remote --> API[(.NET backend)]
```

- **domain** مش عارف حاجة عن `http` ولا Hive. ده العقد بس (`ChatRepository`) والـ models.
- **data** هو اللي بيكلم الشبكة والتخزين.
- **presentation** فيه الـ Cubit والـ widgets، وبيكلم الـ domain بس.

ليه؟ علشان تيست الـ Cubit يستخدم `MockChatRepository` من غير شبكة، ولو غيّرنا Hive بحاجة تانية، الـ Cubit مش هيتغير.

## 3. رحلة رسالة

```mermaid
sequenceDiagram
  participant U as المستخدم
  participant C as ChatCubit
  participant R as Remote (http)
  participant B as Backend
  participant H as Hive

  U->>C: send("...")
  C->>C: رسالة user + رد فاضي (streaming)
  C->>R: streamReply(history, cancel)
  R->>B: POST /api/chat/stream
  loop كل data:
    B-->>R: {"type":"delta","text":"..."}
    R-->>C: النص
    C->>C: emit (الرد بيكبر)
  end
  B-->>R: done
  C->>H: saveMessages
  Note over U,C: Stop ← cancel.complete() ← الطلب يتقفل ← السيرفر يلغي Gemini
```

## 4. الأفكار المهمة (اللي اتعلمناها)

### 4.1 قراءة SSE في Dart

```dart
final lines = response.stream
    .transform(utf8.decoder)       // bytes → نص
    .transform(const LineSplitter()); // نص → سطور
await for (final line in lines) {
  final event = parseSseLine(line); // data: {...} → DeltaEvent / DoneEvent / ErrorEvent
}
```

الحرف العربي متخزن في 2 byte، وممكن الشبكة تقسمه بين chunk والتاني. `utf8.decoder` بيستنى الـ byte التاني بدل ما يطلع حرف بايظ، وفيه تيست بيتأكد من ده.

### 4.2 Stop = إلغاء حقيقي

`http.AbortableRequest` بياخد `abortTrigger` (Future). أول ما الـ Cubit يعمل `cancel.complete()`، الاتصال بيتقفل، فالسيرفر بيعرف (`RequestAborted`) ويلغي طلب Gemini. يعني مش بس وقفنا العرض، إحنا وقفنا الصرف كمان.

```dart
final request = http.AbortableRequest('POST', uri, abortTrigger: cancel);
// ...
} on http.RequestAbortedException {
  return; // Stop: الـ stream يخلص بهدوء، مش error
}
```

### 4.3 Cubit آمن (safe emit)

```dart
final request = ++_request;          // كل رد ليه رقم
// ... بعد أي await أو event:
if (isClosed || request != _request) return; // رد قديم أو الشاشة اتقفلت
```

ده بيمنع مشكلتين: `emit` بعد `close()` (اللي بيدي `StateError`)، وإن رد قديم بعد Stop يكتب فوق رد جديد. وفيه تيست: نقفل الـ Cubit وبعدها يوصل رد ← مفيش error.

### 4.4 Hive من غير codegen

بنخزن `List<Map>` عادية بـ `toMap` و `fromMap`، من غير adapters ولا build_runner. ولو رد كان لسه بيتكتب والتطبيق اتقفل، بيرجع كـ **stopped** مش **streaming**، علشان ما يفضلش رد "بيكتب" للأبد.

### 4.5 كل رسالة باتجاهها

```dart
TextDirection? textDirectionOf(String text) // أول حرف "قوي": عربي → RTL، لاتيني → LTR
```

فالرسالة الإنجليزي بتبان LTR حتى لو التطبيق عربي. والأيقونات زي `Icons.arrow_*` بتتقلب لوحدها، فمبنقلبهاش بإيدنا.

### 4.6 الكتابة حرف بحرف مع fade

الشبكة بتبعت النص على دفعات مش منتظمة، والدفعة ممكن تبقى جملة كاملة. علشان العين ترتاح:

```mermaid
flowchart LR
  T[النص اللي وصل] --> H["head: 30 حرف/ث<br/>بيسرّع لحد 70 بس لو اتأخر"]
  H --> M["آخر 14 حرف: علامة شفافية<br/>(حرف مخفي U+E001..E009)"]
  M --> P["Markdown parser<br/>+ FadeSyntax"]
  P --> B["FadeBuilder<br/>نفس الستايل + opacity"]
```

- **`Ticker`** بيحرك "head" بسرعة ثابتة، ومش بيلحق النص فجأة لما توصل دفعة كبيرة.
- **العلامة المخفية** بتتحط قبل كل حرف بيظهر، وجواها مستوى الشفافية. الـ `FadeSyntax` بيحولها لعنصر `fade`، والـ `FadeBuilder` بيرسمه **بنفس الستايل** (فالـ bold بيفضل bold) بس أشفّ.
- **رموز الـ Markdown** (`* # - 1.`) مبتاخدش علامة، فالتنسيق مبيبوظش. ومفيش fade جوه الـ code، علشان الـ code بيعرض الحروف زي ما هي والعلامة كانت هتبان مربع.
- الرد القديم بيظهر على طول، ولو "تقليل الحركة" مفعّل في الجهاز، مفيش أنيميشن.

### 4.7 زرار "تم" فوق الكيبورد

`KeyboardDoneBar` في `MaterialApp.builder` بيظهر لما الكيبورد يفتح. وبيزوّد ارتفاعه على `viewInsets`، فكل `Scaffold` بيرفع محتواه فوقه.

### 4.8 الترجمة بـ gen-l10n

`app_ar.arb` و `app_en.arb` ← `flutter gen-l10n` بيطلع `AppLocalizations`، فلو مفتاح ناقص بيبان كـ compile error. والعربي فصحى بسيطة ومفيهوش جمل عدّ زي "{} من {}".

## 5. مشاكل قابلتنا وحليناها

| المشكلة | السبب | الحل |
|---|---|---|
| iOS build فشل | الـ Pods كانت على iOS 13، و Xcode الجديد مبيقبلهاش | `post_install` في الـ `Podfile` يخلي كل pod على 16.0 |
| تحذير `prefer_initializing_formals` | constructor بياخد parameter ويحطه في field خاص | `this._client` (private named initializing formal في Dart 3.12) |
| تيست بيقع بعد `dispose` | الـ `Ticker` كان بيتعمل lazily جوه `dispose` | بقى `Ticker?` وبيتعمل أول ما يتحرك بس |
| الكتابة سريعة جداً | الـ catch-up كان بيخلّص أي دفعة في أقل من نص ثانية | سرعة أساسية 30، وحد أقصى 70 حرف/ث |
| `bloc_test` مالوش لازمة | تيستات الـ Cubit اتكتبت بـ `test` + `mocktail` | شيلناه |

## 6. تشغيل وتجربة

```bash
cd backend && dotnet run --project src/AiAssistant.Api
```

```bash
cd app && flutter run
```

```bash
cd app && flutter analyze && flutter test
```

عايز تغيّر سرعة الكتابة؟ غيّر `_baseSpeed` و `_maxSpeed` في `streaming_markdown.dart`.

## 7. خريطة الملفات

```text
app/lib/
  main.dart · app.dart
  core/            app_config · theme/app_theme · text_direction · widgets/keyboard_done_bar
  l10n/            app_ar.arb · app_en.arb
  features/chat/
    domain/        chat_message · chat_failure · chat_repository
    data/          sse_parser · chat_remote_data_source · chat_local_data_source · chat_repository_impl
    presentation/  cubit/ · chat_page · widgets/ (message_bubble, streaming_markdown, fade_tail, chat_input, ...)
app/test/features/chat/   33 تيست
```

## 8. الجاي

- لسه محتاجين نجرب Stop و Retry بالإيد، ونجرب على Android emulator.
- المرحلة 03: الصوت (speech_to_text) والصور (image_picker ← حقل `image` اللي الـ backend بيقبله).
