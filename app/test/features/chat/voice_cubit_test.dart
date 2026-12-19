import 'dart:async';
import 'dart:typed_data';

import 'package:ai_assistant/features/chat/domain/chat_failure.dart';
import 'package:ai_assistant/features/chat/domain/voice_recorder.dart';
import 'package:ai_assistant/features/chat/presentation/cubit/voice_cubit.dart';
import 'package:ai_assistant/features/chat/presentation/cubit/voice_state.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeRecorder implements VoiceRecorder {
  bool permission = true;
  bool cancelled = false;
  bool disposed = false;
  final levelsController = StreamController<double>.broadcast();

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<void> start() async {}

  @override
  Stream<double> levels() => levelsController.stream;

  @override
  Future<Uint8List?> stop() async => Uint8List.fromList([1, 2, 3]);

  @override
  Future<void> cancel() async => cancelled = true;

  @override
  Future<void> dispose() async => disposed = true;
}

class FakeTranscriber implements Transcriber {
  Completer<String> reply = Completer<String>();
  int calls = 0;

  @override
  Future<String> transcribe(Uint8List wav) {
    calls++;
    return reply.future;
  }
}

void main() {
  late FakeRecorder recorder;
  late FakeTranscriber transcriber;
  late DateTime clock;
  late VoiceCubit cubit;

  setUp(() {
    recorder = FakeRecorder();
    transcriber = FakeTranscriber();
    clock = DateTime(2026);
    cubit = VoiceCubit(recorder, transcriber, now: () => clock);
  });

  tearDown(() async {
    if (!cubit.isClosed) await cubit.close();
  });

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  /// Starts, speaks loudly for [seconds], and stops.
  Future<void> record({int seconds = 2, double loudness = -20}) async {
    await cubit.toggle();
    recorder.levelsController.add(loudness);
    await pump();
    clock = clock.add(Duration(seconds: seconds));
    await cubit.toggle();
  }

  /// Records two loud seconds and stops: the cubit is now transcribing.
  /// Returns the stop call, which finishes when the transcript is handled
  /// (in a record: an `async` function can't return a bare Future).
  Future<({Future<void> done})> startTranscribing() async {
    await cubit.toggle();
    recorder.levelsController.add(-20);
    await pump();
    clock = clock.add(const Duration(seconds: 2));
    final finishing = cubit.toggle();
    await pump();
    expect(cubit.state.status, VoiceStatus.transcribing);
    return (done: finishing);
  }

  test('records, transcribes and hands over the text', () async {
    await cubit.toggle();
    expect(cubit.state.status, VoiceStatus.recording);

    recorder.levelsController.add(-20);
    await pump();
    expect(cubit.state.level, greaterThan(0));

    clock = clock.add(const Duration(seconds: 2));
    final finishing = cubit.toggle();
    await pump();
    expect(cubit.state.status, VoiceStatus.transcribing);

    transcriber.reply.complete('  Hello there ');
    await finishing;
    expect(cubit.state.status, VoiceStatus.idle);
    expect(cubit.state.text, 'Hello there');
    expect(cubit.state.event, 1);
  });

  test('a refused microphone gives a notice (VO-3)', () async {
    recorder.permission = false;

    await cubit.toggle();

    expect(cubit.state.status, VoiceStatus.idle);
    expect(cubit.state.notice, VoiceNotice.micDenied);
  });

  test(
    'a silent recording is not sent (the model would invent words)',
    () async {
      await record(loudness: -55);

      expect(transcriber.calls, 0);
      expect(cubit.state.notice, VoiceNotice.noSpeech);
    },
  );

  test('a quick tap is thrown away without a notice', () async {
    await cubit.toggle();
    clock = clock.add(const Duration(milliseconds: 300));
    await cubit.toggle();

    expect(transcriber.calls, 0);
    expect(cubit.state.status, VoiceStatus.idle);
    expect(cubit.state.notice, isNull);
  });

  test('empty text from the server means no speech', () async {
    transcriber.reply.complete('');
    await record();

    expect(cubit.state.notice, VoiceNotice.noSpeech);
  });

  test('a server failure gives the failed notice', () async {
    final finishing = (await startTranscribing()).done;
    transcriber.reply.completeError(
      const ChatFailure(ChatFailureKind.rateLimited),
    );
    await finishing;

    expect(cubit.state.notice, VoiceNotice.failed);
    expect(cubit.state.failure?.kind, ChatFailureKind.rateLimited);
  });

  test('cancel while transcribing drops the late text', () async {
    final finishing = (await startTranscribing()).done;
    await cubit.cancel();
    transcriber.reply.complete('too late');
    await finishing;

    expect(cubit.state.text, isNull);
    expect(cubit.state.status, VoiceStatus.idle);
  });

  test('closing mid-transcription never emits (no StateError)', () async {
    final finishing = (await startTranscribing()).done;
    await cubit.close();
    transcriber.reply.complete('after close');

    await expectLater(finishing, completes);
    expect(recorder.disposed, isTrue);
  });
}
