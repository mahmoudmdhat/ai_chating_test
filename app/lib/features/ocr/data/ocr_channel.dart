import 'package:flutter/services.dart';

import '../domain/text_recognizer.dart';

/// One channel, same contract on both platforms (OC-3):
/// `recognizeText({path})` → `{text, blocks: [{text, left, top, width, height}]}`.
/// Android: Kotlin + ML Kit (`OcrHandler.kt`). iOS: Swift + Vision (`OcrPlugin.swift`).
class OcrChannel implements TextRecognizer {
  const OcrChannel();

  static const channel = MethodChannel('ai_assistant/ocr');

  @override
  Future<RecognizedText> recognize(String imagePath) async {
    try {
      final map = await channel.invokeMapMethod<Object?, Object?>(
        'recognizeText',
        {'path': imagePath},
      );
      return RecognizedText.fromMap(map ?? const {});
    } on PlatformException catch (e) {
      throw OcrException(e.code);
    } on MissingPluginException {
      throw const OcrException('failed');
    }
  }
}
