# Guide 04 — إزاي عملنا OCR على الموبايل (Kotlin + Swift)

> الخطة: [features/04-native-ocr-plan.md](../features/04-native-ocr-plan.md) · الكود: [`app/`](../../app)

## 1. عملنا إيه في سطرين

بتختار صورة وتدوس **"استخرج النص"**، فالموبايل نفسه يقرا الكلام اللي فيها **من غير إنترنت**، والنص يتكتب في الحقل علشان تعدّله.
على Android الشغل بـ Kotlin و ML Kit، وعلى iOS بـ Swift و Apple Vision، والاتنين بيتكلموا مع Dart من خلال **channel واحد بنفس العقد**.

## 2. الصورة الكبيرة

```mermaid
flowchart TB
  subgraph Dart
    Btn[زرار استخرج النص] --> Cubit[OcrCubit]
    Cubit --> Contract[TextRecognizer<br/>العقد]
    Channel[OcrChannel] -. implements .-> Contract
  end
  Channel -->|"MethodChannel ai_assistant/ocr<br/>recognizeText({path})"| Native
  subgraph Native
    A[OcrHandler.kt<br/>ML Kit bundled]
    I[OcrPlugin.swift<br/>Vision .accurate]
  end
  Native -->|"{text, blocks}"| Channel
```

**يعني إيه MethodChannel؟** ده خط بين Dart والكود الـ native. Dart بيبعت اسم method ومعاه arguments، والـ native بيرد بـ map، أو بـ error ليه `code`.

## 3. العقد الواحد

```text
recognizeText({ path: "/.../image.jpg" })
  → { text: "سطر 1\nسطر 2",
      blocks: [ { text, left, top, width, height } ] }   // pixels من فوق-شمال
  ✗ PlatformException(code: no_file | bad_args | failed)
```

- Dart بيحوّل الـ map لـ `RecognizedText`، والـ error لـ `OcrException(code)`.
- ولو مفيش native خالص، زي في التيستات أو على desktop، الـ `MissingPluginException` بتتحول لـ `failed`.

## 4. الأفكار المهمة

### 1. نبعت `path` مش bytes

`image_picker` بيحفظ الصورة في ملف أصلاً. لو بعتنا الـ path، مش هننقل 1 لـ 4 MB في الـ channel.

### 2. Android: ML Kit **bundled**

```kotlin
implementation("com.google.mlkit:text-recognition:16.0.1")
```

- النسخة الـ bundled الموديل بتاعها جوه الـ APK، فبتشتغل من غير نت من أول مرة.
- نسخة Play Services بتنزّل الموديل وقت أول استخدام، فأول مرة محتاجة نت.
- `InputImage.fromFilePath` بيقرا الـ EXIF، فالصورة المتصوّرة بالعرض بتتقري صح.
- **ML Kit مفيهوش عربي خالص.** اتأكدنا من Google Maven: Latin والصيني و Devanagari والياباني والكوري بس.

### 3. iOS: Vision بـ `.accurate`

```swift
request.recognitionLevel = .accurate
let supported = (try? request.supportedRecognitionLanguages()) ?? []
request.recognitionLanguages = ["ar-SA", "en-US"].filter(supported.contains)
```

- العربي موجود في `.accurate` بس. و `.fast` فيه 6 لغات لاتينية بس.
- بنسأل النظام وقت التشغيل عن اللغات اللي عنده، لأن iOS 16 ممكن ما يكونش فيه عربي.
- الشغل بيحصل على background queue، والرد بيرجع على الـ main queue.
- Vision بيدّي الـ box كنسبة من 0 لـ 1، والعدّ بيبدأ من تحت. بنحوّلها لـ pixels من فوق، علشان تبقى زي Android.

### 4. تسجيل الكود الـ native من غير package

- **Android:** في `MainActivity.configureFlutterEngine`، وبنقفل الـ recognizer في `cleanUpFlutterEngine`.
- **iOS:** في `AppDelegate.didInitializeImplicitFlutterEngine`، لأن القالب الجديد بيستخدم implicit engine.
- **أي ملف Swift جديد لازم يتضاف لمشروع Xcode.** استخدمنا الـ gem `xcodeproj` اللي جاي مع CocoaPods، والتعديل كان 4 سطور بس في `project.pbxproj`:

```ruby
ref = group.new_reference("OcrPlugin.swift")
target.source_build_phase.add_file_reference(ref)
```

### 5. `OcrCubit` بنفس قواعد الأمان

- **عداد `_request`:** أي نتيجة جاية من طلب قديم بتترمي. ده بيحصل لو شلت الصورة أو اخترت صورة غيرها.
- **ضغطة تانية أثناء القراءة** ما بتعملش حاجة.
- **`event` بيزيد مع كل نتيجة**، فالـ listener بيشتغل مرة واحدة بالظبط.

## 5. مشاكل قابلناها

| المشكلة | السبب | الحل |
|---|---|---|
| overflow في معاينة الصورة في التيست | صورة PNG بايظة، و Flutter في debug بيعرض صندوق خطأ عرضه 421px | `errorBuilder` بأيقونة صغيرة + زرار `Flexible` |
| الضغط على الصورة ما بيفتحهاش على الـ simulator | أداة الـ simulator بتبعت لمسة سريعة جداً | لمسة 150ms اشتغلت. صباع حقيقي ما عندهوش المشكلة دي |
| الـ scroll تقيل على Android | APK بنسخة debug | نسخة profile، والرد بيتبني تاني مع كل حرف بس |
| نسخة profile مش بتكلّم الـ backend | `http` كان مسموح في debug بس | `usesCleartextTraffic` في الـ profile manifest، و release لسه ممنوع |

## 6. تشغيل وتجربة

```bash
cd app && flutter run
```

APK سريع لموبايل حقيقي على نفس الـ Wi-Fi:

```bash
flutter build apk --profile --target-platform android-arm64 --dart-define=API_BASE_URL=http://<mac-ip>:5080
```

## 7. خريطة الملفات

```text
app/lib/features/ocr/
  domain/text_recognizer.dart      TextRecognizer + RecognizedText + OcrBlock + OcrException
  data/ocr_channel.dart            MethodChannel
  presentation/ocr_cubit.dart      running → text / noText / failed
app/android/app/src/main/kotlin/com/mesaco/ai_assistant/
  OcrHandler.kt                    ML Kit
  MainActivity.kt                  تسجيل الـ channel
app/ios/Runner/
  OcrPlugin.swift                  Vision
  AppDelegate.swift                تسجيل الـ plugin
app/test/features/ocr/             channel، cubit، UI
```
