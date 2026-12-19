import '../domain/chat_message.dart';
import '../domain/chat_repository.dart';
import 'chat_local_data_source.dart';
import 'chat_remote_data_source.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({required this._remote, required this._local});

  final ChatRemoteDataSource _remote;
  final ChatLocalDataSource _local;

  @override
  Future<List<ChatMessage>> loadMessages() async => _local.load();

  @override
  Future<void> saveMessages(List<ChatMessage> messages) =>
      _local.save(messages);

  @override
  Future<void> clear() => _local.clear();

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    required Future<void> cancel,
  }) => _remote.streamReply(history, cancel: cancel);
}
