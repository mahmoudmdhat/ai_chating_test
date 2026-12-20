# Feature 04 — Native OCR (الأيام 8–10)

> الحالة: **اتنفذت** (2026-12-20). الدليل: [guides/04-native-ocr-guide.md](../guides/04-native-ocr-guide.md).
> المتطلبات: OC-1 … OC-6 من [01-srs.md](../01-srs.md).
> مفيش تغيير في الـ backend. الشغل كله في Flutter و Kotlin و Swift.

## 1. الهدف

المستخدم يختار صورة فيها كلام، ويدوس **"استخرج النص"**، فالنص يتقري **على الموبايل من غير إنترنت**
ويتكتب في حقل الكتابة، علشان يعدّله ويبعته.

## 2. الصورة

```mermaid
sequenceDiagram
  actor U as المستخدم
  participant In as ChatInput
  participant C as OcrCubit
  participant Ch as MethodChannel<br/>ai_assistant/ocr
  participant A as Android<br/>Kotlin + ML Kit
  participant I as iOS<br/>Swift + Vision

  U->>In: يختار صورة ← يدوس "استخرج النص"
  In->>C: recognize(path)
  C->>Ch: recognizeText({path})
  alt Android
    Ch->>A: InputImage.fromFilePath ← TextRecognizer.process
  else iOS
    Ch->>I: VNRecognizeTextRequest (.accurate)
  end
  Ch-->>C: { text, blocks: [{text, left, top, width, height}] }
  alt فيه نص
    C-->>In: text ← يتضاف للحقل
  else فاضي أو خطأ
    C-->>In: notice ← SnackBar
  end
```

## 3. القرارات (محتاجة موافقتك)

| # | القرار | اقتراحي | ليه |
|---|---|---|---|
| 1 | مكتبة أندرويد | `com.google.mlkit:text-recognition:16.0.1` (**bundled**) | الموديل جوه التطبيق، فبيشتغل من غير نت من أول مرة. الـ APK بيكبر حوالي 4 MB. النسخة التانية (Play Services) بتنزّل الموديل وقت أول استخدام |
| 2 | iOS | Apple Vision، وده جزء من النظام | مفيش أي package جديد |
| 3 | العربي على iOS | `.accurate` + `recognitionLanguages` = `ar-SA` و `en-US` لو موجودين | جربتها: Vision على الماك (27.2) بيقرا `ar-SA`، بس في `accurate` بس. على iOS 16 ممكن العربي ما يكونش موجود، فبنسأل وقت التشغيل (`supportedRecognitionLanguages`) |
| 4 | العربي على أندرويد | **إنجليزي بس**، ونكتبها في الـ README (OC-5 = Should) | ML Kit فيه Latin والصيني والياباني والكوري والهندي (Devanagari)، ومفيهوش عربي. هنتأكد من ده في الخطوة 1 |
| 5 | Plugin ولا كود في التطبيق | كود في التطبيق: `OcrHandler.kt` و `OcrPlugin.swift` | أبسط، والمشروع للعرض. وهيبقى سهل يتنقل لـ plugin بعدين |
| 6 | `path` ولا bytes | `path` من `image_picker` (زي OC-3) | من غير ما ننقل 1–4 MB في الـ channel |

## 4. الملفات

```text
app/
  android/app/build.gradle.kts                        + ML Kit dependency
  android/app/src/main/kotlin/.../MainActivity.kt     يسجّل الـ channel
  android/app/src/main/kotlin/.../OcrHandler.kt       جديد
  ios/Runner/AppDelegate.swift                        يسجّل OcrPlugin
  ios/Runner/OcrPlugin.swift                          جديد (+ يتضاف للـ Xcode project)
  lib/features/ocr/
    domain/text_recognizer.dart                       العقد + RecognizedText
    data/ocr_channel.dart                             MethodChannel
    presentation/ocr_cubit.dart + ocr_state.dart
  lib/features/chat/presentation/widgets/
    chat_input.dart                                   يحفظ path الصورة + زرار
    attachment_preview.dart                           زرار "استخرج النص"
  test/features/ocr/                                  تيستات
```

