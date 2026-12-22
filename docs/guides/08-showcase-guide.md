# Guide 08: العرض (README و GIF وفيديو)، عملناه إزاي

> الخطة: [08-showcase-plan.md](../features/08-showcase-plan.md). المتطلبات: QA-6، QA-7، NF-3، NF-11.

## الفكرة في سطر

مسؤول التوظيف مش هيشغّل المشروع. فالـ README لازم يفهّمه في دقيقتين: GIF بيتحرك، وجدول بأهم 4 حاجات، ورسمة.

```mermaid
flowchart LR
  S[iPhone 17<br/>تثبيت نضيف] -->|simctl recordVideo| R[raw.mp4 · 4 دقايق]
  R -->|fps=30| C[cfr.mp4]
  C -->|trim × 7 + concat| V[demo.mp4 · 55 ثانية]
  C -->|trim × 3 + palette| G[demo.gif · 25 ثانية]
  V & G --> MD[README.md]
```

## 1. التسجيل

```bash
xcrun simctl io <udid> recordVideo --codec=h264 --force raw.mp4   # Ctrl+C يوقفه
```

- **سجلنا على iPhone 17** وعليه تثبيت نضيف، علشان مفيش أي محادثات أو صور حقيقية تظهر في الفيديو.
- **صورة الـ OCR عملناها بنفسنا:** script صغير بـ Swift و AppKit بيرسم منيو قهوة ويحفظه PNG، وبعدين `simctl addmedia` حطه في الصور.
- **الكتابة:** الكيبورد كان إنجليزي، فكتبنا الأسئلة بالإنجليزي وقلنا للموديل يرد بالعربي. كده الفيديو بيبيّن الفقاعة الـ RTL.

## 2. القص

### درس: الفيديو الخام بعدد frames متغير

الـ simulator بيسجّل frame بس لما الشاشة تتغير. أول قص بـ `trim` طلّع مشاهد غلط: الوقت اللي `trim` شايفه
مكانش هو نفس اللي `-ss` شايفه. الحل إننا نحوّله لـ frame rate ثابت **الأول**، وبعدين نقص منه:

```bash
ffmpeg -i raw.mp4 -vf "fps=30,scale=604:-2" -crf 18 cfr.mp4
```

### إزاي لقينا المشاهد

contact sheet، يعني صورة فيها frame كل 3 ثواني، ومنها بنعرف كل مشهد بيبدأ فين:

```bash
ffmpeg -i cfr.mp4 -vf "fps=1/3,scale=110:-1,tile=15x6" -frames:v 1 sheet.png
```

### الفيديو (7 مشاهد ← 55 ثانية)

```bash
segs=(47:58 71:79 124:136 147:152 185:189 214:220 234:243)
# لكل مشهد: [0:v]trim=a:b,setpts=PTS-STARTPTS[vN] ... ثم concat
ffmpeg -i cfr.mp4 -filter_complex "$fc" -crf 28 -preset slow -movflags +faststart demo.mp4
```

`+faststart` بيحط بيانات الفيديو في أول الملف، فالمتصفح يقدر يشغّله قبل ما ينزل كله.

### الـ GIF (palette مخصوص)

الـ GIF مسموحله بـ 256 لون بس. لو سبناه يختار الألوان لوحده، الخلفية بتبقى بقع. فبنعمل palette من الفيديو نفسه الأول:

```bash
...,fps=12,scale=360:-1,split[x][y];[x]palettegen=max_colors=128:stats_mode=diff[p];[y][p]paletteuse=dither=bayer
```

النتيجة 1.3 MB لـ 25 ثانية.

## 3. NF-3: قسنا، والافتراض طلع غلط

```mermaid
sequenceDiagram
  participant S as script
  participant B as Backend
  participant G as Gemini
  S->>B: POST /api/chat/stream
  B->>G: streamGenerateContent
  Note over G: من 0.3 لـ 22 ثانية
  G-->>B: headers + أول كلمة
  B-->>S: data: {"type":"delta"}
```

- script بـ Python بيحسب الوقت لحد أول سطر `delta`. 10 طلبات: **5 منهم تحت ثانيتين**، والباقي من 3.5 لـ 23 ثانية.
- **الافتراض:** الموديل بيفكّر قبل ما يكتب. جربنا `thinkingConfig.thinkingLevel = "minimal"`، ونفس التوزيع رجع.
- **السبب الحقيقي:** سطر `Received HTTP response headers after …ms` في الـ log. Gemini بيأخر الرد **كله**،
  مش أول كلمة بس. ده من ضغط الـ free tier، ومفيش حاجة في الكود بتاعنا تحلّه.
- **الدرس:** اقرا الـ log **كله** قبل ما تقرر السبب. أول افتراض اتبنى على آخر 3 سطور بس.
- شلنا التعديل، وكتبنا الرقم الحقيقي في الـ README والـ SRS.

## 4. NF-11: clone نضيف

```text
git clone            ← +0s
dotnet build         ← +6s
flutter pub get      ← +8s
flutter build ios    ← +69s   (pod install جوه الـ build)
dotnet run + curl    ← الرد وصل بالعربي ✅
```

ما شغلناش `dotnet user-secrets set`، لأنه كان هيكتب فوق المفتاح الحقيقي. تنزيل الأدوات نفسها (.NET و Flutter و Xcode)
مش محسوب، والـ README كاتبهم كشرط.

## 5. حاجات لقيناها وإحنا بنسجّل

| | إيه | ليه |
|---|---|---|
| 1 | السطر العربي تحت الرسمة متحاذي شمال | الفقاعة بتاخد اتجاهها من أول حرف، وأول حاجة في الرد كود SVG إنجليزي |
| 2 | زرار Stop بيختفي والكتابة لسه شغالة | الرد بيوصل كله من الشبكة في ثواني، والحركة بتكمّل بعده |
| 3 | التطبيق ممكن يستنى لحد 100 ثانية | مفيش timeout غير الـ default بتاع `HttpClient` |
