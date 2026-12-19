import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/chat_failure.dart';
import '../../domain/voice_recorder.dart';
import 'voice_state.dart';

/// Mic button flow (VO-1 … VO-4):
/// idle → recording (timer + level) → transcribing → idle with text or a notice.
class VoiceCubit extends Cubit<VoiceState> {
  VoiceCubit(this._recorder, this._transcriber, {this.now = DateTime.now})
    : super(const VoiceState());

  final VoiceRecorder _recorder;
  final Transcriber _transcriber;

  /// Clock, so tests can control time.
  final DateTime Function() now;

  /// VO-4: a recording stops by itself after this long.
  static const maxDuration = Duration(seconds: 60);

  /// Shorter recordings are taps, not speech: thrown away quietly.
  static const minDuration = Duration(milliseconds: 700);

  /// A recording that never got louder than this (dBFS) had no voice in it.
  /// Not sent: the model may invent words for silence or a beep.
  static const speechLevel = -45.0;

  DateTime? _startedAt;
  double _peak = -160;
  Timer? _ticker;
  StreamSubscription<double>? _levels;

  /// Bumped by every start/stop/cancel; a late result of an older one is dropped.
  int _session = 0;

  bool _isStale(int session) => isClosed || session != _session;

  /// The mic button: start, or stop and transcribe.
  Future<void> toggle() async {
    switch (state.status) {
      case VoiceStatus.idle:
        await _start();
      case VoiceStatus.recording:
        await _finish();
      case VoiceStatus.transcribing:
        return; // wait for the text
    }
  }

  /// Throws the recording (or the pending transcript) away.
  Future<void> cancel() async {
    if (!state.isBusy) return;
    final wasRecording = state.isRecording;
    _session++;
    _stopTimers();
    if (wasRecording) await _recorder.cancel();
    if (isClosed) return;
    emit(VoiceState(event: state.event));
  }

  Future<void> _start() async {
    final session = ++_session;
    if (!await _recorder.hasPermission()) {
      if (_isStale(session)) return;
      _notice(VoiceNotice.micDenied);
      return;
    }
    if (_isStale(session)) return;

    try {
      await _recorder.start();
    } catch (e) {
      debugPrint('VoiceCubit: could not start recording: $e');
      if (_isStale(session)) return;
      _notice(VoiceNotice.failed);
      return;
    }
    if (_isStale(session)) {
      await _recorder.cancel();
      return;
    }

    _startedAt = now();
    _peak = -160;
    emit(VoiceState(status: VoiceStatus.recording, event: state.event));

    _levels = _recorder.levels().listen((dbfs) {
      if (_isStale(session) || !state.isRecording) return;
      _peak = math.max(_peak, dbfs);
      emit(state._copy(level: _toLevel(dbfs)));
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_isStale(session) || !state.isRecording) return;
      final elapsed = now().difference(_startedAt!);
      if (elapsed >= maxDuration) {
        unawaited(_finish());
      } else {
        emit(state._copy(elapsed: elapsed));
      }
    });
  }

  Future<void> _finish() async {
    if (!state.isRecording) return;
    final session = ++_session;
    final duration = now().difference(_startedAt ?? now());
    final heardVoice = _peak >= speechLevel;
    _stopTimers();

    Uint8List? wav;
    try {
      wav = await _recorder.stop();
    } catch (e) {
      debugPrint('VoiceCubit: could not stop recording: $e');
    }
    if (_isStale(session)) return;

    if (duration < minDuration) {
      emit(VoiceState(event: state.event)); // a tap: nothing to say
      return;
    }
    if (wav == null || wav.isEmpty) return _notice(VoiceNotice.failed);
    if (!heardVoice) return _notice(VoiceNotice.noSpeech);

    emit(VoiceState(status: VoiceStatus.transcribing, event: state.event));
    try {
      final text = (await _transcriber.transcribe(wav)).trim();
      if (_isStale(session)) return;
      if (text.isEmpty) return _notice(VoiceNotice.noSpeech);
      emit(VoiceState(text: text, event: state.event + 1));
    } on ChatFailure catch (failure) {
      if (_isStale(session)) return;
      _notice(VoiceNotice.failed, failure);
    }
  }

  void _notice(VoiceNotice notice, [ChatFailure? failure]) => emit(
    VoiceState(notice: notice, failure: failure, event: state.event + 1),
  );

  /// dBFS (-60 quiet … 0 loud) → 0..1 for the meter.
  static double _toLevel(double dbfs) => ((dbfs + 60) / 60).clamp(0.0, 1.0);

  void _stopTimers() {
    _ticker?.cancel();
    _ticker = null;
    unawaited(_levels?.cancel());
    _levels = null;
  }

  @override
  Future<void> close() async {
    final wasRecording = state.isRecording;
    _session++;
    _stopTimers();
    if (wasRecording) await _recorder.cancel();
    await _recorder.dispose();
    return super.close();
  }
}

extension on VoiceState {
  VoiceState _copy({Duration? elapsed, double? level}) => VoiceState(
    status: status,
    elapsed: elapsed ?? this.elapsed,
    level: level ?? this.level,
    event: event,
  );
}