## 5. الشاشة

```text
┌──────────────────────────────┐
│  ┌──────┐                    │
│  │ صورة │✕   [ 🔍 استخرج النص ] │  ← الزرار جنب المعاينة
│  └──────┘                    │
│ 📎 [ النص بيتكتب هنا…     ] ➤ │
└──────────────────────────────┘
```

أثناء القراءة: spinner صغير مكان أيقونة الزرار. والزرار بيظهر بـ fade + scale من 0.9، زي المعاينة.

## 6. الخطوات

### 1. نجرّب المكتبتين لوحدهم

- Vision: سكريبت Swift على صورة فيها عربي وإنجليزي.
- ML Kit: نتأكد من اللغات المدعومة من الـ docs قبل ما نضيف الـ dependency.

### 2. العقد في Dart

```dart
// lib/features/ocr/domain/text_recognizer.dart
abstract interface class TextRecognizer {
  /// Throws [OcrException] when the image can't be read.
  Future<RecognizedText> recognize(String imagePath);
}

class RecognizedText {
  const RecognizedText({required this.text, required this.blocks});
  final String text;
  final List<TextBlock> blocks;
  bool get isEmpty => text.trim().isEmpty;
}
```

```dart
// lib/features/ocr/data/ocr_channel.dart
class OcrChannel implements TextRecognizer {
  static const _channel = MethodChannel('ai_assistant/ocr');

  @override
  Future<RecognizedText> recognize(String imagePath) async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>(
        'recognizeText',
        {'path': imagePath},
      );
      return RecognizedText.fromMap(map ?? const {});
    } on PlatformException catch (e) {
      throw OcrException(e.code);
    }
  }
}
```

### 3. أندرويد (Kotlin + ML Kit)

```kotlin
// OcrHandler.kt
class OcrHandler(private val context: Context) : MethodChannel.MethodCallHandler {
  private val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    if (call.method != "recognizeText") return result.notImplemented()
    val path = call.argument<String>("path") ?: return result.error("bad_args", null, null)
    val image = try {
      InputImage.fromFilePath(context, Uri.fromFile(File(path))) // reads EXIF rotation
    } catch (e: IOException) {
      return result.error("no_file", null, null)
    }
    recognizer.process(image)
      .addOnSuccessListener { text -> result.success(text.toMap()) }
      .addOnFailureListener { result.error("failed", null, null) }
  }
}
```

```kotlin
// MainActivity.kt
override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
  super.configureFlutterEngine(flutterEngine)
  MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ai_assistant/ocr")
    .setMethodCallHandler(OcrHandler(applicationContext))
}
```

### 4. iOS (Swift + Vision)

```swift
// OcrPlugin.swift
final class OcrPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "ai_assistant/ocr", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(OcrPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "recognizeText" else { return result(FlutterMethodNotImplemented) }
    // load UIImage → cgImage + orientation → VNImageRequestHandler
    // request.recognitionLevel = .accurate
    // request.recognitionLanguages = ["ar-SA", "en-US"] ∩ supported
    // work on a background queue, reply on the main queue
  }
}
```

```swift
// AppDelegate.swift → didInitializeImplicitFlutterEngine
OcrPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "OcrPlugin")!)
```

الـ `blocks`: على أندرويد من `boundingBox`. وعلى iOS من `boundingBox`، وده نسبة من 0 لـ 1 وبيبدأ من تحت، فبنحوّله لـ pixels من فوق.

### 5. `OcrCubit` (safe emit)

```dart
Future<void> recognize(String path) async {
  final request = ++_request;
  emit(state.copyWith(status: OcrStatus.running));
  try {
    final result = await _recognizer.recognize(path);
    if (_isStale(request)) return;
    emit(result.isEmpty
        ? state.done(notice: OcrNotice.noText)
        : state.done(text: result.text));
  } on OcrException {
    if (_isStale(request)) return;
    emit(state.done(notice: OcrNotice.failed));
  }
}
```

