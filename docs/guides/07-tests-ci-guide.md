# Guide 07: التيستات والـ CI، عملناها إزاي

> الخطة: [07-tests-ci-plan.md](../features/07-tests-ci-plan.md). المتطلبات: QA-2 … QA-5، و NF-4.

## الفكرة في سطر

أي push على GitHub بيشغّل كل التيستات لوحده. ولو حاجة اتكسرت، الـ badge في الـ README بيبقى أحمر.

```mermaid
flowchart TB
  subgraph CI["GitHub Actions (كل push)"]
    B["backend · ubuntu<br/>dotnet test (62)"]
    A["app · ubuntu<br/>format → analyze → flutter test (109)"]
  end
  subgraph Local["على جهازك"]
    I["integration_test<br/>simulator + HttpServer وهمي"]
  end
```

## 1. هرم التيستات عندنا

| النوع | بيختبر إيه | أمثلة | سرعته |
|---|---|---|---|
| **unit** | حتة واحدة لوحدها | `sse_parser_test`، `chat_cubit_test` | ملي ثانية |
| **widget** | شاشة أو widget، والباقي وهمي | `chat_page_test`، `drawing_render_test` | ثواني |
| **integration** | التطبيق كله على جهاز حقيقي | `integration_test/chat_flow_test` | دقيقة (منها build) |

كل ما تطلع في الهرم، الثقة بتزيد بس السرعة بتقل. علشان كده عندنا integration test **واحد** بس للسيناريو الأساسي.

## 2. تيست الشاشة كلها (QA-3)

`test/features/chat/chat_page_test.dart` بيفتح `App` الحقيقية. الحاجة الوحيدة الوهمية فيها هي الـ repository.
كل طلب بياخد `StreamController` جديد، فإحنا اللي بنقرر إمتى الرد يوصل، أو يفشل، أو يخلص:

```dart
when(() => repository.streamReply(any(), cancel: any(named: 'cancel')))
    .thenAnswer((invocation) {
  final reply = StreamController<String>();
  replies.add(reply);
  // زي الـ data source الحقيقي: Stop بيقفل الاتصال.
  (invocation.namedArguments[#cancel] as Future<void>)
      .then((_) => reply.close());
  return reply.stream;
});
```

الميكروفون والـ OCR والـ PDF وهميين، وموجودين في مكان واحد هو `test/helpers/test_app.dart`:

```dart
App testApp(ChatRepository repository) => App(
  repository: repository,
  transcriber: _Transcriber(),
  createRecorder: _Recorder.new,
  textRecognizer: _Recognizer(),
  replyExporter: _Exporter(),
);
```

### درس: `pump(300ms)` مش معناه "استنى 300ms"

`pump(duration)` بيقدّم الساعة وبعدين بيرسم **frame واحد بس**. فالأنيميشن اللي بيبدأ بعد الضغطة لسه في أوله.
علشان نقيس NF-4 (Stop أقل من 300ms) صح:

```dart
await tester.tap(find.byKey(const ValueKey('stop')));
await tester.pump();                                  // الـ frame اللي بعد الضغطة
await tester.pump(const Duration(milliseconds: 250)); // switch الزرار 200ms خلص
expect(find.byKey(const ValueKey('stop')), findsNothing);
```

ونفس الفكرة قبل الإرسال: بعد `enterText` محتاجين `pumpAndSettle()`، علشان زرار الميكروفون يخلص تحوّله لزرار Send.
من غيرها الضغطة بتيجي على الزرار القديم وهو بيختفي، فمش بتوصل.

## 3. Integration test بـ backend وهمي (QA-4)

```mermaid
sequenceDiagram
  participant T as التيست
  participant App as App (simulator)
  participant S as HttpServer (localhost:port)
  participant H as Hive (temp dir)
  T->>App: اكتب "أهلاً" + Send
  App->>S: POST /api/chat/stream
  S-->>App: data: {"type":"delta"} × 3
  S-->>App: data: {"type":"done"}
  App->>H: احفظ الرسالتين
  T->>H: الرد اتحفظ done ✅
```

- **الـ backend الوهمي** هو `HttpServer` حقيقي من `dart:io`، شغال **جوه التيست نفسه** على port فاضي (`bind(..., 0)`).
  ولأن الـ simulator شايف `localhost` بتاع الماك، التطبيق بيكلمه كأنه الـ backend الحقيقي.
- كل حاجة تانية حقيقية: `ChatRemoteDataSource`، والـ SSE parser، و Hive (في فولدر مؤقت علشان ميلمسش محادثاتك).
- **مفيش `pumpAndSettle` بعد الإرسال**، لأن الرد بياخد وقت حقيقي على الشبكة. بدلها `_waitFor` بيرسم frames لحد ما النص يظهر، أو يفشل بعد 15 ثانية.

```bash
cd app
flutter test integration_test -d "iPhone 18 Pro"
```

**ليه مش في الـ CI؟** محتاج macOS runner عليه simulator. ده أبطأ بكتير، ودقايقه في GitHub بتتحسب بعشر أضعاف دقايق ubuntu.

## 4. GitHub Actions (QA-5)

`.github/workflows/ci.yml` فيه jobين بيشتغلوا في نفس الوقت:

```yaml
backend:
  steps:
    - uses: actions/setup-dotnet@v6
      with: { global-json-file: backend/global.json }  # نفس نسخة .NET بتاعتك
    - run: dotnet test

app:
  steps:
    - uses: subosito/flutter-action@v2
      with: { channel: stable, flutter-version: 3.44.9, cache: true }
    - run: dart format --output=none --set-exit-if-changed lib test integration_test
    - run: flutter analyze
    - run: flutter test
```

- **من غير أي secrets:** تيستات الـ backend بتستخدم Gemini وهمي، فمفتاح Gemini مش بيدخل GitHub خالص.
- **نسخة Flutter ثابتة:** لو نزلت نسخة جديدة فيها lint جديد، الـ CI مش هيتكسر لوحده.
- **`concurrency`:** لو عملت push ورا push، الـ run القديم بيتلغي.
- **`dart format --set-exit-if-changed`:** أي ملف مش متظبط الـ format بتاعه بيوقّع الـ CI.

## 5. القرار: من غير `bloc_test`

الـ SRS كان مكتوب فيه `bloc_test`، بس تيستات الـ Cubit الحالية بتعمل نفس الحاجة بـ `test` عادي و `mocktail`.
مثلاً الـ emit بعد `close()`:

```dart
test('a reply that arrives after close does not throw', () async {
  await cubit.send('Hi');
  await cubit.close();

  // من غير checks الـ isClosed / stale، دي كانت هترمي StateError.
  reply
    ..add('late text')
    ..addError(const ChatFailure(ChatFailureKind.server));
  await pump();

  expect(cubit.isClosed, isTrue);
});
```

لو ضفنا package جديد علشان نعيد كتابة تيستات شغالة، مش هنكسب حاجة.

## الأرقام

| | قبل | بعد |
|---|---|---|
| تيستات Flutter | 106 | 109 (+ integration 1) |
| تيستات Backend | 62 | 62 |
| CI | ❌ | ✅ مع كل push |
