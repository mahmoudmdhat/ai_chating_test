# 01 — SRS (متطلبات النظام، نسخة مختصرة)

> الحالة: **متفق عليه** (2026-12-18).
> المرجع: [00-product-vision.md](00-product-vision.md).

## 1. الأولويات

| الرمز | المعنى |
|---|---|
| **Must** | لازم في الـ MVP. من غيرها المشروع مش جاهز للعرض |
| **Should** | مهمة، بس لو اتأخرنا ممكن تتأجل |
| **Later** | بعد الـ MVP |

## 2. صورة النظام

```mermaid
flowchart LR
  subgraph Phone["Flutter app (Android / iOS)"]
    UI[ChatPage] --> Cubit[ChatCubit]
    Cubit --> Repo[ChatRepository]
    Repo --> Remote[SSE remote source]
    Repo --> Hive[(Hive)]
    UI --> Mic[record<br/>WAV]
    UI --> Pick[image_picker]
    Pick --> OCR["OCR channel<br/>Kotlin ML Kit / Swift Vision"]
  end
  Remote -- "POST /api/chat/stream" --> API[".NET 10 API<br/>(local)"]
  Mic -- "POST /api/transcribe" --> API
  API -- "streamGenerateContent (SSE)" --> Gemini[Gemini]
```

## 3. المتطلبات الوظيفية

### 3.1 Backend (`BE`)

| ID | المتطلب | أولوية |
|---|---|---|
| BE-1 | `GET /health` يرجّع الحالة، واسم الموديل، وهل فيه مفتاح متظبط (من غير ما يرجّع المفتاح نفسه) | Must |
| BE-2 | `POST /api/chat/stream` يستقبل `messages[]` ويرجّع الرد كـ SSE: أحداث `delta`، وبعدها `done` أو `error` واحد | Must |
| BE-3 | كل رسالة فيها `role` (`user` / `model`) و `text`، وممكن `image` (`mimeType` + `base64`) | Must |
| BE-4 | قفل الاتصال من التطبيق بيلغي الطلب لـ Gemini (ده اللي بيشغّل Stop) | Must |
| BE-5 | تجاهل أجزاء "thought" اللي بيرجعها الموديل، وإرسال النص بس | Must |
| BE-6 | Validation: مفيش رسائل فاضية، آخر رسالة لازم `user`، `role` معروف، الصورة نوعها مسموح وحجمها ≤ `MaxImageBytes` | Must |
| BE-7 | أخطاء Gemini (مفتاح غلط، الحد اتعدى، الموديل مش متاح...) تتحول لرسالة قصيرة آمنة من غير تفاصيل داخلية | Must |
| BE-8 | Rate limit لكل IP (`Chat:RequestsPerMinute`) ويرجّع 429 برسالة واضحة | Must |
| BE-9 | System prompt: الرد بنفس لغة المستخدم | Must |
| BE-11 | `POST /api/transcribe` يستقبل تسجيل صوت (`audio`: `mimeType` + `base64`، WAV ≤ `Transcribe:MaxAudioBytes`) ويرجّع `{ "text": "..." }`: Gemini يكتشف اللغة ويكتب الكلام ويظبطه من غير ما يترجم أو يرد | Must |
| BE-10 | CORS للـ React client (`Cors:AllowedOrigins`) | Later |

### 3.2 المحادثة في التطبيق (`CH`)

| ID | المتطلب | أولوية |
|---|---|---|
| CH-1 | المستخدم يكتب رسالة ويبعتها؛ الرسالة الفاضية (مسافات بس) ما تتبعتش | Must |
| CH-2 | الرد يظهر **كلمة بكلمة** في فقاعة واحدة وهو بيوصل | Must |
| CH-3 | زرار **Stop** يظهر مكان "إرسال" وقت الرد؛ الضغط عليه يوقف الرد **ويسيب النص اللي وصل** | Must |
| CH-4 | لو حصل خطأ، الفقاعة تعرض الرسالة + زرار **Retry** يعيد إرسال آخر رسالة للمستخدم | Must |
| CH-5 | ممنوع إرسال رسالة جديدة وفيه رد لسه شغال | Must |
| CH-6 | محادثة **واحدة**، محفوظة بـ Hive، ترجع زي ما هي بعد قفل التطبيق وفتحه | Must |
| CH-7 | التطبيق يبعت آخر `MaxMessages` (30) رسالة بس كـ history | Must |
| CH-8 | زرار **مسح المحادثة** مع تأكيد قبل المسح | Should |
| CH-9 | نسخ نص أي رسالة بضغطة طويلة | Should |
| CH-10 | رد الموديل يتعرض كـ Markdown (عناوين، قوائم، bold، كود)، ورسايل المستخدم نص عادي. الـ package: `flutter_markdown_plus` (نتأكد من pub.dev قبل الإضافة) | Must |
| CH-11 | Scroll تلقائي لآخر رسالة وقت الـ streaming، إلا لو المستخدم طالع يقرا فوق | Should |

