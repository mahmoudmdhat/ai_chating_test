import 'package:equatable/equatable.dart';

import '../../domain/chat_failure.dart';

enum VoiceStatus { idle, recording, transcribing }

/// Why the last recording gave no text. Shown once as a SnackBar.
enum VoiceNotice { micDenied, noSpeech, failed }

class VoiceState extends Equatable {
  const VoiceState({
    this.status = VoiceStatus.idle,
    this.elapsed = Duration.zero,
    this.level = 0,
    this.text,
    this.notice,
    this.failure,
    this.event = 0,
  });

  final VoiceStatus status;

  /// How long the current recording is (VO-4).
  final Duration elapsed;

  /// Loudness 0..1 for the level meter (VO-4).
  final double level;

  /// The transcript to put in the field. Comes with a new [event].
  final String? text;

  /// Why there is no text. Comes with a new [event].
  final VoiceNotice? notice;
  final ChatFailure? failure;

  /// Bumped for each [text] or [notice], so the page reacts exactly once.
  final int event;

  bool get isRecording => status == VoiceStatus.recording;

  bool get isTranscribing => status == VoiceStatus.transcribing;

  bool get isBusy => status != VoiceStatus.idle;

  @override
  List<Object?> get props => [
    status,
    elapsed,
    level,
    text,
    notice,
    failure,
    event,
  ];
}
