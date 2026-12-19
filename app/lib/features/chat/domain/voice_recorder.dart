import 'dart:typed_data';

/// Records the microphone (VO-1). Tests swap in a fake.
abstract interface class VoiceRecorder {
  /// Asks for the microphone the first time; false if it was refused (VO-3).
  Future<bool> hasPermission();

  /// Starts recording WAV, 16 kHz mono.
  Future<void> start();

  /// Loudness while recording, in dBFS: about -60 (quiet) to 0 (loudest).
  Stream<double> levels();

  /// Stops and returns the recording, or null if nothing was recorded.
  Future<Uint8List?> stop();

  /// Stops and throws the recording away.
  Future<void> cancel();

  Future<void> dispose();
}

/// Turns a recording into text (BE-11). Throws a `ChatFailure`.
abstract interface class Transcriber {
  /// Empty text means the recording had no speech.
  Future<String> transcribe(Uint8List wav);
}
