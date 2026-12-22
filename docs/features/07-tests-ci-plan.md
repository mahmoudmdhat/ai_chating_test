# المرحلة 07: Tests + CI

> الحالة: **اتنفذت** (2026-12-22). المتطلبات: QA-2 … QA-5، و NF-4.

## 1. الهدف

كل push على GitHub يشغّل `dotnet test` و `flutter analyze` و `flutter test` لوحده.
وكمان نضيف التيستات اللي ناقصة: شاشة الشات (إرسال، Stop، Retry)، وسيناريو كامل بـ backend وهمي.

## 2. إحنا فين دلوقتي

| ID | المطلوب | الحالة دلوقتي |
|---|---|---|
| QA-1 | xUnit للـ backend | ✅ موجود (62 تيست) |
| QA-2 | unit للـ Cubit وللـ SSE parser | ✅ موجود (`chat_cubit_test`، `sse_parser_test`)، بـ `mocktail` من غير `bloc_test` |
| QA-3 | widget test لشاشة الشات | ❌ مفيش تيست بيفتح `ChatPage` كلها |
| QA-4 | integration test بـ backend وهمي | ❌ مفيش `integration_test/` |
| QA-5 | GitHub Actions | ❌ مفيش `.github/` |
| NF-4 | Stop يوقف الـ UI في أقل من 300ms | ❌ ملهوش تيست |

## 3. الرسمة

```mermaid
flowchart LR
  P[git push] --> GA[GitHub Actions]
  GA --> B[backend job<br/>ubuntu · dotnet test]
  GA --> A[app job<br/>ubuntu · format · analyze · test]
  A --> W[widget: ChatPage<br/>إرسال · Stop · Retry]
  A --> U[unit: Cubit · SSE · PDF · SVG]
  L[على جهازك] --> I[integration_test<br/>simulator + HttpServer وهمي]
```

## 4. الخطوات

### خطوة 1: widget test لشاشة الشات (QA-3 و NF-4)

ملف جديد `app/test/features/chat/chat_page_test.dart`. بيفتح `App` كلها، و repository وهمي بـ `mocktail`،
والرد جاي من `StreamController` إحنا اللي بنتحكم فيه:

```dart
testWidgets('Stop ends the reply at once and keeps the text', (tester) async {
  await tester.pumpWidget(buildApp(repository));
  await tester.enterText(find.byType(TextField), 'Hi');
  await tester.tap(find.byKey(const ValueKey('send')));
  reply.add('Hello the');
  await tester.pump(const Duration(seconds: 1));

  await tester.tap(find.byKey(const ValueKey('stop')));
  await tester.pump(const Duration(milliseconds: 300)); // NF-4

  expect(find.byKey(const ValueKey('stop')), findsNothing);
  expect(find.textContaining('Hello'), findsOneWidget);
});
```

هيبقى فيه 3 تيستات:
- **إرسال:** فقاعة المستخدم بتظهر، وبعدها الرد بيتكتب ويخلص.
- **Stop:** الزرار بيختفي في أقل من 300ms، والنص اللي وصل بيفضل.
- **Retry:** الـ stream بيرجع `ChatFailure`، فيظهر الخطأ وزرار Retry. الضغطة عليه بتجيب رد جديد مكان الرد الفاشل.

### خطوة 2: integration test بـ backend وهمي (QA-4)

- نضيف `integration_test` في `dev_dependencies`. ده جزء من Flutter SDK نفسه، مش package من برّه، بس محتاج موافقتك.
- الـ backend الوهمي هو `HttpServer` حقيقي على `localhost` جوه التيست. بيرد بـ SSE بنفس شكل الـ backend بتاعنا.
- الـ data source والـ SSE parser والـ Hive كلهم الحقيقيين، فبنختبر السلسلة كلها.

```dart
final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
server.listen((req) async {
  req.response.headers.contentType = ContentType('text', 'event-stream');
  for (final word in ['أهلاً', ' بيك']) {
    req.response.write('data: ${jsonEncode({'text': word})}\n\n');
    await req.response.flush();
  }
  req.response.write('data: [DONE]\n\n');
  await req.response.close();
});
// App(repository: ChatRepositoryImpl(remote: ChatRemoteDataSource(
//   baseUri: Uri.parse('http://localhost:${server.port}/'), ...)))
```

