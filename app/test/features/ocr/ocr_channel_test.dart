import 'package:ai_assistant/features/ocr/data/ocr_channel.dart';
import 'package:ai_assistant/features/ocr/domain/text_recognizer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(OcrChannel.channel, null));

  test('sends the path and reads text and blocks', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(OcrChannel.channel, (call) async {
      received = call;
      return {
        'text': 'Hello\nمرحبا',
        'blocks': [
          {'text': 'Hello', 'left': 10, 'top': 20, 'width': 30, 'height': 8},
        ],
      };
    });

    final result = await const OcrChannel().recognize('/tmp/a.jpg');

    expect(received?.method, 'recognizeText');
    expect(received?.arguments, {'path': '/tmp/a.jpg'});
    expect(result.text, 'Hello\nمرحبا');
    expect(result.blocks, const [
      OcrBlock(text: 'Hello', left: 10, top: 20, width: 30, height: 8),
    ]);
  });

  test('a platform error becomes OcrException with its code', () async {
    messenger.setMockMethodCallHandler(
      OcrChannel.channel,
      (call) async => throw PlatformException(code: 'no_file'),
    );

    expect(
      () => const OcrChannel().recognize('/missing.jpg'),
      throwsA(isA<OcrException>().having((e) => e.code, 'code', 'no_file')),
    );
  });

  test('no native side (e.g. a test or desktop) becomes failed', () async {
    expect(
      () => const OcrChannel().recognize('/tmp/a.jpg'),
      throwsA(isA<OcrException>().having((e) => e.code, 'code', 'failed')),
    );
  });

  test('an empty or broken reply is empty text, not a crash', () {
    expect(RecognizedText.fromMap(const {}).isEmpty, isTrue);
    expect(
      RecognizedText.fromMap(const {
        'text': '  ',
        'blocks': ['not a map'],
      }),
      const RecognizedText(text: '  '),
    );
  });
}
