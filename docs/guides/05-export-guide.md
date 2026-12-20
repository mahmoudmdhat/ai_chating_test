# Guide 05 — حفظ الرد PDF: عملناها إزاي

> الخطة: [05-export-plan.md](../features/05-export-plan.md). المتطلبات: EX-1 و EX-3.

## الفكرة في سطر

الـ Markdown بتاع الرد بيتحول لـ PDF **على الموبايل نفسه**، من غير سيرفر ولا نت،
وبعدين قايمة المشاركة بتاعة النظام هي اللي بتحفظه أو تبعته.

```mermaid
sequenceDiagram
  participant U as المستخدم
  participant B as ReplyActions
  participant C as ExportCubit
  participant E as PdfReplyExporter
  participant S as قايمة المشاركة
  U->>B: يدوس 📄
  B->>C: exportPdf(id, markdown)
  C-->>B: busyMessageId = id (spinner)
  C->>E: exportPdf(markdown)
  E->>E: الخطوط (مرة واحدة) ← AST ← pdf widgets ← bytes
  E->>E: temp/reply-2026-12-20-1430.pdf
  E->>S: share(file)
  C-->>B: خلص (أو failed+1 ← SnackBar)
```

## الأجزاء

```text
features/export/
  domain/reply_exporter.dart     العقد + ExportException
  data/pdf_fonts.dart            4 خطوط Noto من assets
  data/bidi_spans.dart           العربي + الإنجليزي في نفس السطر
  data/markdown_pdf.dart         AST الـ markdown ← pw widgets
  data/pdf_reply_exporter.dart   الملف + المشاركة
  presentation/export_cubit.dart busy / failed
chat/presentation/widgets/reply_actions.dart   📋 و 📄 تحت الرد
```

## 1. ليه لازم خط جوه الملف؟

ملف الـ PDF مش بيعتمد على خطوط الموبايل. أي حرف مش موجود في خط **جوه الملف** بيطلع مربع ☐.
علشان كده حطينا `NotoNaskhArabic` و `NotoSans` (Regular و Bold) في `assets/fonts/`،
ومعاهم `OFL.txt` (الرخصة بتسمح نوزّعهم جوه التطبيق).

## 2. العربي والإنجليزي في نفس السطر (أصعب جزء)

مكتبة `pdf` بتوصّل الحروف العربي، بس لما جرّبنا سطر مخلوط طلعت 3 مشاكل:

| المشكلة | الحل في `bidi_spans.dart` |
|---|---|
| الإنجليزي بيطلع مربعات في الفقرة العربي | نقسم النص لقطع (`splitScripts`)، وكل قطعة بخط لغتها |
| `(Chief Complaint)` القوس بيتعكس | في الفقرة العربي: نعكس الأقواس، والعلامات اللي بين اللغتين نقلبها |
| `شوية عربي` جوه سطر إنجليزي حروفه بالمقلوب | العربي يدخل كقطعة RTL لوحده (`WidgetSpan`) |

```dart
// "الشكوى (Chief Complaint) ومدتها"
splitScripts(text) == [
  (Script.arabic,  'الشكوى'),
  (Script.neutral, ' ('),          // ← بيتقلب في RTL
  (Script.latin,   'Chief Complaint'),
  (Script.neutral, ') '),
  (Script.arabic,  'ومدتها'),
];
```

والطريقة: جرّبنا الأول على ملف تجربة، وحوّلناه لصورة بـ `sips`، وبصّينا عليه، وبعدين كتبنا الكود.

## 3. Markdown ← PDF

بنستخدم نفس مكتبة `markdown` اللي بترسم الفقاعة، فالـ PDF بيطلع بنفس الشكل:

| Markdown | PDF |
|---|---|
| `# عنوان` | نص Bold أكبر |
| فقرة | `RichText` + اتجاه من أول حرف + `Align` للبداية |
| `- / 1.` | `Row` (نقطة أو رقم + النص)، والقوايم جوه القوايم بمسافة |
| ```` ``` ```` | صندوق رمادي بخط Courier، ودايماً LTR |
| `>` | خط على جنب البداية (يمين في العربي) |
| جدول | `pw.Table`، والصف الأول رمادي |

كمان بنشيل الإيموجي (`withoutEmoji`)، لأن الخطوط مفيهاش إيموجي.

## 4. الزرار والـ Cubit

- `ReplyActions` بيظهر بس تحت رد **خلص** (`done`)، ومش أثناء الكتابة، ولا لو الرد اتوقف أو فيه خطأ.
- الفقاعة بتفضل أول child في الـ `Column`، فحالة الكتابة مش بتضيع لما الأزرار تظهر.
- `ExportCubit`: ضغطة تانية أثناء الشغل مش بتعمل حاجة، و `failed` عدّاد علشان الـ SnackBar يظهر مرة واحدة،
  وبعد الـ `await` بنتأكد من `isClosed`.

## 5. EX-3: الموديل بطّل يقول "لا يمكنني"

```text
If the user asks for a PDF, a document or a file, write the full content …
then tell them to tap "Save as PDF" under the reply (in Arabic: "حفظ PDF").
Never say that you cannot create files or PDFs.
```

الـ prompt اتنقل من `appsettings.json` لـ `GeminiOptions.DefaultSystemPrompt`،
و `GeminiOptionsTests` بيتأكد إن الجملة دي موجودة.

## مشاكل قابلناها

| المشكلة | السبب | الحل |
|---|---|---|
| `printing 6.0.0` مش راضي يتسطب | محتاج Dart 3.13 | `share_plus` بدل منه |
| أول رابط للخط رجّع 404 | الملفات اتنقلت | `notofonts.github.io/fonts/…/hinted/ttf` |
| مربعات مكان 💡 | الخط مفيهوش إيموجي | `withoutEmoji` |
| السطر العربي القصير على الشمال | `pdf` بيحط الـ widget في الشمال | `Align` على حسب الاتجاه |

## تشغيل

```bash
cd app && flutter test test/features/export test/features/chat/reply_actions_test.dart
```

```bash
cd backend && dotnet test
```