> شكل الـ `data:` هيتظبط على شكل الـ SSE الحقيقي اللي `sse_parser.dart` بيفهمه.

بيشتغل على الـ simulator:

```bash
flutter test integration_test -d "iPhone 18 Pro"
```

**مش هيشتغل في الـ CI.** محتاج macOS runner و simulator، وده بطيء وبيستهلك دقايق أكتر بعشر مرات. هنكتب في الـ README إزاي تشغّله local.

### خطوة 3: GitHub Actions (QA-5)

ملف جديد `.github/workflows/ci.yml`، فيه jobين بيشتغلوا مع بعض:

```yaml
name: CI
on:
  push:
  pull_request:

jobs:
  backend:
    runs-on: ubuntu-latest
    defaults: { run: { working-directory: backend } }
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-dotnet@v4
        with: { global-json-file: backend/global.json }
      - run: dotnet test

  app:
    runs-on: ubuntu-latest
    defaults: { run: { working-directory: app } }
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with: { flutter-version: 3.44.9, channel: stable, cache: true }
      - run: flutter pub get
      - run: dart format --output=none --set-exit-if-changed lib test
      - run: flutter analyze
      - run: flutter test
```

- **مفيش أي مفتاح Gemini في الـ CI.** تيستات الـ backend بتستخدم Gemini وهمي.
- نسخة Flutter ثابتة (3.44.9)، علشان الـ CI ميتكسرش لوحده لما تنزل نسخة جديدة.
- `dart format` نضيف دلوقتي (0 ملفات اتغيرت)، فدخوله في الـ CI مش هيكسر حاجة.

### خطوة 4: badge و docs

- badge للـ CI في أول `README.md`.
- نحدّث الـ SRS: QA-2 … QA-5 تبقى ✅ 07. ونكتب جنب QA-2 إنها اتعملت بـ `mocktail` من غير `bloc_test`.
- نكتب الـ guide `docs/guides/07-tests-ci-guide.md`.

## 5. القرارات (اتوافق عليها 2026-12-22)

1. **`bloc_test`:** اقتراحي **منضيفوش**. تيستات الـ Cubit الحالية (12 تيست) بتغطي نفس الحاجة بـ `test` عادي، وبتعدّي. لو ضفناه هنعيد كتابة تيستات شغالة من غير فايدة حقيقية.
2. **`integration_test` (من الـ SDK):** محتاجينه لخطوة 2.
3. **الـ integration test local بس، مش في الـ CI:** للسبب اللي في خطوة 2.

## 6. خلصنا لما

- [x] `flutter test` فيه تيستات `ChatPage` الـ 3 (إرسال، Stop أقل من 300ms، Retry)، وكلهم بيعدّوا (109 تيست).
- [x] `flutter test integration_test` بيعدّي على الـ simulator (iPhone 18 Pro) بالـ backend الوهمي.
- [x] أول push بعد المرحلة دي: الـ jobين خضر على GitHub، والـ badge بيقول passing (run 51087994730، backend 24s و app 2m5s).

## 7. اتغير إيه وقت التنفيذ

- **الـ fakes بتاعة الجهاز في مكان واحد:** `test/helpers/test_app.dart` فيه `testApp(repository)`.
  بيرجّع `App` كاملة بميكروفون و OCR و PDF وهميين، وبيستخدمه تيست الشاشة والـ integration test الاتنين.
- **تيست الـ Stop:** `pump(300ms)` لوحده مش كفاية. ده بيرسم frame واحد بس، وأنيميشن الزرار (200ms) بيبدأ فيه.
  فبقى `pump()` (الـ frame اللي بعد الضغطة) وبعدين `pump(250ms)`، والاتنين مع بعض أقل من 300ms.
- **شكل الـ SSE في الـ backend الوهمي:** `data: {"type":"delta","text":"..."}` وفي الآخر `{"type":"done"}`، زي الـ backend الحقيقي بالظبط.
- **نسخ الـ actions:** `checkout@v7` و `setup-dotnet@v6` و `flutter-action@v2`، ودي آخر نسخ.
- **`dart format` في الـ CI** بيفحص `integration_test/` كمان.
