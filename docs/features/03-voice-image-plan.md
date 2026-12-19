# Feature 03 — الصوت والصور (الأيام 6–7)

> الحالة: **اتنفذت** (2026-12-19). الدليل: [guides/03-voice-image-guide.md](../guides/03-voice-image-guide.md).
> المتطلبات: BE-11، VO-1 … VO-4، IM-1 … IM-6 من [01-srs.md](../01-srs.md).
> الـ backend بيقبل الصور من المرحلة 01. المرحلة دي فيها endpoint جديد للصوت (`/api/transcribe`)، والباقي Flutter.

## 1. الهدف

- **الصوت:** تدوس على المايك وتتكلم بأي لغة، حتى لو خلطت عربي بإنجليزي. التسجيل بيروح لـ Gemini، وهو اللي **بيكتشف اللغة ويكتب الكلام ويظبطه**. بعدها النص بيظهر في الحقل، تراجعه وتبعته.
- **الصورة:** ترفق صورة من الكاميرا أو المعرض، وتشوف معاينة صغيرة ليها قبل ما تبعتها. والرد بيوصف الصورة أو يجاوب على سؤالك عنها، والصورة بتفضل محفوظة في المحادثة.

## 2. الصورة

```mermaid
flowchart LR
  subgraph App
    Mic[🎤 record<br/>WAV 16 kHz mono] --> VC[VoiceCubit]
    Clip[📎 image_picker<br/>1600px, JPEG 80%] --> Prev[معاينة + ✕]
    VC -- نص --> Field[حقل الكتابة]
    Field --> Send
    Prev --> Send[send text, image]
    Send --> Cubit[ChatCubit] --> Store[ImageStore<br/>documents/images]
  end
  VC -->|POST /api/transcribe| T[TranscribeEndpoints]
  T -->|صوت + prompt الكتابة| G[Gemini]
  Cubit -->|POST /api/chat/stream<br/>صور base64، حد 14 MB| C[ChatEndpoints] --> G
```

**ليه الصوت بيروح لـ Gemini، ومش بنستخدم `speech_to_text` على الموبايل؟** لأن التعرّف اللي على الموبايل لازم تقوله اللغة قبل ما تبدأ تتكلم، وبيفشل لو الكلام مخلوط زي "عايز أعمل deploy". أما Gemini فبيسمع الصوت نفسه، فبيكتشف اللغة ويظبط الكلام في خطوة واحدة.

## 3. القرارات ✅

| # | القرار |
|---|---|
| 1 | **Packages:** `record ^7.2.0` و `image_picker ^1.2.4`، و `path_provider ^2.1.6` (موجود أصلاً جوه `hive_ce_flutter`، هنخليه مباشر بس) |
| 2 | **الصوت لـ Gemini** (بدل `speech_to_text`): مفيش اختيار لغة، ومفيش نص بيظهر وانت بتتكلم. بداله مؤشر لعلو الصوت ووقت التسجيل، وبعدين "جارٍ تحويل الصوت إلى نص…" |
| 3 | **التسجيل WAV 16 kHz mono**: كل المنصات بتدعمه، و Gemini بيقبله. الحد الأقصى 60 ثانية، وده حوالي 1.9 MB |
| 4 | **مفيش package لضغط الصور**: `image_picker` بيصغّر الصورة. ولو طلعت أكبر من 4 MB، نعرض رسالة |
| 5 | **مفيش `permission_handler`**: `record.hasPermission()` بيطلب إذن المايك، و `image_picker` بيطلب إذن الكاميرا والصور |
| 6 | **السؤال التلقائي:** لو بعتّ صورة من غير نص، التطبيق يبعت "صف هذه الصورة باللغة العربية." أو "Describe this image in English." (اللغة مكتوبة صريحة: من غيرها الموديل رد مرة بالبرتغالي ومرة بالإسباني)، والفقاعة تعرض الصورة بس |
| 7 | **Hive بيحفظ اسم ملف الصورة بس**، لأن مسار التطبيق في iOS بيتغيّر مع كل تحديث. والمسح بيمسح فولدر الصور كمان |
| 8 | **الضغط على الصورة** بيفتحها full screen، مع zoom بـ `InteractiveViewer` |

## 4. الملفات