### 3.3 الصوت (`VO`)

| ID | المتطلب | أولوية |
|---|---|---|
| VO-1 | زرار مايك جنب حقل الكتابة: التطبيق يسجّل الصوت (WAV)، ويبعته لـ `/api/transcribe`، والنص يتكتب في الحقل (المستخدم يراجعه ويبعته) | Must |
| VO-2 | **مفيش اختيار لغة:** Gemini بيكتشف اللغة (عربي، إنجليزي، أو الاتنين مع بعض) ويظبط الكلام (قرار 2026-12-19، بدل `speech_to_text`) | Must |
| VO-3 | طلب إذن المايك، ورسالة واضحة لو اترفض | Must |
| VO-4 | مؤشر بيبيّن إن التطبيق بيسجّل (علو الصوت + الوقت)، والضغط تاني يوقف ويبدأ الكتابة؛ وحد أقصى 60 ثانية | Must |

### 3.4 الصورة (`IM`)

| ID | المتطلب | أولوية |
|---|---|---|
| IM-1 | إرفاق صورة من الكاميرا أو المعرض، مع معاينة صغيرة وزرار إلغاء قبل الإرسال | Must |
| IM-2 | التطبيق يصغّر الصورة قبل الإرسال لحد ما تبقى ≤ 4 MB (JPEG) | Must |
| IM-3 | رسالة فيها صورة من غير نص مسموحة؛ التطبيق يبعت سؤال تلقائي بلغة التطبيق ("اوصف الصورة دي" / "Describe this image")، والفقاعة تعرض الصورة بس | Must |
| IM-4 | الصورة تظهر في فقاعة المستخدم، وتتحفظ كملف على الجهاز (Hive يحفظ المسار بس، مش base64) | Must |
| IM-5 | الصور القديمة **تتبعت عادي** مع رسايلها في الـ history (التطبيق يقرا الملف من المسار ويحوّله base64 وقت الإرسال) | Must |
| IM-6 | حد أقصى لحجم الطلب كله (`Chat:MaxRequestBytes` = 15 MB، لأن Gemini بيقبل لحد ~20 MB صور inline في الطلب الواحد). لو الصور زادت عن الحد، التطبيق يشيل **أقدم** الصور من الطلب ويسيب نصها، والسيرفر يرفض أي طلب أكبر بـ 413 | Must |

### 3.5 OCR على الجهاز (`OC`)

| ID | المتطلب | أولوية |
|---|---|---|
| OC-1 | بعد اختيار صورة، زرار **"استخرج النص"** يقرا النص من الصورة **على الجهاز من غير إنترنت** | Must |
| OC-2 | أندرويد: Kotlin + ML Kit Text Recognition. iOS: Swift + Apple Vision (`VNRecognizeTextRequest`) | Must |
| OC-3 | الربط عبر `MethodChannel` واحد بنفس العقد على المنصتين: `recognizeText(path) → { text, blocks }` | Must |
| OC-4 | النص المستخرج يتحط في حقل الكتابة علشان المستخدم يعدّله ويبعته (مع الصورة أو من غيرها) | Must |
| OC-5 | دعم النص الإنجليزي أكيد؛ العربي حسب دعم المكتبة على كل منصة، ونكتب النتيجة في الـ README ❓ | Should |
| OC-6 | رسالة واضحة لو مفيش نص في الصورة أو حصل خطأ | Must |

### 3.6 اللغة و RTL (`L10N`)

