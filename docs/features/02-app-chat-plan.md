# Feature 02 — Flutter: Chat بالـ streaming (الأيام 3–5)

> الحالة: **متفق عليها** (2026-12-19).
> المتطلبات: CH-1 … CH-11، L10N-1 … L10N-4، NF-4 … NF-6، NF-8، NF-9 من [01-srs.md](../01-srs.md).
> الصوت والصورة والـ OCR **مش** في المرحلة دي (المرحلة 03 و 04)، بس الـ entity هيبقى فيه مكان للصورة من دلوقتي.

## 1. الهدف

شاشة شات واحدة: تكتب بالعربي أو الإنجليزي، الرد يظهر **كلمة بكلمة** كـ Markdown، تقدر توقفه (**Stop**) أو تعيده (**Retry**)، والمحادثة ترجع زي ما هي بعد قفل التطبيق.

## 2. الصورة

```mermaid
flowchart LR
  subgraph presentation
    Page[ChatPage] --> Cubit[ChatCubit]
    Page --> Bubble[MessageBubble<br/>Markdown + اتجاه لوحده]
    Page --> Input[ChatInput<br/>Send ↔ Stop]
  end
  subgraph domain
    Repo[[ChatRepository]]
    Msg[ChatMessage]
  end
  subgraph data
    Impl[ChatRepositoryImpl] --> Remote[ChatRemoteDataSource<br/>http + SseParser]
    Impl --> Local[ChatLocalDataSource<br/>Hive]
  end
  Cubit --> Repo
  Impl -.implements.-> Repo
  Remote -->|POST /api/chat/stream| API[.NET backend]
```

**إرسال رسالة:**

```mermaid
sequenceDiagram
  participant U as المستخدم
  participant C as ChatCubit
  participant R as Repository
  participant S as Backend (SSE)
  U->>C: send("اكتبلي فقرة")
  C->>C: user msg + model msg (streaming) → emit
  C->>R: save + streamReply(history, cancel)
  R->>S: POST
  loop delta
    S-->>R: data: {"type":"delta"}
    R-->>C: text
    C->>C: text += delta → emit
  end
  S-->>R: done
  C->>C: status = done → emit + save
  Note over U,C: Stop → cancel.complete() → الاتصال يتقفل → status = stopped والنص يفضل
```

## 3. القرارات ✅

### 3.1 الـ packages (تأكدت منها على pub.dev النهارده)

| Package | النسخة | ليه |
|---|---|---|
| `flutter_bloc` | ^9.1.2 | Cubit. (9.1.4 محتاجة Dart 3.14، وإنت على 3.12؛ pub هيختار 9.1.2 لوحده) |
| `equatable` | ^3.0.0 | مقارنة الـ state والـ entities من غير `==` يدوي |
| `http` | ^1.7.0 | الطلب + قراية الـ stream. فيه `AbortableRequest` للـ Stop |
| `hive_ce` + `hive_ce_flutter` | ^2.25 / ^2.6 | بدل `hive` (آخر نسخة 2022، متوقفة). `hive_ce` هو النسخة اللي المجتمع بيكمّلها، بنفس الـ API |
| `flutter_markdown_plus` | ^1.1.0 | ✅ متفق عليه. (`flutter_markdown` اتعلّم discontinued على pub.dev) |
| `flutter_localizations` (sdk) + `intl` | — | الترجمة (شوف 3.2) |
| dev: `bloc_test` + `mocktail` | ^10.0.1 / ^1.0.5 | تيستات الـ Cubit |

مش هنضيف `uuid` (الـ id = `microsecondsSinceEpoch`)، ولا `dio`.

### 3.2 الترجمة: `flutter gen-l10n` ✅

| | `flutter gen-l10n` (ARB) — اقتراحي | `easy_localization` (JSON) |
|---|---|---|
| Package زيادة | لأ (جوه Flutter) | أيوه |
| المفاتيح | typed: `l10n.sendHint` | strings: `'send_hint'.tr()` |
| الجمع العربي | ICU plurals (صفر/واحد/اتنين/قليل/كتير) | محدود |
| اللي متعود عليه | | ✅ (نبضة، و skill الـ translation-audit) |

