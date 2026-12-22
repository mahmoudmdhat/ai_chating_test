# المرحلة 08: العرض (README + GIF + فيديو)

> الحالة: **اتنفذت** (2026-12-22). المتطلبات: QA-6، QA-7، NF-3، NF-11.

## 1. الهدف

مسؤول التوظيف يفتح الريبو ويفهم المشروع في **دقيقتين**: GIF بيتحرك، ورسمة architecture، وطريقة تشغيل
حد جديد يقدر يمشي عليها في أقل من 15 دقيقة.

## 2. المطلوب

| ID | المطلوب | إزاي هنتأكد |
|---|---|---|
| QA-6 | README فيه GIF، ورسمة architecture، وطريقة التشغيل local | GitHub بيعرضهم صح |
| QA-7 | فيديو دقيقة واحدة | ملف mp4 أقل من دقيقة، ومربوط في الـ README |
| NF-3 | أول كلمة بتظهر في حوالي 2 ثانية | قياس بـ script + بيبان في الفيديو |
| NF-11 | حد جديد يشغّل المشروع في أقل من 15 دقيقة | clone نضيف ونمشي على الـ README بالظبط |

## 3. الرسمة

```mermaid
flowchart LR
  S[iPhone 17 simulator<br/>تثبيت نضيف] --> R[simctl recordVideo<br/>mp4]
  R --> V[demo.mp4 · دقيقة]
  R --> F[ffmpeg ← demo.gif · 15 ثانية]
  V --> MD[README.md]
  F --> MD
  A[رسمة architecture<br/>Mermaid] --> MD
  Q[Quick start<br/>اتجرب من clone نضيف] --> MD
```

## 4. الخطوات

### خطوة 1: README الرئيسي من جديد

نعيد كتابة `README.md` (بالإنجليزي، زي باقي الـ READMEs) بالترتيب ده:
1. العنوان، والـ badge، وجملة واحدة.
2. **الـ GIF** (`docs/media/demo.gif`).
3. **4 حاجات تبان** (من `00-product-vision.md`): streaming، صوت وصورة بالعربي، native OCR، والمفتاح على السيرفر.
4. **رسمة architecture** بـ Mermaid، وGitHub بيرسمها لوحده من غير صور:

```mermaid
flowchart LR
  subgraph App["Flutter app"]
    UI[ChatPage] --> C[ChatCubit] --> Repo[ChatRepository]
    Repo --> Remote[SSE source]
    Repo --> Hive[(Hive)]
    UI --> OCR[OCR channel<br/>Kotlin · Swift]
  end
  Remote -- "POST /api/chat/stream<br/>SSE" --> API[".NET 10 API<br/>key lives here"]
  API -- streamGenerateContent --> G[Gemini]
```

5. **Quick start**، خطوات قليلة تجمع الـ backend والتطبيق:

```bash
cd backend
dotnet user-secrets set "Gemini:ApiKey" "<your key>" --project src/AiAssistant.Api
dotnet run --project src/AiAssistant.Api   # http://localhost:5080
```

```bash
cd app && flutter pub get && flutter run
```

6. **الفيديو** (لينك)، والـ tests والـ CI، والـ docs (الخطط والـ guides).

> اسم المفتاح `Gemini:ApiKey` هو نفسه اللي في `backend/README.md`.

### خطوة 2: تسجيل الـ GIF والفيديو

- **على iPhone 17 simulator، بتثبيت نضيف.** الـ iPhone 18 Pro فيه محادثاتك وصورك، فمش هنلمسه ولا هنسجّل منه.
- **الكتابة:** الكيبورد في الـ simulator عربي وبيبوّظ الكتابة، فهنحط النص في الـ clipboard بـ `xcrun simctl pbcopy` ونعمل Paste في الحقل.
  والاقتراحات اللي في الشاشة الفاضية بتبعت من غير كتابة خالص.
- **التسجيل:**

```bash
xcrun simctl io <iPhone 17> recordVideo --codec=h264 docs/media/demo-raw.mp4
```

| المشهد | الثواني | بيبيّن |
|---|---|---|
| سؤال بالعربي ← الرد بيتكتب حرف حرف | 0–15 | streaming + RTL + NF-3 |
| Stop في نص رد طويل | 15–22 | Stop |
| "ارسم لوجو لمحل قهوة" ← الرسمة ← ملء الشاشة | 22–35 | رسومات SVG |
| صورة فيها نص ← "استخرج النص" (من غير نت) | 35–45 | native OCR |
| حفظ PDF ← شاشة المشاركة | 45–55 | PDF |

- **الـ GIF:** أول 15 ثانية بس (streaming)، 12fps، عرض 360px. الهدف أقل من 5 MB علشان الـ README يفتح بسرعة.
- **الفيديو:** mp4 مضغوط (أقل من 10 MB)، في `docs/media/demo.mp4`.
- صورة الـ OCR هنعملها إحنا: صورة PNG فيها نص بنكتبه، وتتحط في ألبوم الـ simulator بـ `simctl addmedia`. مش صور من عندك.