| ID | المتطلب | أولوية |
|---|---|---|
| L10N-1 | التطبيق عربي وإنجليزي، والعربي هو الافتراضي | Must |
| L10N-2 | كل فقاعة تاخد اتجاهها من **نصها** (عربي ← RTL، إنجليزي ← LTR)، بغض النظر عن لغة التطبيق | Must |
| L10N-3 | حقل الكتابة يغيّر اتجاهه حسب أول حرف بيتكتب | Must |
| L10N-4 | كل نصوص الواجهة مترجمة، ومن غير صيغ عدد مكسورة | Must |

### 3.7 الجودة والعرض (`QA`)

| ID | المتطلب | أولوية |
|---|---|---|
| QA-1 | Backend: xUnit للـ SSE parser، وبناء الطلب، والـ validation، والـ endpoint بـ fake Gemini | Must |
| QA-2 | App: unit للـ Cubit (bloc_test + mocktail)، وللـ SSE parser في التطبيق | Must |
| QA-3 | App: widget test لشاشة الشات (إرسال، Stop، Retry) | Must |
| QA-4 | App: integration test واحد للسيناريو الكامل بـ backend وهمي | Must |
| QA-5 | GitHub Actions يشغّل `dotnet test` و `flutter test` و `flutter analyze` مع كل push | Must |
| QA-6 | README فيه GIF، ورسمة architecture، وطريقة التشغيل local | Must |
| QA-7 | فيديو دقيقة واحدة | Must |

### 3.8 قايمة الانتظار: إخراج ملفات (`EX`)

اتضافت 2026-12-19 بعد ما الموديل قال "لا يمكنني إنشاء PDF". EX-1 و EX-3 في المرحلة 05.
EX-2 مستنية: المفتاح شايف موديلات الصور، بس حد الـ free tier = 0 (اتجرب 2026-12-20).

| ID | المتطلب | أولوية |
|---|---|---|
| EX-1 | زرار **"حفظ PDF"** تحت رد الموديل: الـ Markdown يتحول لـ PDF على الجهاز (بخط عربي)، ويتشارك أو يتحفظ | ✅ 05 |
| EX-2 | توليد **صورة** من وصف: endpoint في الـ backend بموديل صور من Gemini، والصورة تظهر في الشات. نتأكد الأول إن الـ free tier بيسمح. **اتنفذت ببلاش كرسومات SVG** من موديل النص (الـ free tier حده 0 لموديلات الصور) | ✅ 06 |
| EX-3 | الـ system prompt يقول للمستخدم يستخدم الزرار بدل "لا يمكنني" (مع EX-1) | ✅ 05 |

## 4. المتطلبات غير الوظيفية (`NF`)

| ID | المتطلب | المقياس |
|---|---|---|
| NF-1 **الأمان** | مفتاح Gemini على السيرفر بس (env var أو user-secrets)، مبيتحطش في الريبو ولا في URL ولا في الـ logs | `git grep` مفيهوش مفتاح؛ تيست إن المفتاح في الـ header |
| NF-2 **الأمان** | رسائل الخطأ للعميل آمنة، من غير stack trace أو رد Gemini الخام | تيست لكل نوع خطأ |
| NF-3 **السرعة** | أول كلمة تظهر في حوالي **2 ثانية** على شبكة local | قياس يدوي في الفيديو |
| NF-4 **السرعة** | Stop يوقف الـ UI فوراً (< 300ms) | widget test + يدوي |
| NF-5 **الاعتمادية** | مفيش `emit` بعد قفل الـ Cubit أو من طلب قديم | unit test (complete بعد `close()`) |
| NF-6 **الاعتمادية** | قطع النت في نص الرد يظهر خطأ + Retry، والنص اللي وصل يفضل | يدوي |
| NF-7 **الخصوصية** | مفيش بيانات حقيقية (free tier)؛ تنبيه في الـ README | — |
| NF-8 **الواجهة** | مفيش ألوان ثابتة؛ كل الأيقونات واضحة على لون الخلفية؛ أنيميشن بسيط (150–400ms) للفقاعات | مراجعة + screenshot فاتح |
| NF-9 **الكيبورد** | زرار "تم" فوق الكيبورد علشان يتقفل | يدوي على iPhone |
| NF-10 **المنصات** | Android 8+ و iOS 16+ ❓ | تشغيل على emulator + simulator |
| NF-11 **التشغيل** | حد جديد يشغّل المشروع local من الـ README في < 15 دقيقة | تجربة من clone نظيف |

