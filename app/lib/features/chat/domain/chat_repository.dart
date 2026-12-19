import 'chat_message.dart';

abstract interface class ChatRepository {
  /// The saved conversation. A reply that was still streaming when the app
  /// closed comes back as [MessageStatus.stopped].
  Future<List<ChatMessage>> loadMessages();

  Future<void> saveMessages(List<ChatMessage> messages);

  Future<void> clear();

  /// The model's reply to [history], piece by piece.
  ///
  /// Errors with a `ChatFailure`. Completing [cancel] closes the connection
  /// (the Stop button); the stream then simply ends.
  Stream<String> streamReply(
    List<ChatMessage> history, {
    required Future<void> cancel,
  });
}
