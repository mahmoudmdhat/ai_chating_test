import 'dart:typed_data';

import 'package:ai_assistant/app.dart';
import 'package:ai_assistant/features/chat/domain/chat_repository.dart';
import 'package:ai_assistant/features/chat/domain/voice_recorder.dart';
import 'package:ai_assistant/features/export/domain/reply_exporter.dart';
import 'package:ai_assistant/features/ocr/domain/text_recognizer.dart';

/// The whole [App] with a real [repository] and quiet fakes for the device
/// parts (microphone, OCR, PDF), for widget and integration tests.
App testApp(ChatRepository repository) => App(
  repository: repository,
  transcriber: _Transcriber(),
  createRecorder: _Recorder.new,
  textRecognizer: _Recognizer(),
  replyExporter: _Exporter(),
);

class _Recorder implements VoiceRecorder {
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<void> start() async {}
  @override
  Stream<double> levels() => const Stream.empty();
  @override
  Future<Uint8List?> stop() async => null;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> dispose() async {}
}

class _Transcriber implements Transcriber {
  @override
  Future<String> transcribe(Uint8List wav) async => '';
}

class _Recognizer implements TextRecognizer {
  @override
  Future<RecognizedText> recognize(String imagePath) =>
      throw const OcrException('not in tests');
}

class _Exporter implements ReplyExporter {
  @override
  Future<void> exportPdf(String markdown) async {}
}
