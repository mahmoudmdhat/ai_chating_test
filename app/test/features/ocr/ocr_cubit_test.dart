import 'dart:async';

import 'package:ai_assistant/features/ocr/domain/text_recognizer.dart';
import 'package:ai_assistant/features/ocr/presentation/ocr_cubit.dart';
import 'package:ai_assistant/features/ocr/presentation/ocr_state.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeRecognizer implements TextRecognizer {
  Completer<RecognizedText> reply = Completer<RecognizedText>();
  final paths = <String>[];

  @override
  Future<RecognizedText> recognize(String imagePath) {
    paths.add(imagePath);
    return reply.future;
  }
}

void main() {
  late FakeRecognizer recognizer;
  late OcrCubit cubit;

  setUp(() {
    recognizer = FakeRecognizer();
    cubit = OcrCubit(recognizer);
  });

  tearDown(() => cubit.close());

  test('running, then the trimmed text with a new event', () async {
    final done = cubit.recognize('/a.jpg');
    expect(cubit.state.isRunning, isTrue);

    recognizer.reply.complete(const RecognizedText(text: '  Total: 42 \n'));
    await done;

    expect(recognizer.paths, ['/a.jpg']);
    expect(cubit.state, const OcrState(text: 'Total: 42', event: 1));
  });

  test('no text in the image gives the noText notice', () async {
    final done = cubit.recognize('/a.jpg');
    recognizer.reply.complete(const RecognizedText(text: ' '));
    await done;

    expect(cubit.state, const OcrState(notice: OcrNotice.noText, event: 1));
  });

  test('a platform error gives the failed notice', () async {
    final done = cubit.recognize('/a.jpg');
    recognizer.reply.completeError(const OcrException('failed'));
    await done;

    expect(cubit.state, const OcrState(notice: OcrNotice.failed, event: 1));
  });

  test('a second tap while reading is ignored', () async {
    final first = cubit.recognize('/a.jpg');
    await cubit.recognize('/a.jpg');
    expect(recognizer.paths, hasLength(1));

    recognizer.reply.complete(const RecognizedText(text: 'x'));
    await first;
  });

  test('cancel drops a late result (image removed)', () async {
    final done = cubit.recognize('/a.jpg');
    cubit.cancel();
    expect(cubit.state.isRunning, isFalse);

    recognizer.reply.complete(const RecognizedText(text: 'late'));
    await done;

    expect(cubit.state.text, isNull);
    expect(cubit.state.event, 0);
  });

  test('no emit after close', () async {
    final done = cubit.recognize('/a.jpg');
    await cubit.close();

    recognizer.reply.complete(const RecognizedText(text: 'late'));
    await expectLater(done, completes); // no StateError
  });
}
