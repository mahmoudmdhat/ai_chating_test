# Guide 03 — إزاي عملنا الصوت والصور

> الخطة: [features/03-voice-image-plan.md](../features/03-voice-image-plan.md) · الكود: [`backend/`](../../backend) و [`app/`](../../app)

## 1. عملنا إيه في سطرين

- **الصور:** تختار صورة من الكاميرا أو المعرض، وتشوفها قبل ما تبعتها، وتسأل عنها. الصورة بتتحفظ على الجهاز، وبتفتح full screen لما تدوس عليها.
- **الصوت:** تسجّل لحد 60 ثانية. الـ backend بيبعت التسجيل لـ Gemini، فيكتبه نص بالعربي أو بالإنجليزي أو بالاتنين. النص بيتكتب في الحقل، وتراجعه قبل ما تبعته.

## 2. رحلة الرسالة الصوتية

```mermaid
sequenceDiagram
  actor U as المستخدم
  participant In as ChatInput
  participant V as VoiceCubit
  participant R as VoiceRecorderImpl<br/>(record)
  participant API as POST /api/transcribe
  participant G as Gemini

  U->>In: 🎤
  In->>V: toggle()
  V->>R: hasPermission → start (WAV 16 kHz mono)
  R-->>V: levels (dBFS كل 100ms)
  U->>In: ✓
  V->>R: stop → bytes
  alt أقل من 0.7 ثانية أو أهدى من -45 dBFS
    V-->>In: noSpeech (من غير ما نبعت حاجة)
  else كلام
    V->>API: { audio: { mimeType, base64 } }
    API->>G: الصوت + transcription prompt
    G-->>API: النص (أو [no speech])
    API-->>V: 200 { text }
    V-->>In: text + event+1
    In->>In: يضيف النص للحقل
  end
  U->>In: يراجع ويبعت
```

**ليه الصوت يروح لـ Gemini، مش `speech_to_text` على الموبايل؟**

| | speech_to_text | Gemini |
|---|---|---|
| اللغة | لازم تختارها قبل ما تتكلم | بيعرفها لوحده |
| عربي + إنجليزي في جملة واحدة | بيبوّظ الكلمات الإنجليزي | "عايز أعمل deploy للـ backend" |
| بيشتغل من غير نت | أيوه، أحياناً | لأ |
| التكلفة | مجاني | طلب واحد زيادة |

إحنا اخترنا Gemini، لأن المستخدم بيخلط عربي وإنجليزي كتير، ومش عايزين زرار لاختيار اللغة.

## 3. رحلة الصورة

```mermaid
flowchart LR
  Pick[image_picker<br/>1600px · q80] --> Prev[AttachmentPreview ✕]
  Prev --> Send[ChatCubit.send]
  Send --> Store[ImageStore<br/>Documents/images/xxx.jpg]
  Send --> Hive[(Hive: imageName بس)]
  Hive --> Hist[buildHistory]
  Store --> Hist
  Hist -->|base64، من الأحدث، لحد 14 مليون حرف| API[/api/chat/stream/]
```

## 4. الأفكار المهمة

### 1. Hive بيحفظ اسم الصورة، مش الـ path

على iOS، الـ path بتاع فولدر التطبيق بيتغير بعد كل تحديث (`.../Application/<UUID>/`).
لو حفظنا الـ path كامل، الصورة هتختفي بعد أول update. علشان كده بنحفظ الاسم بس، وبنبني الـ path وقت العرض:

```dart
String path(String name) => '${_dir.path}${Platform.pathSeparator}$name';
```

### 2. ميزانية للصور في كل طلب

كل صورة بتتبعت مع كل رسالة جاية، لأن الـ API مش بيفتكر حاجة.
بنحط حد أقصى 14 مليون حرف base64، ونملاه من الصور **الأحدث للأقدم**.
الصورة القديمة اللي مش هتدخل في الميزانية بيتبعت نصها بس.

### 3. السؤال التلقائي لازم يحدد اللغة

لو بعت صورة من غير نص، بنبعت سؤال تلقائي.
"Describe this image." لوحدها خلّت Gemini يرد **بالإسباني**!
الحل إن السؤال يذكر اللغة: "صف هذه الصورة باللغة العربية." / "Describe this image in English."
والفقاعة بتعرض الصورة بس (`textIsAutomatic`)، ومش بتعرض السؤال.

