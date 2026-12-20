# Feature 06 — رسومات SVG في الشات (EX-2 ببلاش)

> الحالة: **اتنفذت** (2026-12-20). الشرح: [06-svg-drawings-guide.md](../guides/06-svg-drawings-guide.md).
> المتطلبات: EX-2 من [01-srs.md](../01-srs.md)، بالطريقة المجانية.
> ترقيم المراحل: 06 الرسومات، 07 Tests + CI، 08 العرض.

## 1. الهدف

لما المستخدم يطلب رسمة ("ارسم لوجو لمحل قهوة"، "اعمل diagram للـ login")، الموديل بيكتب **كود SVG**،
والتطبيق بيرسمه كصورة جوه الفقاعة. ومن غير موديل صور، ومن غير فلوس، ومن غير endpoint جديد.

## 2. الصورة

```mermaid
flowchart LR
  U[ارسم لوجو قهوة] --> G[Gemini النص<br/>system prompt]
  G --> R["رد فيه ```svg ... ```"]
  R --> P{الرد خلص؟}
  P -- لا --> L[مكان الرسمة<br/>جارٍ الرسم…]
  P -- أيوه --> C[تنضيف + حد الحجم]
  C --> S[SvgPicture.string<br/>في الفقاعة]
  S --> V[ضغطة: ملء الشاشة + تكبير<br/>+ مشاركة PNG]
  S --> PDF[حفظ PDF:<br/>pw.SvgImage]
```

## 3. ليه SVG؟

| | SVG من موديل النص | موديل صور حقيقي |
|---|---|---|
| التكلفة | ببلاش (نفس الـ free tier) | دفع على كل صورة (حد الـ free tier = 0) |
| بينفع في | لوجو، أيقونة، diagram، رسم بسيط، شارت | صور حقيقية |
| الحجم | بضعة KB، وبيتكبّر من غير ما يبوظ | مئات الـ KB |

## 4. القرارات

| # | القرار | اقتراحي |
|---|---|---|
| 1 | package | `flutter_svg: ^2.6.0` (اختارته في السؤال). جربته `--dry-run` وبيتسطب على Dart 3.12 |
| 2 | إزاي الموديل يبعت الرسمة | code block بلغة `svg` جوه الـ Markdown، فمش محتاجين نغيّر الـ API |
| 3 | أثناء الكتابة | مكان ثابت فيه "جارٍ الرسم…"، علشان الكود الطويل ما يتكتبش حرف حرف |
| 4 | الأمان | نشيل `<script>` و `foreignObject` و `on*=` وأي رابط خارجي، وحد أقصى **200 KB**. ولو باظ نعرض الكود عادي |
| 5 | بعد الرسمة | ضغطة تفتحها ملء الشاشة (`InteractiveViewer`)، وفيها زرار مشاركة PNG |
| 6 | PDF | الرسمة تتحط في الـ PDF بـ `pw.SvgImage` (موجود في `pdf`) |

## 5. الملفات

```text
backend/src/AiAssistant.Api/Gemini/GeminiOptions.cs     + جملة الرسم في الـ prompt
app/lib/features/drawing/
  domain/svg_sanitizer.dart                             تنضيف + حد الحجم
  presentation/svg_block_builder.dart                   ```svg ← رسمة (MarkdownElementBuilder)
  presentation/drawing_viewer_page.dart                 ملء الشاشة + مشاركة PNG
app/lib/features/chat/presentation/widgets/streaming_markdown.dart   + builder الـ pre
app/lib/features/export/data/markdown_pdf.dart          + svg ← pw.SvgImage
```

## 6. الخطوات

### 1. الـ system prompt (backend)

```text
When the user asks for an image, drawing, logo, icon or diagram, draw it as SVG:
one ```svg code block with a viewBox, no scripts, no external links, no embedded images,
then one short line describing it. Never say you cannot draw or create images.
```

وتيست في `GeminiOptionsTests` بيتأكد إن الجملة دي موجودة.

### 2. التنضيف