### خطوة 3: قياس NF-3

script صغير بيقيس الوقت لحد أول `delta` من الـ backend، 5 مرات:

```bash
for i in 1 2 3 4 5; do
  curl -sN -o /dev/null -w '%{time_starttransfer}\n' \
    -H 'Content-Type: application/json' \
    -d '{"messages":[{"role":"user","text":"اشرح SSE في جملة"}]}' \
    http://localhost:5080/api/chat/stream
done
```

> `time_starttransfer` ممكن يرجع قبل أول delta لو السيرفر بعت الـ headers بدري. لو ده حصل، هنقيس أول سطر `data:` بـ script صغير بدل curl.

النتيجة (متوسط وأقصى) هتتكتب في الـ README وفي الـ SRS.

### خطوة 4: تجربة NF-11 من clone نضيف

- `git clone` في فولدر مؤقت، ونمشي على الـ Quick start **حرف بحرف** ونحسب الوقت.
- أي خطوة ناقصة أو غلط نصلحها في الـ README.
- **مش هنقدر نقيس كام دقيقة بياخد تنزيل الأدوات نفسها** (Flutter و .NET و Xcode)، لأنهم عندك أصلاً. هنكتب ده في الـ README كشرط.

### خطوة 5: docs

- نحدّث الـ SRS: QA-6، QA-7، NF-3، NF-11 تبقى ✅ 08.
- نكتب الـ guide `docs/guides/08-showcase-guide.md`.

## 5. القرارات (اتوافق عليها 2026-12-22)

1. **تثبيت `ffmpeg` بـ Homebrew** (`brew install ffmpeg`) على جهازك. محتاجينه علشان نقص الفيديو ونحوّله لـ GIF. ده أداة على الماك، مش package في المشروع.
2. **مكان الفيديو:** اقتراحي `docs/media/demo.mp4` جوه الريبو، ولينك ليه من الـ README.
   GitHub بيعرض مشغّل فيديو جوه الـ README بس لو إنت رفعت الفيديو بإيدك من محرر GitHub (بيطلع لينك `user-attachments`).
   ممكن تعمل ده بعدين لو حبيت، والملف اللي في الريبو يفضل backup.
3. **أنا اللي أسجّل** على iPhone 17 (تثبيت نضيف ونصوص من عندي)، **ولا إنت** تسجّل بإيدك وأنا أظبط الـ GIF والـ README؟
   اقتراحي أنا أسجّل. ولو الحركة طلعت مش ناعمة، تعيد إنت المشاهد اللي محتاجة.

## 6. خلصنا لما

- [x] الـ README فيه GIF بيتحرك، ورسمة architecture بـ Mermaid، و Quick start. (المعاينة على GitHub بعد الـ push)
- [x] `docs/media/demo.mp4` مدته 55 ثانية (845 KB)، ومربوط في الـ README.
- [x] NF-3 اتقاس ورقمه مكتوب بصراحة (⚠️ أقل من 2 ثانية في نص الطلبات بس). NF-11: clone نضيف ← build الـ backend والتطبيق في حوالي دقيقة، والـ backend رد صح.

## 7. اتغير إيه وقت التنفيذ

- **NF-3:** افترضت إن التأخير سببه إن الموديل بيفكّر الأول، فجربت `thinkingLevel: "minimal"`. التوزيع فضل زي ما هو،
  ولما قريت الـ log كله لقيت إن Gemini نفسه بيأخر الـ headers لحد 22 ثانية. فشلنا التعديل، وكتبنا الرقم الحقيقي.
- **الكتابة في الـ simulator:** الكيبورد على iPhone 17 كان إنجليزي، فكتبنا الأسئلة بالإنجليزي وطلبنا الرد بالعربي.
  الـ Paste والنص العربي ما وصلوش للحقل.
- **مشهد الـ Stop اتشال:** الرد الطويل وصل كله من الشبكة في ثواني، فزرار Stop اختفى والكتابة لسه شغالة على الشاشة.
- **الفيديو الخام بعدد frames متغير:** `trim` في ffmpeg والـ `-ss` ما كانوش متفقين على الوقت، فحولناه لـ 30fps ثابت الأول.
- **الـ GIF:** 25 ثانية (1.3 MB)، بدل 15 ثانية في الخطة، علشان يبيّن الرسمة وملء الشاشة كمان.
- **NF-11:** خطوة `dotnet user-secrets set` ما اتعملتش في التجربة، علشان كانت هتكتب فوق مفتاحك الحقيقي. المفتاح كان متحفظ أصلاً على الجهاز.

## 8. حاجات لقيناها وإحنا بنسجّل

- **اتجاه فقاعة الرسمة:** الرد اللي فيه رسمة بيبدأ بكود SVG (إنجليزي)، فالفقاعة بتاخد اتجاه LTR،
  والسطر العربي اللي تحت الرسمة بيتحاذى شمال.
- **مفيش timeout قصير لـ Gemini:** لو علّق، التطبيق بيستنى لحد 100 ثانية (الـ default بتاع `HttpClient`).