### 4. الـ prompt بتاع الـ transcription

```text
Transcribe exactly. Keep mixed Arabic/English and Egyptian Arabic.
English words in Latin letters. Never translate or answer.
No speech → reply exactly [no speech]
```

- من غير "Latin letters"، Gemini كتب "deploy" بحروف فارسي (ديپلوي).
- السيرفر بيحوّل `[no speech]` لـ `""`، فالتطبيق بيقول "لم أسمع كلاماً".

### 5. حارس قبل ما نبعت الصوت

Gemini ممكن **يألف** جملة كاملة من صوت "تنك" قصير.
علشان كده، `VoiceCubit` مش بيبعت:
- تسجيل أقل من **0.7 ثانية**، وده غالباً ضغطة بالغلط.
- تسجيل أعلى صوت فيه أقل من **-45 dBFS**، وده سكوت.

وفي الآخر المستخدم بيشوف النص في الحقل قبل ما يبعته، فمفيش حاجة بتتبعت غلط من غير ما ياخد باله.

### 6. Safe emit في `VoiceCubit`

نفس قاعدة المرحلة 02: عداد `_session`، وبعد كل `await` بنسأل `_isStale`.
لو المستخدم لغى التسجيل والـ transcription لسه شغال، الرد القديم بيترمي.

### 7. `event` علشان الـ listener يشتغل كل مرة

لو المستخدم قال نفس الجملة مرتين، الـ state هيبقى زي ما هو، والـ `BlocListener` مش هيشتغل.
فبنزوّد `event` كل مرة، والـ listener بيقارنه:

```dart
listenWhen: (previous, current) => previous.event != current.event,
```

## 5. مشاكل قابلناها

| المشكلة | السبب | الحل |
|---|---|---|
| الرد على الصورة بالإسباني | السؤال التلقائي من غير لغة | السؤال بيحدد اللغة |
| "ديپلوي" بحروف فارسي | الـ prompt مكانش بيحدد الحروف | "English words in Latin letters" |
| جملة متألفة من صوت قصير | Gemini بيخمّن | الحد الأدنى للمدة والصوت + المراجعة |
| "الصورة غير متاحة" بتعمل overflow | `Row` من غير `Flexible` جوه 240px | `Flexible` + تيست |
| علامات اتجاه في التايمر أزعجت الـ analyzer | U+2066/2069 جوه النص | `textDirection: TextDirection.ltr` |
| `Colors.transparent` في الـ viewer | ممنوع في المشروع | `Theme(AppTheme.dark)` |

## 6. تشغيل

```bash
cd backend && dotnet run --project src/AiAssistant.Api
```

```bash
cd app && flutter run
```

لازم **full rebuild** (مش hot reload) بعد المرحلة دي، لأن فيه packages جديدة (`record`، `image_picker`، `path_provider`) وصلاحيات جديدة في `Info.plist`.

جرّب الـ endpoint لوحده:

```bash
curl -s -X POST http://localhost:5080/api/transcribe -H "Content-Type: application/json" \
  -d "{\"audio\":{\"mimeType\":\"audio/wav\",\"base64\":\"$(base64 -i hello.wav)\"}}"
```

## 7. خريطة الملفات

```text
backend/src/AiAssistant.Api/Transcribe/
  TranscribeEndpoints.cs     POST /api/transcribe
  TranscribeOptions.cs       MaxAudioBytes + Prompt
app/lib/features/chat/
  domain/voice_recorder.dart           VoiceRecorder + Transcriber (contracts)
  data/voice_recorder_impl.dart        record package → WAV bytes + levels
  data/transcribe_remote_data_source.dart
  data/image_store.dart                save / path / readBase64 / clear
  presentation/cubit/voice_cubit.dart  idle → recording → transcribing
  presentation/widgets/voice_recording_bar.dart   النقطة الحمرا، التايمر، مستوى الصوت
  presentation/widgets/attachment_preview.dart
  presentation/image_viewer_page.dart  InteractiveViewer + Hero
```

## 8. اللي جاي

- من المرحلة 02: Stop و Retry من الواجهة، و Android emulator.
- المرحلة الجاية حسب [01-srs.md](../01-srs.md).
