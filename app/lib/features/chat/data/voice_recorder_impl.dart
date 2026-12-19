import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../domain/voice_recorder.dart';

/// [VoiceRecorder] on top of the `record` package. Records to a temp file
/// and deletes it as soon as the bytes are read.
class VoiceRecorderImpl implements VoiceRecorder {
  final _recorder = AudioRecorder();
  String? _path;

  /// 16 kHz mono WAV: every platform records it and Gemini reads it.
  /// About 32 KB a second, so a minute is under 2 MB.
  static const _config = RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: 16000,
    numChannels: 1,
  );

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start() async {
    final dir = await getTemporaryDirectory();
    final path = _path =
        '${dir.path}/voice-${DateTime.now().microsecondsSinceEpoch}.wav';
    await _recorder.start(_config, path: path);
  }

  @override
  Stream<double> levels() => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((amplitude) => amplitude.current);

  @override
  Future<Uint8List?> stop() async {
    final path = await _recorder.stop() ?? _path;
    _path = null;
    if (path == null) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    await file.delete();
    return bytes;
  }

  @override
  Future<void> cancel() async {
    await _recorder.cancel(); // also deletes the file
    _path = null;
  }

  @override
  Future<void> dispose() => _recorder.dispose();
}
