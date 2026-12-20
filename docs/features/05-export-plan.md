# Feature 05 — حفظ الرد PDF (+ قرار الصور)

> الحالة: **اتنفذت** (2026-12-20). EX-2 (الصور) فضلت في الانتظار. الشرح: [05-export-guide.md](../guides/05-export-guide.md).
> المتطلبات: EX-1، EX-3 (وقرار في EX-2) من [01-srs.md](../01-srs.md).
> المستخدم قدّم قايمة الانتظار على Tests + CI، فالمرحلة دي بقت 05، و Tests + CI بقت 06، والعرض بقى 07.

## 1. الهدف

تحت كل رد خلص من الموديل يبقى فيه زرار **"حفظ PDF"**. الزرار بيحوّل الـ Markdown لملف PDF على الموبايل،
بخط عربي سليم، ومن غير نت، وبعدين يفتح قايمة المشاركة علشان تبعته أو تحفظه في الملفات.
والموديل يبطل يقول "لا يمكنني إنشاء PDF".

## 2. الصورة

```mermaid
flowchart LR
  R[رد خلص<br/>Markdown] --> B[زرار PDF]
  B --> P[md.Document.parse<br/>الـ AST]
  P --> W[pdf widgets<br/>عناوين، فقرات، قوائم، كود، جداول]
  F[(assets/fonts<br/>Noto Naskh Arabic + Noto Sans)] --> W
  W --> File[temp/reply-2026-12-20.pdf]
  File --> S[share_plus<br/>قايمة المشاركة]
```

## 3. اللي لقيناه قبل الخطة

| الحاجة | النتيجة |
|---|---|
| موديلات الصور (EX-2) | المفتاح شايف `gemini-2.5-flash-image` و `gemini-3.1-flash-image` و `gemini-3-pro-image`، **بس حد الـ free tier = 0**، والطلب بيرجع `429 limit: 0`. توليد الصور محتاج تفعيل الدفع |
| `printing 6.0.0` | محتاج Dart 3.13، وإحنا على 3.12.2. علشان كده هنستخدم `share_plus` |
| الخط العربي | Noto Naskh Arabic (رخصة OFL) موجود على GitHub بتاع notofonts، Regular و Bold |

## 4. القرارات (اتوافق عليها)

| # | القرار | اقتراحي | ليه |
|---|---|---|---|
| 1 | packages | `pdf: ^3.14.0` و `share_plus: ^13.3.1` | `pdf` بيعمل الملف على الموبايل، وبيدعم تشكيل الحروف العربي و RTL. و `share_plus` بيفتح قايمة المشاركة |
| 2 | الخطوط | ننزّل `NotoNaskhArabic-Regular/Bold.ttf` و `NotoSans-Regular/Bold.ttf` (حوالي 1 MB) في `app/assets/fonts/` | من غير خط عربي جوه الملف، الحروف هتطلع مربعات. والخطوط جوه التطبيق، فمش محتاجين نت |
| 3 | مكان الزرار | صف صغير تحت الرد اللي خلص: 📋 نسخ و 📄 PDF | الضغطة الطويلة للنسخ بتفضل زي ما هي. والصف بيظهر بـ fade لما الرد يخلص |
| 4 | Markdown ← PDF | نمشي على الـ AST بتاع `markdown` (موجود أصلاً) | نفس الـ parser اللي بيعرض الرد، فالـ PDF هيطلع بنفس الشكل |
| 5 | اتجاه الفقرات | كل فقرة بتاخد اتجاهها من نصها (`textDirectionOf`) | زي الفقاعة بالظبط |
| 6 | EX-2 الصور | **نأجلها** لحد ما تقرر موضوع الدفع (شوف 8) | الـ free tier مش بيسمح |

## 5. الملفات

```text
app/
  assets/fonts/NotoNaskhArabic-{Regular,Bold}.ttf, NotoSans-{Regular,Bold}.ttf
  pubspec.yaml                                   + pdf, share_plus, assets
  lib/features/export/
    domain/reply_exporter.dart                   العقد
    data/markdown_pdf.dart                       Markdown AST ← pdf widgets
    data/pdf_reply_exporter.dart                 الخطوط + الملف + المشاركة
    presentation/export_cubit.dart               busy / done / failed
  lib/features/chat/presentation/widgets/
    reply_actions.dart                           جديد: 📋 و 📄 تحت الرد
    message_bubble.dart                          يعرض reply_actions
  test/features/export/
backend/src/AiAssistant.Api/Gemini/GeminiOptions.cs   EX-3: الـ system prompt
```

## 6. الخطوات

### 1. نجرّب العربي في `pdf` الأول

ملف فيه عنوان عربي، وفقرة فيها عربي وإنجليزي، وقايمة، وكود. نفتحه ونتأكد إن الحروف متوصّلة والاتجاه صح.
ولو السطر المخلوط باظ، بنقسم الفقرة لأجزاء، كل جزء بلغة.

### 2. Markdown ← PDF