## 5. عقد الـ API (ملخص)

```http
POST /api/chat/stream
Content-Type: application/json

{ "messages": [
  { "role": "user", "text": "اوصف الصورة دي", "image": { "mimeType": "image/jpeg", "base64": "..." } }
] }
```

```text
data: {"type":"delta","text":"قطة"}
data: {"type":"delta","text":" نايمة على الكنبة"}
data: {"type":"done"}
```

| الحالة | الرد |
|---|---|
| طلب سليم | `200` + `text/event-stream` |
| validation فشل | `400` + `{ "message": "..." }` |
| الحد اتعدى | `429` + `{ "message": "..." }` |
| الطلب أكبر من `MaxRequestBytes` | `413` + `{ "message": "..." }` |
| Gemini فشل بعد ما الـ stream بدأ | حدث `{"type":"error","message":"..."}` واحد وبعده يتقفل |

```http
POST /api/transcribe
Content-Type: application/json

{ "audio": { "mimeType": "audio/wav", "base64": "..." } }
```

| الحالة | الرد |
|---|---|
| تم | `200` + `{ "text": "عايز أعمل deploy للـ backend" }` (فاضي لو مفيش كلام) |
| validation / حجم | `400` / `413` + `{ "message": "..." }` |
| Gemini فشل | `502` + `{ "message": "..." }` (رسالة آمنة) |

## 6. الإعدادات

| المفتاح | الافتراضي |
|---|---|
| `Gemini:Model` | `gemini-3.5-flash-lite` |
| `Gemini:SystemPrompt` | رد بلغة المستخدم |
| `Chat:MaxMessages` | `30` |
| `Chat:MaxImageBytes` | `4000000` |
| `Chat:MaxRequestBytes` | `15000000` |
| `Chat:RequestsPerMinute` | `20` (مشترك مع `/api/transcribe`) |
| `Transcribe:MaxAudioBytes` | `2500000` (حوالي 75 ثانية WAV 16 kHz mono) |
| `Transcribe:Prompt` | اكتب الكلام بلغته وظبطه، من غير ترجمة ولا رد |
| App: `API_BASE_URL` | `http://10.0.2.2:5080` (Android emulator)، ويتغيّر بـ `--dart-define` |

## 7. القيود

- كله **local**: مفيش رفع سيرفر ولا نشر على المتاجر.
- مفيش تسجيل دخول، ومحادثة واحدة بس.
- أي package أو NuGet جديد يتسأل عليه الأول.

## 8. تتبّع: المتطلب ← المرحلة

| المرحلة (الأيام) | المتطلبات |
|---|---|
| 01 Backend (1–2) | BE-1 … BE-9، QA-1، NF-1، NF-2 |
| 02 Chat (3–5) | CH-1 … CH-11، L10N-1 … L10N-4، NF-4 … NF-6، NF-8، NF-9 |
| 03 Voice + صورة (6–7) | BE-11، VO-1 … VO-4، IM-1 … IM-6 (والـ 413 في الـ backend) |
| 04 Native OCR (8–10) | OC-1 … OC-6 |
| 05 حفظ PDF | EX-1، EX-3 |
| 06 رسومات SVG | EX-2 (ببلاش: موديل النص بيكتب SVG، مش موديل صور) |
| 07 Tests + CI | QA-2 … QA-5 |
| 08 العرض | QA-6، QA-7، NF-3، NF-11 |

## 9. القرارات (اتقفلت 2026-12-18)

1. ✅ **IM-5:** الصور القديمة تتبعت عادي في الـ history، مع حد للحجم (IM-6).
2. ✅ **IM-3:** صورة من غير نص ← سؤال تلقائي بلغة التطبيق.
3. ✅ **CH-10:** Markdown في ردود الموديل بـ `flutter_markdown_plus`.
4. ✅ **OC-5:** OCR العربي حسب دعم كل منصة، ونختبره ونكتب النتيجة في الـ README.
5. ✅ **NF-10:** أقل نسخة Android 8 و iOS 16.
