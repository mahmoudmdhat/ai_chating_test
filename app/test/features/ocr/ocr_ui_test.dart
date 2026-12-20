import 'dart:async';
import 'dart:typed_data';

import 'package:ai_assistant/features/chat/domain/voice_recorder.dart';
import 'package:ai_assistant/features/chat/presentation/cubit/voice_cubit.dart';
import 'package:ai_assistant/features/chat/presentation/widgets/attachment_preview.dart';
import 'package:ai_assistant/features/chat/presentation/widgets/chat_input.dart';
import 'package:ai_assistant/features/ocr/domain/text_recognizer.dart';
import 'package:ai_assistant/features/ocr/presentation/ocr_cubit.dart';
import 'package:ai_assistant/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Recognizer implements TextRecognizer {
  final reply = Completer<RecognizedText>();

  @override
  Future<RecognizedText> recognize(String imagePath) => reply.future;
}

class _Recorder implements VoiceRecorder {
  @override
  Future<bool> hasPermission() async => true;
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

// A valid 1x1 PNG, so Image.memory can decode it.
final _png = Uint8List.fromList(const [
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  13,
  73,
  68,
  65,
  84,
  120,
  156,
  99,
  248,
  207,
  192,
  240,
  31,
  0,
  5,
  0,
  1,
  255,
  137,
  153,
  61,
  29,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
]);

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('no path: no extract button', (tester) async {
    await tester.pumpWidget(
      _wrap(AttachmentPreview(bytes: _png, onRemove: () {})),
    );
    expect(find.text('Extract text'), findsNothing);
  });

  testWidgets('extract button calls back, and shows progress', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        AttachmentPreview(
          bytes: _png,
          onRemove: () {},
          onExtract: () => taps++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Extract text'));
    expect(taps, 1);

    await tester.pumpWidget(
      _wrap(
        AttachmentPreview(
          bytes: _png,
          onRemove: () {},
          onExtract: () => taps++,
          isExtracting: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Reading the text…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('tapping the image opens it; no callback, no tap', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _wrap(
        AttachmentPreview(
          bytes: _png,
          onRemove: () {},
          onOpen: () => opened++,
          heroTag: 'attachment-a',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open image'));
    expect(opened, 1);
    expect(find.byType(Hero), findsOneWidget);

    await tester.pumpWidget(
      _wrap(AttachmentPreview(bytes: _png, onRemove: () {})),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Open image'), findsNothing);
  });

  testWidgets('Arabic label fits next to the image', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AttachmentPreview(bytes: _png, onRemove: () {}, onExtract: () {}),
        locale: const Locale('ar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('استخرج النص'), findsOneWidget);
  });

  testWidgets('extracted text lands in the field (OC-4)', (tester) async {
    final recognizer = _Recognizer();
    final ocr = OcrCubit(recognizer);
    await tester.pumpWidget(
      _wrap(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: ocr),
            BlocProvider(
              create: (_) => VoiceCubit(_Recorder(), _Transcriber()),
            ),
          ],
          child: ChatInput(
            isStreaming: false,
            onSend: (_, _) {},
            onStop: () {},
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Translate:');
    unawaited(ocr.recognize('/a.jpg'));
    recognizer.reply.complete(const RecognizedText(text: 'Total: 42'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'Translate:\nTotal: 42');
    await ocr.close();
  });
}