```dart
// lib/features/export/data/markdown_pdf.dart
List<pw.Widget> markdownToPdf(String markdown, PdfFonts fonts) {
  final nodes = md.Document(extensionSet: md.ExtensionSet.gitHubFlavored)
      .parseLines(markdown.split('\n'));
  return [for (final node in nodes) ..._block(node, fonts)];
}

// h1..h3 → pw.Header / أكبر، p → pw.Paragraph، ul/ol → نقط/أرقام،
// pre → صندوق بخط ثابت، blockquote → خط جنبه، hr → pw.Divider، table → pw.Table
// strong / em جوه الفقرة → pw.TextSpan بالـ bold / italic
```

### 3. الملف والمشاركة

```dart
// lib/features/export/data/pdf_reply_exporter.dart
Future<void> export(String markdown, {required String title}) async {
  final fonts = await PdfFonts.load();          // rootBundle, مرة واحدة
  final doc = pw.Document(theme: fonts.theme)
    ..addPage(pw.MultiPage(build: (_) => markdownToPdf(markdown, fonts)));
  final file = File('${(await getTemporaryDirectory()).path}/$fileName.pdf');
  await file.writeAsBytes(await doc.save());
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
}
```

### 4. `ExportCubit` (safe emit)

- `busy` ← الزرار عليه spinner، والضغطة التانية ما بتعملش حاجة.
- لو حصل خطأ ← SnackBar بيقول "تعذّر إنشاء الملف".
- وبعد أي `await`، نتأكد من `isClosed` قبل `emit`.

### 5. صف الأزرار تحت الرد

```dart
// reply_actions.dart — بيظهر بس لما الرد يخلص (status done)
Row(children: [
  IconButton(tooltip: l10n.copy, icon: Icon(Icons.copy_rounded), ...),
  IconButton(tooltip: l10n.savePdf, icon: Icon(Icons.picture_as_pdf_outlined), ...),
])
```

بيظهر بـ fade (200ms). الأيقونات صغيرة ولونها `onSurfaceVariant`.

### 6. EX-3: الـ system prompt

```text
If the user asks for a PDF or a file, write the full content normally and tell them
to tap "Save as PDF" under the reply. Never say you can't create files.
```

تيست في الـ backend: الـ prompt الافتراضي فيه الجملة دي.

### 7. الترجمة

| key | العربية | English |
|---|---|---|
| copy | نسخ | Copy |
| savePdf | حفظ PDF | Save as PDF |
| exportFailed | تعذّر إنشاء الملف. حاول مرة أخرى. | Couldn't create the file. Try again. |

### 8. التيستات

- `markdownToPdf`: عنوان وقايمة وكود وجدول ← عدد ونوع الـ widgets صح، وفقرة عربي ← `TextDirection.rtl`.
- الـ exporter: الملف اتعمل ومش فاضي، وأوله `%PDF`.
- `ExportCubit`: busy ← done، والخطأ ← failed، ومفيش `emit` بعد `close()`.
- Widget: صف الأزرار مش بيظهر أثناء الكتابة، وبيظهر لما الرد يخلص.

## 7. إمتى نقول خلصت؟

- [x] `analyze` و `test` في التطبيق (91) والـ backend (61) ناجحين.
- [x] رد فيه عنوان وقايمة وجدول وعربي وإنجليزي ← PDF الحروف العربي فيه متوصّلة، والاتجاه صح، ومن غير مربعات (والإيموجي بيتشال).
- [ ] الملف بيتفتح من قايمة المشاركة على iOS ✅ (iPhone 18 Pro: "PDF • 19 KB" و Save to Files و Print) و Android ⏳ (على موبايلك).
- [x] نطلب "اعملي PDF عن …" ← الموديل يكتب المحتوى ويقول دوس "حفظ PDF"، ومش بيقول "لا يمكنني" (اتجرب على 5081).

## 8. اتعلمناه أثناء التنفيذ

- مكتبة `pdf` بتوصّل الحروف العربي، بس السطر اللي فيه عربي وإنجليزي مع بعض محتاج مساعدة (`bidi_spans.dart`):
  كل لغة بخطها، والأقواس تتعكس، والعلامات اللي بين اللغتين تتقلب في الفقرة العربي.
  والعربي جوه سطر إنجليزي بيدخل كقطعة RTL لوحده.
- الفقرة القصيرة بتنكمش على نصها، و `pdf` بيحطها شمال حتى لو عربي، فلفّيناها في `Align` على حسب الاتجاه.
- الخطوط اللي معانا مفيهاش إيموجي (💡 📄)، فبنشيلها من الـ PDF بس، والفقاعة بتفضل زي ما هي.
- الـ system prompt بقى في الكود (`GeminiOptions.DefaultSystemPrompt`) مش في `appsettings.json`،
  علشان التيست يختبر الـ prompt اللي بيشتغل فعلاً.

## 9. EX-2 (الصور): الاختيارات

| الاختيار | التكلفة | النتيجة |
|---|---|---|
| تفعيل الدفع في Google AI Studio | بتدفع على كل صورة | صور حقيقية، و endpoint جديد `/api/image` |
| الموديل يكتب **SVG** والتطبيق يعرضه (`flutter_svg`) | مجاني (موديل النص) | رسومات بسيطة وأشكال توضيحية بس، مش صور حقيقية |
| نسيبها في قايمة الانتظار | — | — |