```text
backend/src/AiAssistant.Api/
  Chat/ChatModels.cs            ImageDto ← MediaDto (أي inline data: صورة أو صوت)
  Gemini/IGeminiClient.cs       StreamAsync(..., systemPrompt?)
  Transcribe/TranscribeModels.cs     NEW  TranscribeRequest(audio)
  Transcribe/TranscribeOptions.cs    NEW  MaxAudioBytes, Prompt
  Transcribe/TranscribeEndpoints.cs  NEW  POST /api/transcribe
backend/tests/.../TranscribeEndpointTests.cs NEW

app/lib/features/chat/
  domain/chat_message.dart      imagePath ← imageName
  domain/voice_recorder.dart    NEW  contract: hasPermission / start / stop → bytes / amplitude
  data/image_store.dart         NEW  save / file / readBase64 / clear
  data/voice_recorder_impl.dart NEW  فوق record
  data/transcribe_remote_data_source.dart NEW  POST /api/transcribe
  data/chat_remote_data_source.dart  buildHistory: صور + ميزانية + سؤال تلقائي
  presentation/cubit/voice_cubit.dart NEW  idle / recording / transcribing / denied / failed
  presentation/widgets/voice_button.dart, attachment_preview.dart NEW
  presentation/widgets/chat_input.dart, message_bubble.dart
  presentation/image_viewer_page.dart NEW
ios/Runner/Info.plist           NSMicrophone / NSCamera / NSPhotoLibrary UsageDescription
android/.../AndroidManifest.xml RECORD_AUDIO
```

## 5. الشاشة

```text
│              ┌──────────┐    │
│              │  [صورة]  │    │  ← فقاعة المستخدم: الصورة، وتحتها النص لو فيه
│              │ ده نوعه؟ │    │
│              └──────────┘    │
│ ┌────┐                       │
│ │[🖼]✕│                      │  ← معاينة قبل الإرسال
│ └────┘                       │
│ 📎 [ اكتب رسالتك      ] 🎤 ⬆ │
│                              │
│ ● 0:07  ▁▃▅▇▅▃  [⏹]          │  ← وانت بتسجّل، الشريط ده بياخد مكان الحقل
```

## 6. الخطوات

### 1. نتأكد إن Gemini بيقبل صوت

نعمل ملف WAV فيه كلام عربي وإنجليزي بـ `say` على الماك، ونبعته لـ `/api/transcribe` على السيرفر وهو شغّال محلي، ونشوف النص اللي راجع.

### 2. Backend: `/api/transcribe`

```csharp
public sealed record TranscribeRequest(MediaDto? Audio);

app.MapPost("/api/transcribe", TranscribeAsync).RequireRateLimiting(ChatEndpoints.RateLimitPolicy);

// validation: audio/wav (أو mp4/aac/mpeg/ogg/flac)، مش فاضي، ≤ MaxAudioBytes
var message = new ChatMessageDto("user", "Transcribe this recording.", request.Audio);
var text = string.Concat(await gemini.StreamAsync([message], ct, options.Prompt).ToListAsync(ct));
return Results.Ok(new { text = text.Trim() });   // GeminiException → 502 + رسالة آمنة
```

الـ prompt: "اكتب الكلام بنفس لغته، ولو فيه كلام مخلوط سيبه زي ما هو. ظبط علامات الترقيم والكلمات اللي اتسمعت غلط بوضوح. متترجمش، ومتردش على الكلام، ومتضيفش حاجة. ولو مفيش كلام، رجّع نص فاضي."

التيستات (fake `IGeminiClient`): 200 والنص راجع، و 400 لو مفيش صوت أو النوع غلط أو الـ base64 بايظ، و 413 لو الحجم كبير، و 502 مع رسالة آمنة لو Gemini فشل، والـ prompt بيوصل لـ Gemini.

### 3. الصور: `ImageStore` + `buildHistory`

```dart
Future<String> save(Uint8List bytes)  // → '1734600000000.jpg'
Future<String?> readBase64(String name) // null لو الملف اتمسح

// buildHistory: من الأحدث للأقدم، لحد 14 MB؛ الصور الأقدم بيتبعت نصها بس
// رسالة فيها صورة من غير نص ← text = describePrompt
```

### 4. الإرفاق والمعاينة والفقاعة

```dart
final file = await ImagePicker().pickImage(
  source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80,
);
```

- المعاينة بتظهر بـ fade مع scale من 0.9، وزرار ✕ بيشيلها. وزرار الإرسال بيشتغل لو فيه نص **أو** صورة.
- الفقاعة بتعرض الصورة بـ `Image.file`، عرضها أقصاه 240 وزواياها مدورة. والضغط عليها بيفتح `ImageViewerPage` بـ `Hero` و `InteractiveViewer`.

### 5. الصوت: `VoiceRecorder` + `VoiceCubit`

```dart
enum VoiceStatus { idle, recording, transcribing, denied, failed }

Future<void> toggle() async {
  if (state.status == VoiceStatus.recording) return _finish();
  if (!await _recorder.hasPermission()) { if (isClosed) return; emit(denied); return; }
  await _recorder.start();          // WAV 16 kHz mono
  if (isClosed) return;
  emit(recording);                  // + timer + amplitude stream؛ وقف تلقائي عند 60 ث
}

Future<void> _finish() async {
  final bytes = await _recorder.stop();
  if (isClosed) return;
  emit(transcribing);
  final text = await _transcribe(bytes);  // safe emit بعد الـ await
  ...
}
```