```dart
// domain/svg_sanitizer.dart
String? sanitizeSvg(String code) {
  if (code.length > 200 * 1024 || !code.contains('<svg')) return null;
  return code
      .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<foreignObject[\s\S]*?</foreignObject>', caseSensitive: false), '')
      .replaceAll(RegExp(r'\son\w+="[^"]*"', caseSensitive: false), '')
      .replaceAll(RegExp(r'(xlink:)?href="(?!#)[^"]*"'), ''); // اللينكات الداخلية بس (#id)
}
```

### 3. الرسمة في الفقاعة

```dart
// svg_block_builder.dart — بيمسك الـ <pre><code class="language-svg">
@override
Widget? visitElementAfterWithContext(context, element, style, parent) {
  final code = element.textContent;
  final svg = isStreaming ? null : sanitizeSvg(code);
  if (svg == null) return isStreaming ? const DrawingPlaceholder() : null; // null = كود عادي
  return GestureDetector(
    onTap: () => DrawingViewerPage.open(context, svg),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 320),
      child: SvgPicture.string(svg, errorBuilder: (_, __, ___) => CodeFallback(code)),
    ),
  );
}
```

بتظهر بـ fade و scale من 0.95 (250ms)، ومن غير حركة لو reduced motion.

### 4. ملء الشاشة + PNG

`InteractiveViewer` للتكبير، وزرار مشاركة بيرسم الـ SVG لـ PNG (`vg.loadPicture` ← `toImage` ← png)،
وبعدين `share_plus`.

### 5. في الـ PDF

```dart
case 'pre' when _isSvg(node):
  final svg = sanitizeSvg(node.textContent);
  if (svg != null) return [pw.SizedBox(height: 240, child: pw.SvgImage(svg: svg))];
```

### 6. الترجمة

| key | العربية | English |
|---|---|---|
| drawing | جارٍ الرسم… | Drawing… |
| openDrawing | عرض الرسمة | Open drawing |
| shareImage | مشاركة كصورة | Share as image |

## 7. التيستات

- `sanitizeSvg`: بيشيل script و onload و الرابط الخارجي، وبيرجع null لو أكبر من 200 KB أو مش SVG.
- Widget: أثناء الكتابة يظهر "جارٍ الرسم…"، وبعد ما يخلص تظهر الرسمة، والـ SVG البايظ يظهر كود.
- `markdownToPdf`: block الـ svg بيبقى `pw.SvgImage`.
- Backend: الـ prompt فيه جملة الرسم.

## 8. إمتى نقول خلصت؟

- [x] `analyze` و `test` في التطبيق (106) والـ backend (62) ناجحين.
- [x] "ارسم لوجو لمحل قهوة" ← رسمة تظهر في الفقاعة على iOS، والضغطة تفتحها ملء الشاشة. (الموديل رجّع SVG صح على 5081 ✅، والفقاعة اتجربت في تيست ✅، واتجربت على الـ simulator ✅)
- [x] حفظ PDF للرد ده ← الرسمة جوه الملف (اتجرب في تيست، والنص العربي جوه الرسمة سليم).
- [x] SVG فيه `<script>` ← بيتشال، والتطبيق ما بيقعش.

## 9. اتغيّر عن الخطة أثناء التنفيذ

- **الكتابة حرف حرف:** كود الـ SVG ممكن يبقى كذا KB، وكان هيتكتب في دقيقة. فبنبدّل كل رسمة بسطر قصير
  `=={0}==` قبل الكتابة (`splitDrawings`)، و `DrawingBlockSyntax` بيحوّل السطر ده لرسمة.
  ما سجّلناش builder على `pre`، علشان كان هيبوّظ شكل أي code block عادي.
- **الـ PDF:** كنا ناويين نستخدم `pw.SvgImage`، بس التيست بيّن إنه بيرسم النص اللي جوه الرسمة بخط Helvetica من غير
  ما يوصّل الحروف العربي، فوقع على "بُنّ". دلوقتي الرسمة بتتحول PNG بـ `flutter_svg` (نفس رسم الفقاعة)،
  والصورة دي هي اللي بتتحط في الـ PDF.
- مفيش Hero على الرسمة: لو رسمتين زي بعض ظهروا في الشاشة، الـ Hero كان هيقع بسبب tag مكرر.
