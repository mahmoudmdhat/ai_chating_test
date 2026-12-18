# 00 — Product Vision

> الحالة: **متفق عليه** (2026-12-18).

## 1. الفكرة في جملة

**AI Assistant**: مساعد محادثة بالعربي والإنجليزي، بيرد **كلمة بكلمة**، وبيفهم **الصوت** و**الصور**، وفيه ميزة **native** واحدة (قراءة النص من الصورة على الجهاز)، بتطبيق Flutter وسيرفر ‎.NET بيحمي مفتاح الـ API.

## 2. ليه بنعمله؟

الريبو معمول علشان **مسؤول التوظيف يفهمه في دقيقتين**، مش علشان يبقى تطبيق كامل.
فبنركّز على 4 حاجات تبان، ومش بنكبّر الـ scope:

```mermaid
flowchart LR
  A["1. Streaming chat<br/>Stop · Retry · History"] --> R[Recruiter يشوف<br/>في دقيقتين]
  B["2. Voice + صورة<br/>عربي/إنجليزي + RTL"] --> R
  C["3. Native<br/>Kotlin + Swift OCR"] --> R
  D["4. .NET backend<br/>المفتاح على السيرفر"] --> R
  E["Tests + CI"] --> R
```

- **Backend:** المفتاح على السيرفر مش في التطبيق. النقطة دي لوحدها بتبين إنك فاهم الأمان.
- **Native:** platform channel بـ Kotlin و Swift. دي الحاجة اللي بتتكرر في إعلانات الوظايف.
- **هدف ثانوي:** نتعلم ‎.NET 10 Minimal API وإحنا بنبني.

## 3. مين المستخدم؟

| مين | محتاج إيه |
|---|---|
| **مسؤول التوظيف** (الأهم) | README فيه GIF، ورسمة architecture، وفيديو دقيقة، وكود نظيف بتيستات |
| **مستخدم عربي/إنجليزي** | يكتب أو يتكلم أو يبعت صورة، ويشوف الرد بيتكتب قدامه، ويقدر يوقفه |

## 4. النطاق

| داخل (MVP) | بعدين | مش هنعمله |
|---|---|---|
| محادثة نصية بالـ streaming (SSE) | React + TypeScript web client (على نفس الـ backend) | تسجيل دخول / حسابات |
| Stop و Retry | | قائمة محادثات (**محادثة واحدة بس**) |
| حفظ المحادثة بـ Hive | | النشر على App Store / Google Play |
| إدخال صوتي: `speech_to_text` (ar-EG / en-US) | | رفع السيرفر على الإنترنت (**كله local**) |
| سؤال بصورة، والموديل يوصفها | | Node.js backend تاني |
| OCR على الجهاز: ML Kit (Kotlin) + Apple Vision (Swift) عبر platform channel | | بيانات عملاء حقيقية (free tier) |
| عربي + إنجليزي، RTL لكل رسالة لوحدها | | |
| تيستات: unit (Cubit) + widget (شاشة الشات) + integration واحد + xUnit للـ backend | | |
| GitHub Actions يشغّل التيستات مع كل push | | |
| العرض: README + GIF + رسمة architecture + فيديو دقيقة | | |

## 5. الخطة الزمنية (تقريباً 14 يوم، جنب الشغل)

```mermaid
flowchart LR
  B["1-2<br/>Backend"] --> C["3-5<br/>Chat"] --> V["6-7<br/>Voice + صورة"] --> N["8-10<br/>Native OCR"] --> T["11-12<br/>Tests + CI"] --> P["13-14<br/>العرض"]
```

| الأيام | المرحلة | ملف الخطة |
|---|---|---|
| 1–2 | Backend ‎.NET: `/health` + `/api/chat/stream` بالـ SSE | `features/01-backend-chat-stream-plan.md` |
| 3–5 | Chat بالـ streaming + Stop + Retry + Hive، بـ Cubit و Clean Architecture | `features/02-app-chat-plan.md` |
| 6–7 | Voice + صورة + RTL مظبوط | `features/03-voice-image-plan.md` |
| 8–10 | Native OCR: Kotlin (ML Kit) + Swift (Apple Vision) | `features/04-native-ocr-plan.md` |
| 11–12 | تيستات + GitHub Actions | `features/05-tests-ci-plan.md` |
| 13–14 | العرض: README + GIF + رسمة + فيديو | `features/06-showcase-plan.md` |

## 6. إزاي نعرف إنه نجح؟

- [ ] حد غريب يفهم المشروع من الـ README في **دقيقتين** ويشغّله local في أقل من 15 دقيقة.
- [ ] أول كلمة من الرد بتظهر في حوالي **ثانيتين**، و Stop بيوقف فوراً ويسيب الكلام اللي اتكتب.
- [ ] صوت عربي وإنجليزي بيتحول لنص، وصورة بتتوصف، و OCR شغال على أندرويد و iOS من غير إنترنت.
- [ ] `dotnet test` و `flutter test` شغالين في GitHub Actions وناجحين.
- [ ] فيديو دقيقة و GIF في الـ README.

## 7. الاختيارات التقنية

| الحاجة | الاختيار | ليه |
|---|---|---|
| الموديل | **Gemini** (Google AI Studio) | free tier، و streaming، و صور |
| مش هنستخدم | OpenAI (مفيش free tier)، Groq (نصوص بس) | |
| الصوت و OCR | `speech_to_text`، ML Kit، Apple Vision | على الجهاز ومجاناً |
| الويب (بعدين) | React + TypeScript | نفس الـ backend، ومن غير Node |

## 8. قيود ومخاطر

| القيد / الخطر | هنعمل إيه |
|---|---|
| حدود الـ free tier في Gemini بتتغير | rate limit على السيرفر (20/دقيقة لكل IP) + رسالة واضحة، ونراجع [صفحة الحدود](https://ai.google.dev/gemini-api/docs/rate-limits) |
| الـ free tier ممكن يستخدم الكلام لتحسين المنتج | تنبيه في الـ README، ومن غير بيانات حقيقية |
| الموبايل بيكلم السيرفر على HTTP عادي | cleartext في الـ debug بس (كله local) |
| الـ 14 يوم تقدير جنب شغلين | خطة لكل مرحلة، ولو اتأخرنا نشيل من "بعدين" مش من الـ MVP |
