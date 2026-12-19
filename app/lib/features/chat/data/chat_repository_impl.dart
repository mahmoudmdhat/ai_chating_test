import 'dart:typed_data';

import '../domain/chat_message.dart';
import '../domain/chat_repository.dart';
import 'chat_local_data_source.dart';
import 'chat_remote_data_source.dart';
import 'image_store.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    required this._remote,
    required this._local,
    required this._images,
  });

  final ChatRemoteDataSource _remote;
  final ChatLocalDataSource _local;
  final ImageStore _images;

  @override
  Future<List<ChatMessage>> loadMessages() async => _local.load();

  @override
  Future<void> saveMessages(List<ChatMessage> messages) =>
      _local.save(messages);

  @override
  Future<void> clear() async {
    await _local.clear();
    await _images.clear();
  }

  @override
  Future<String> saveImage(Uint8List bytes) => _images.save(bytes);

  @override
  String imagePath(String imageName) => _images.path(imageName);

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    required Future<void> cancel,
  }) async* {
    // IM-5: old images are read from their files again for every request.
    final recent = history.length > ChatRemoteDataSource.maxHistory
        ? history.sublist(history.length - ChatRemoteDataSource.maxHistory)
        : history;
    final images = <String, String>{};
    for (final m in recent) {
      final name = m.imageName;
      if (name == null) continue;
      final base64 = await _images.readBase64(name);
      if (base64 != null) images[name] = base64;
    }

    yield* _remote.streamReply(history, images: images, cancel: cancel);
  }
}
