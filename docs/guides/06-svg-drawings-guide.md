# Guide 06 — رسومات SVG: عملناها إزاي

> الخطة: [06-svg-drawings-plan.md](../features/06-svg-drawings-plan.md). المتطلب: EX-2 (ببلاش).

## الفكرة في سطر

موديلات الصور مش متاحة في الـ free tier (الحد = 0). فبدل ما نجيب **صورة**، بنطلب من موديل النص **كود رسمة** (SVG)،
والتطبيق بيرسمه.

```mermaid
sequenceDiagram
  participant U as المستخدم
  participant G as Gemini (نص)
  participant S as StreamingMarkdown
  participant B as DrawingBuilder
  U->>G: ارسم لوجو لمحل قهوة
  G-->>S: "```svg <svg ...  (لسه بيوصل)"
  S->>S: splitDrawings ← "=={0}==" + drawings=[null]
  S->>B: drawing 0 = null
  B-->>U: "جارٍ الرسم…"
  G-->>S: "... </svg> ```" (خلص)
  S->>S: sanitizeSvg ← drawings=[svg]
  B-->>U: الرسمة (fade + scale)
  U->>B: ضغطة ← ملء الشاشة ← مشاركة PNG
```

## 1. الـ system prompt

```text
If the user asks for an image, drawing, logo, icon or diagram, draw it as SVG:
one ```svg code block with a viewBox and a background rect, no scripts, no external links …
```

`background rect` مهم: من غيره الرسمة الشفافة بخطوط سودا مش هتبان في الـ dark mode.

## 2. ليه بنبدّل الرسمة بسطر قصير؟

الكتابة حرف حرف بتمشي بأقصى سرعة 70 حرف في الثانية، ولوجو SVG ممكن يبقى 4000 حرف،
يعني دقيقة كاملة كود بيتكتب. علشان كده `splitDrawings` بيبدّل كل block بسطر واحد قبل الكتابة:

```text
Here is a logo:            Here is a logo:
```svg                ←→   =={0}==          drawings[0] = "<svg …>"
<svg …> … </svg>
```                          
```

- `=={0}==` كله من الحروف اللي الـ fade ما بيحطش عليها علامة (`=` و `{` و `}` والأرقام)، فبيوصل للـ parser سليم.
- `DrawingBlockSyntax` (BlockSyntax بتاعتنا) بتشتغل قبل الـ syntaxes العادية، وبتحوّل السطر لـ element اسمه `drawing`.
- `DrawingBuilder` بيرسمه. ما لمسناش `pre`، فأي code block عادي بيفضل شكله زي ما هو.
- لو الرد اتوقف والرسمة نصها بس وصل، الكود بيظهر عادي، ومش بيفضل spinner على طول.

## 3. التنضيف (الأمان)

`flutter_svg` مش بيشغّل scripts، بس بننضف برضه، علشان نفس الـ SVG بيدخل PNG و PDF:

| بنشيل | ليه |
|---|---|
| `<script>` و `<foreignObject>` | كود و HTML |
| `onload="…"` وأي `on*` | event handlers |
| `href` لأي حاجة غير `#id` | ما نحمّلش حاجة من بره |
| أكبر من 200 KB | الحجم |

ولو الكود مش SVG كامل (من غير `</svg>`)، بيفضل كود عادي.

## 4. الـ PDF: درس اتعلمناه من التيست

أول خطة كانت `pw.SvgImage`، بس التيست وقع على "بُنّ" جوه الرسمة، لأن مكتبة `pdf` بترسم نص الـ SVG بخط Helvetica
ومن غير ما توصّل الحروف. الحل:

```dart
// buildReplyPdf: قبل ما نبني الصفحات
for (final svg in splitDrawings(markdown, isStreaming: false).drawings) {
  drawings[svg!] = await svgToPng(svg, width: 900); // Flutter بيرسم = عربي سليم
}
// MarkdownPdf._drawing ← pw.Image(pw.MemoryImage(png))
```

ولو الرسم فشل، الـ PDF بيعرض الكود بدل الرسمة، والملف ما بيقعش.

## 5. ملء الشاشة + PNG

`DrawingViewerPage`: فيها `InteractiveViewer` للتكبير لحد 6 أضعاف، وزرار مشاركة بيعمل `svgToPng` بعرض 1024
وبعدين `share_plus`. الصورة بتبقى PNG علشان كل التطبيقات بتفتحها، إنما SVG لأ.

## مشاكل قابلناها

| المشكلة | الحل |
|---|---|
| الكود الطويل بيتكتب حرف حرف | `splitDrawings` + سطر قصير |
| builder على `pre` بيبوّظ الكود العادي | block syntax خاصة بينا |
| `pw.SvgImage` والعربي | PNG من `flutter_svg` |
| Hero بـ tag مكرر لو رسمتين زي بعض | من غير Hero |

## تشغيل

```bash
cd app && flutter test test/features/drawing
```