وزي `VoiceCubit`، فيه `event` علشان الـ listener يشتغل كل مرة. ولو المستخدم شال الصورة، النتيجة القديمة بتترمي.

### 6. الواجهة

- `ChatInput` بيحفظ `file.path` جنب الـ bytes.
- زرار "استخرج النص" جنب المعاينة. النص بيتضاف للحقل (OC-4)، والصورة بتفضل، فالمستخدم يقدر يبعت الاتنين أو يشيل الصورة.

### 7. الترجمة (فصحى بسيطة)

| key | العربية | English |
|---|---|---|
| ocrExtract | استخرج النص | Extract text |
| ocrRunning | جارٍ قراءة النص… | Reading the text… |
| ocrNoText | لم أجد نصاً في الصورة. | I couldn't find any text in the image. |
| ocrFailed | تعذّرت قراءة الصورة. حاول مرة أخرى. | Couldn't read the image. Try again. |

### 8. التيستات

- `OcrChannel` بـ `TestDefaultBinaryMessengerBinding` (mock channel): map ← `RecognizedText`، و `PlatformException` ← `OcrException`.
- `OcrCubit`: running ← text، فاضي ← noText، خطأ ← failed، ومفيش `emit` بعد `close()`، ونتيجة قديمة بتترمي.
- Widget: الزرار يظهر بس لما يكون فيه صورة، والنص يتضاف للحقل.

## 7. إمتى نقول خلصت؟

- [x] `flutter analyze` و `flutter test` (69) ناجحين، ومفيش `Colors.` جديدة.
- [x] iOS simulator (iPhone 18 Pro، iOS 27.2): إيصال فيه 4 سطور إنجليزي وعربي ← الـ 4 سطور اتقروا صح بالظبط.
- [ ] Android، **ومفيش نت (airplane mode)**: صورة فيها إنجليزي ← النص صح.
  - ✅ الـ APK اتبنى، و Kotlin + ML Kit اتعملهم compile.
  - ✅ التطبيق اشتغل على موبايل Android حقيقي (المستخدم، 2026-12-20).
  - ⏳ نتيجة OCR في airplane mode لسه ما اتقالتش صراحة.
- [x] صورة من غير كلام ← "I couldn't find any text in the image." (iOS).
- [x] الـ README فيه جدول: اللغة × المنصة ← مدعوم ولا لأ.

### إضافات بعد التجربة

- **الضغط على الصورة قبل الإرسال بيفتحها full screen** (طلب المستخدم). نفس `ImageViewerPage`، مع `Hero`.
- **الـ scroll على Android كان تقيل:** السبب الأكبر إن الـ APK كان debug. نسخة profile بقت أنعم (المستخدم جربها).
  وكمان الرد اللي بيتكتب بقى يتبني تاني بس مع كل حرف جديد، مش كل frame.

### اتعلمناه أثناء التنفيذ

- **ML Kit مفيهوش عربي خالص.** اتأكدنا من Google Maven: Latin والصيني و Devanagari والياباني والكوري بس.
- **Vision بيقرا العربي بـ `.accurate` بس.** و `.fast` فيه 6 لغات لاتينية بس.
- **أول قراءة على الـ simulator أبطأ** (حوالي 3 ثواني)، لأن Vision بيحمّل الموديل. اللي بعدها أسرع.
- **المعاينة مكانش فيها `errorBuilder`**: صورة بايظة كانت بتطلع صندوق الخطأ الكبير وتعمل overflow. اتصلح، والتيست كشفه.
- **ملف Swift جديد لازم يتضاف لمشروع Xcode.** استخدمنا الـ gem `xcodeproj` (جاي مع CocoaPods) بدل ما نعدّل `project.pbxproj` بإيدينا.

## 8. حاجات من المراحل اللي فاتت

- المرحلة 02: Stop و Retry من الواجهة، والتجربة على Android. هنعملهم مع خطوة Android هنا، لأننا هنشغّل الـ emulator كده كده.