اقتراحي `gen-l10n` لأنه رسمي ومن غير package، والـ ICU plurals بتحل قاعدة "الجمع العربي" اللي في `CLAUDE.md`. لو تحب تفضل على `easy_localization` زي نبضة، قولّي.

### 3.3 الـ bundle id ✅

`com.mesaco.ai_assistant` (`flutter create --org com.mesaco`).

### 3.4 أسلوب العربي ✅

**فصحى بسيطة**، من غير تشكيل متراكب.

## 4. الملفات

```text
app/
 ├── l10n.yaml
 ├── lib/
 │    ├── main.dart                         Hive init → wiring → App
 │    ├── app.dart                          MaterialApp: theme, ar/en, KeyboardDoneBar
 │    ├── l10n/app_ar.arb · app_en.arb
 │    ├── core/
 │    │    ├── app_config.dart              API_BASE_URL (dart-define / 10.0.2.2 / localhost)
 │    │    ├── theme/app_theme.dart         ColorScheme.fromSeed (light + dark)
 │    │    ├── text_direction.dart          اتجاه النص من أول حرف قوي
 │    │    └── widgets/keyboard_done_bar.dart
 │    └── features/chat/
 │         ├── domain/
 │         │    ├── chat_message.dart       id, role, text, status, failure?, imagePath?, createdAt
 │         │    ├── chat_failure.dart       network | rateLimited | tooLarge | badRequest | server
 │         │    └── chat_repository.dart    abstract
 │         ├── data/
 │         │    ├── sse_parser.dart         bytes → ChatStreamEvent (delta / done / error)
 │         │    ├── chat_remote_data_source.dart
 │         │    ├── chat_local_data_source.dart   Hive box of maps (no codegen)
 │         │    └── chat_repository_impl.dart
 │         └── presentation/
 │              ├── cubit/chat_cubit.dart · chat_state.dart
 │              ├── chat_page.dart
 │              └── widgets/ message_bubble.dart · chat_input.dart · typing_dots.dart · empty_chat.dart
 └── test/features/chat/
      ├── sse_parser_test.dart
      ├── chat_remote_data_source_test.dart   http MockClient
      ├── chat_local_data_source_test.dart
      └── chat_cubit_test.dart                bloc_test + mocktail
```

## 5. الشاشة

```text
┌────────────────────────────────────┐
│ AI Assistant                  🗑   │  ← مسح المحادثة (CH-8)
├────────────────────────────────────┤
│        ┌───────────────────┐       │
│        │ اكتبلي فقرة عن القطط│ ←RTL │  فقاعة المستخدم
│        └───────────────────┘       │
│ ┌──────────────────────────┐       │
│ │ **القطط** حيوانات ...▍    │       │  رد بيتكتب (Markdown)
│ └──────────────────────────┘       │
│ ┌──────────────────────────┐       │
│ │ ⚠ مش قادر أوصل للسيرفر    │       │  خطأ
│ │            [ إعادة المحاولة ] │   │  (CH-4)
│ └──────────────────────────┘       │
├────────────────────────────────────┤
│ [ اكتب رسالتك...            ] (■) │  ← Send يتحول Stop وقت الرد
├────────────────────────────────────┤
│                              تم ✓ │  ← فوق الكيبورد بس (NF-9)
└────────────────────────────────────┘
```

## 6. الخطوات

### خطوة 1 — إنشاء المشروع والإعدادات

```bash
cd app
flutter create . --project-name ai_assistant --org com.mesaco --platforms android,ios
flutter pub add flutter_bloc equatable http hive_ce hive_ce_flutter flutter_markdown_plus intl:any \
  'flutter_localizations:{"sdk":"flutter"}'
flutter pub add dev:bloc_test dev:mocktail
```

- Android: `minSdk = 26` (Android 8)، `INTERNET` في الـ manifest الأساسي، و `usesCleartextTraffic="true"` في **`src/debug/AndroidManifest.xml` بس** (الـ release مش هياخده).
- iOS: deployment target 16.0، و `NSAppTransportSecurity → NSAllowsLocalNetworking = true` (يسمح بـ localhost في الـ simulator).

