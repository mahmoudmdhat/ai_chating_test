import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Attached images as files in one folder (IM-4). Hive keeps only the names.
class ImageStore {
  ImageStore(this._dir);

  final Directory _dir;

  /// Unique within this device; the time keeps names in sending order.
  static int _counter = 0;

  Future<String> save(Uint8List bytes) async {
    await _dir.create(recursive: true);
    final name = '${DateTime.now().microsecondsSinceEpoch}-${_counter++}.jpg';
    await File(path(name)).writeAsBytes(bytes, flush: true);
    return name;
  }

  String path(String name) => '${_dir.path}${Platform.pathSeparator}$name';

  /// The image as base64 for the backend, or null if its file is gone.
  Future<String?> readBase64(String name) async {
    final file = File(path(name));
    if (!await file.exists()) return null;
    return base64Encode(await file.readAsBytes());
  }

  /// Deletes every image (CH-8: clearing the chat).
  Future<void> clear() async {
    if (await _dir.exists()) await _dir.delete(recursive: true);
  }
}