النص بيتحط في الحقل (ولو كان فيه كلام قبلها، بيتضاف بعده بمسافة)، ومبيتبعتش لوحده. ولو التسجيل أقل من نص ثانية بنتجاهله. ولو الإذن اترفض، بنعرض رسالة واضحة.

### 6. الصلاحيات

```xml
<!-- Info.plist -->
<key>NSMicrophoneUsageDescription</key><string>The microphone records your voice to turn it into a message.</string>
<key>NSCameraUsageDescription</key><string>The camera takes a photo to ask about.</string>
<key>NSPhotoLibraryUsageDescription</key><string>Choose a photo to ask about.</string>
```

```xml
<!-- AndroidManifest.xml -->
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
```

### 7. الترجمة (فصحى بسيطة)

| key | العربية | English |
|---|---|---|
| attachImage | إرفاق صورة | Attach image |
| camera | الكاميرا | Camera |
| gallery | معرض الصور | Photo library |
| removeImage | إزالة الصورة | Remove image |
| describeImagePrompt | صف هذه الصورة باللغة العربية. | Describe this image in English. |
| imageTooLarge | الصورة كبيرة جداً. اختر صورة أصغر. | The image is too large. Choose a smaller one. |
| imageUnavailable | الصورة غير متاحة | Image not available |
| voiceStart | تسجيل رسالة صوتية | Record a voice message |
| voiceStop | إيقاف التسجيل | Stop recording |
| transcribing | جارٍ تحويل الصوت إلى نص… | Turning your voice into text… |
| micDenied | لم يُسمح باستخدام الميكروفون. فعّله من الإعدادات. | Microphone access was not allowed. Turn it on in Settings. |
| voiceEmpty | لم أسمع كلاماً. حاول مرة أخرى. | I didn't catch any speech. Try again. |

### 8. تيستات التطبيق

- `buildHistory`: الصورة بتتبعت بالـ base64، والصور الأقدم بتتشال لما الميزانية تخلص، والسؤال التلقائي بيتحط لما مفيش نص، والصورة اللي ملفها اتمسح بيتبعت نصها بس.
- `ImageStore` بـ temp dir.
- `TranscribeRemoteDataSource` بـ `MockClient`: 200 بيرجّع النص، والـ 502 والـ 429 بيتحولوا لـ `ChatFailure`.
- `VoiceCubit` بـ fake recorder و fake transcriber: idle ← recording ← transcribing ← النص، والإذن المرفوض ← denied، ومفيش `emit` بعد `close()`.
- `ChatCubit.send(image:)`: الرسالة فيها `imageName`.

## 7. إمتى نقول خلصت؟

- [x] `dotnet test` (59) و `flutter analyze` و `flutter test` (54) كلهم ناجحين.
- [x] `/api/transcribe` بملف `say` عربي وإنجليزي ومخلوط ← النص صح ومش مترجم. والصوت الهادي ← نص فاضي.
- [x] على الـ simulator: صورة من غير نص ← الفقاعة فيها الصورة بس، والرد بيوصفها. وبعد قفل التطبيق وفتحه، الصورة لسه موجودة. والضغط عليها بيفتحها full screen.
- [x] المايك: تسجّل، وبعدين توقف، فالنص يتكتب في الحقل. ولو الإذن اترفض، تظهر رسالة واضحة.
  - ✅ الإذن المرفوض ← رسالة "Microphone access was not allowed…".
  - ✅ تسجيل بصوت حقيقي: المستخدم جربه وشغال (2026-12-19).
- [x] مسح المحادثة بيمسح فولدر الصور.

### اتعلمناه أثناء التجربة

- **"Describe this image." لوحدها ← Gemini رد بالإسباني.** الحل: السؤال التلقائي بيحدد اللغة ("صف هذه الصورة باللغة العربية.").
- **Gemini بيكتب الكلمات الإنجليزي بحروف فارسي** (ديپلوي). الحل: الـ prompt بيطلب حروف لاتيني للكلام الإنجليزي.
- **صوت "تنك" قصير ← Gemini بيألف جملة.** الحل في التطبيق: تسجيل أقل من 0.7 ثانية أو أهدى من -45 dBFS مش بيتبعت. والمستخدم بيراجع النص قبل ما يبعته.
- **رسالة "الصورة مش موجودة" كانت بتعمل overflow** جوه 240 بكسل. اتصلحت بـ `Flexible`، وعليها تيست.

## 8. لسه من المرحلة 02

Stop و Retry من الواجهة و Android emulator. هنجربهم مع المرحلة دي.