```dart
// core/app_config.dart
abstract final class AppConfig {
  static const _fromDefine = String.fromEnvironment('API_BASE_URL');

  /// Android emulator sees the Mac as 10.0.2.2; iOS simulator shares the Mac's localhost.
  static String get apiBaseUrl => _fromDefine.isNotEmpty
      ? _fromDefine
      : (Platform.isAndroid ? 'http://10.0.2.2:5080' : 'http://localhost:5080');
}
```

### خطوة 2 — الـ domain

```dart
enum ChatRole { user, model }
enum MessageStatus { done, streaming, stopped, error }

class ChatMessage extends Equatable {
  const ChatMessage({required this.id, required this.role, required this.text,
      this.status = MessageStatus.done, this.failure, this.imagePath, required this.createdAt});
  // ... copyWith, toMap / fromMap
}

abstract interface class ChatRepository {
  Future<List<ChatMessage>> loadMessages();
  Future<void> saveMessages(List<ChatMessage> messages);
  Future<void> clear();

  /// Reply text piece by piece. Throws [ChatFailure]. Completing [cancel] closes the connection (Stop).
  Stream<String> streamReply(List<ChatMessage> history, {required Future<void> cancel});
}
```

### خطوة 3 — قراية الـ SSE في التطبيق

```dart
// data/sse_parser.dart — bytes → lines → events
Stream<ChatStreamEvent> parseSse(Stream<List<int>> bytes) => bytes
    .transform(utf8.decoder)          // يفك العربي صح حتى لو الحرف اتقسم على chunkين
    .transform(const LineSplitter())
    .where((line) => line.startsWith('data:'))
    .map((line) => ChatStreamEvent.fromJson(jsonDecode(line.substring(5).trim())));
```

```dart
// data/chat_remote_data_source.dart
final request = http.AbortableRequest('POST', uri, abortTrigger: cancel)
  ..headers['Content-Type'] = 'application/json'
  ..body = jsonEncode({'messages': history.map(_toDto).toList()});
final response = await _client.send(request);
if (response.statusCode != 200) throw ChatFailure.fromStatus(response.statusCode);
await for (final event in parseSse(response.stream)) {
  switch (event) {
    case DeltaEvent(:final text): yield text;
    case DoneEvent(): return;
    case ErrorEvent(): throw const ChatFailure.server();
  }
}
```

- الـ history: آخر **30** رسالة، من غير رسايل الخطأ ولا الردود الفاضية (CH-7).
- الأخطاء بتتحوّل لنوع (`network`، `rateLimited`، `tooLarge`، `badRequest`، `server`)، والشاشة بتعرض **نص مترجم** لكل نوع، مش رسالة السيرفر الإنجليزي.

### خطوة 4 — الحفظ بـ Hive (CH-6)

- Box واحد `chat`، مفتاح `messages` = `List<Map>`. من غير adapters ولا codegen.
- الحفظ: بعد رسالة المستخدم، وبعد ما الرد **يخلص / يقف / يفشل**. مش مع كل كلمة.
- لو التطبيق اتقفل والرد شغال، أول ما يفتح الرسالة دي تبقى `stopped`.

### خطوة 5 — الـ Cubit (القلب)

