import 'dart:typed_data';

import 'chat_message.dart';

abstract interface class ChatRepository {
  /// The saved conversation. A reply that was still streaming when the app
  /// closed comes back as [MessageStatus.stopped].
  Future<List<ChatMessage>> loadMessages();

  Future<void> saveMessages(List<ChatMessage> messages);

  /// Deletes the messages and their images.
  Future<void> clear();

  /// Keeps an attached image as a file; returns its name for [ChatMessage.imageName].
  Future<String> saveImage(Uint8List bytes);

  /// Full path of a saved image, for showing it. The file may be gone.
  String imagePath(String imageName);

  /// The model's reply to [history], piece by piece.
  ///
  /// Errors with a `ChatFailure`. Completing [cancel] closes the connection
  /// (the Stop button); the stream then simply ends.
  Stream<String> streamReply(
    List<ChatMessage> history, {
    required Future<void> cancel,
  });
}