```dart
class ChatCubit extends Cubit<ChatState> {
  Completer<void>? _cancel;
  StreamSubscription<String>? _reply;
  int _request = 0;
  bool _isStale(int request) => isClosed || request != _request;

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isStreaming) return;          // CH-1, CH-5
    final user = ChatMessage.user(trimmed);
    final reply = ChatMessage.streamingReply();
    emit(state.copyWith(messages: [...state.messages, user, reply]));
    await _repository.saveMessages(state.messages);
    if (isClosed) return;
    _startReply(reply.id);
  }

  void stop() => _cancel?.complete();                          // CH-3
  Future<void> retry() async { /* يشيل فقاعة الخطأ ويبدأ رد جديد لآخر رسالة user */ } // CH-4

  void _startReply(String replyId) {
    final request = ++_request;
    _cancel = Completer<void>();
    _reply = _repository
        .streamReply(state.history, cancel: _cancel!.future)
        .listen(
          (delta) { if (!_isStale(request)) _appendText(replyId, delta); },
          // Stop makes http throw RequestAbortedException: that's "stopped", not an error.
          onError: (Object e) { if (!_isStale(request)) _finish(replyId,
              _cancel!.isCompleted ? MessageStatus.stopped : MessageStatus.error, e); },
          onDone: () { if (!_isStale(request)) _finish(replyId, _cancel!.isCompleted
              ? MessageStatus.stopped : MessageStatus.done); },
        );
  }

  @override
  Future<void> close() async {
    _cancel?.complete();     // يقفل الاتصال لو الصفحة اتقفلت
    await _reply?.cancel();
    return super.close();
  }
}
```

قاعدة `flutter-cubit-safe-emit`: كل `emit` بعد `await` عليه `isClosed` / `_isStale`، والـ stream بيتقفل في `close()`.

### خطوة 6 — الواجهة

| الجزء | التفاصيل |
|---|---|
| `MessageBubble` | المستخدم: نص عادي. الموديل: `MarkdownBody` بـ styleSheet من الثيم (CH-10). الاتجاه من `textDirectionOf(text)` (L10N-2). ضغطة طويلة ← نسخ + SnackBar (CH-9) |
| أول ما الرد يبدأ | `TypingDots` لحد أول كلمة، وبعدها النص + مؤشر `▍` |
| `ChatInput` | multiline، اتجاهه بيتغير مع أول حرف (L10N-3). زرار Send ↔ Stop بـ `AnimatedSwitcher` |
| القايمة | `ListView.builder(reverse: true)` ← بتفضل لازقة في الآخر وقت الـ streaming لوحدها (CH-11) |
| مسح المحادثة | أيقونة في الـ AppBar + Dialog تأكيد (CH-8) |
| فاضية | `EmptyChat`: جملة ترحيب + 2–3 اقتراحات تتضغط |
| الكيبورد | `KeyboardDoneBar` في `MaterialApp.builder` (NF-9) |
| الألوان | `ColorScheme.fromSeed` فاتح وغامق؛ ممنوع `Colors.*` (NF-8) |

```dart
// core/text_direction.dart
final _rtl = RegExp(r'[؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿]');
final _ltr = RegExp(r'[A-Za-z]');

TextDirection? textDirectionOf(String text) {
  for (final char in text.characters) {
    if (_rtl.hasMatch(char)) return TextDirection.rtl;
    if (_ltr.hasMatch(char)) return TextDirection.ltr;
  }
  return null; // أرقام / رموز بس ← اتجاه التطبيق
}
```

**الأنيميشن** (قاعدة `ui-simple-animation`): الفقاعة الجديدة fade + slide لفوق 250ms (للرسايل الجديدة بس، مش وقت التحميل)، و Send ↔ Stop بـ `AnimatedSwitcher`، والكل بيتلغي لو `MediaQuery.disableAnimationsOf` = true.

### خطوة 7 — الترجمة

| المفتاح | عربي | English |
|---|---|---|
| `appTitle` | AI Assistant | AI Assistant |
| `inputHint` | اكتب رسالتك | Type a message |
| `send` / `stop` | إرسال / إيقاف | Send / Stop |
| `retry` | إعادة المحاولة | Retry |
| `replyStopped` | تم إيقاف الرد | Reply stopped |
| `messageCopied` | تم نسخ الرسالة | Message copied |
| `clearChat` | مسح المحادثة | Clear chat |
| `clearChatBody` | سيتم حذف الرسائل من هذا الجهاز ولا يمكن استرجاعها. | Messages will be deleted from this device and can't be restored. |
| `clear` / `cancel` | مسح / إلغاء | Clear / Cancel |
| `emptyTitle` | كيف يمكنني مساعدتك؟ | How can I help you? |
| `errorNetwork` | تعذر الاتصال بالخادم. تأكد من أنه يعمل. | Can't reach the server. Make sure it's running. |
| `errorBusy` | الخدمة مشغولة الآن. حاول مرة أخرى بعد دقيقة. | The service is busy. Try again in a minute. |
| `errorTooLarge` | الرسالة كبيرة جدا. | The message is too large. |
| `errorBadRequest` | تعذر إرسال هذه الرسالة. | This message couldn't be sent. |
| `errorServer` | حدثت مشكلة في الرد. حاول مرة أخرى. | Something went wrong. Try again. |
| `keyboardDone` | تم | Done |

### خطوة 8 — التيستات

| الملف | بيختبر |
|---|---|
| `sse_parser_test` | delta / done / error، عربي متقسم على chunkين، سطور مش `data:` |
| `chat_remote_data_source_test` | الـ body صح، 400 / 413 / 429 ← نوع الخطأ، حدث `error` ← `server`، الـ history ≤ 30 ومن غير رسايل خطأ |
| `chat_local_data_source_test` | حفظ وتحميل، والرد اللي كان `streaming` يرجع `stopped` |
| `chat_cubit_test` | رسالة فاضية مبتتبعتش، الـ deltas في فقاعة واحدة، Stop بيسيب النص، خطأ ← Retry، مفيش إرسال وقت الرد، **مفيش StateError بعد `close()`** |

الـ widget test و integration test في المرحلة 05.

## 6.1 إضافة: كتابة حرف بحرف مع fade (طلب 2026-12-19)

**الهدف:** الرد يظهر بسرعة ثابتة ومريحة للعين، وكل حرف جديد يظهر بـ fade، بدل ما يظهر كجمل متقطعة على حسب ما توصل من الشبكة.

```mermaid
flowchart LR
  N[الشبكة: دفعات غير منتظمة] --> T[النص الكامل في الـ Cubit]
  T --> H["head يتحرك 45 حرف/ث<br/>ويسرع لو اتأخر"]
  H --> M["آخر 14 حرف: علامة شفافية مخفية"]
  M --> P[Markdown parser + FadeSyntax]
  P --> B["FadeBuilder: نفس الستايل + opacity"]
```

- `widgets/fade_tail.dart`: `markFadingTail` تحط علامة (حرف من الـ private use area) قبل كل حرف بيظهر. رموز الـ Markdown (`* # - 1.`) مبتاخدش علامة، فالتنسيق ميبوظش. مفيش fade جوه الـ code.
- `widgets/streaming_markdown.dart`: `Ticker` بيحرك الـ head. الرد القديم بيظهر على طول. ولو "تقليل الحركة" مفعّل، مفيش أنيميشن.
- `markdown` بقى dependency مباشرة (كان موجود أصلاً من خلال `flutter_markdown_plus`، فمفيش package جديدة).

```dart
child: StreamingMarkdown(
  text: message.text,
  isStreaming: message.isStreaming,
  styleSheet: _markdownStyle(theme, foreground),
),
```

## 7. إمتى نقول خلصت؟

- [x] `flutter analyze` نضيف و `flutter test` كله ناجح (33 تيست).
- [ ] على Android emulator و iPhone simulator: الرد بيظهر كلمة كلمة، و Stop بيوقف ويسيب النص، و Retry بيشتغل لما السيرفر يكون مقفول.
  - ✅ iPhone simulator: الرد بيظهر حرف بحرف مع fade، والـ Markdown سليم.
  - ⏳ Stop و Retry من الواجهة: متغطيين بتيستات الـ Cubit، بس لسه متجربوش بالإيد.
  - ⏳ Android emulator: لسه.
- [x] قفل التطبيق وفتحه ← المحادثة موجودة.
- [x] رسالة عربي ورسالة إنجليزي في نفس الشاشة، كل واحدة باتجاهها، والتطبيق بالعربي وبالإنجليزي.
- [x] `grep -rn "Colors\." lib/` مبيرجعش حاجة.

## 8. بعد ما نخلص

- نحدّث [app/README.md](../../app/README.md) (قسم "Next" والتشغيل).
- نكتب `docs/guides/02-app-chat-guide.md`.
