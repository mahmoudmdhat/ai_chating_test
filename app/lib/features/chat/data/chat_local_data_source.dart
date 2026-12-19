import 'package:hive_ce/hive.dart';

import '../domain/chat_failure.dart';
import '../domain/chat_message.dart';

/// Keeps the one conversation in a Hive box as plain maps (no adapters, no codegen).
class ChatLocalDataSource {
  ChatLocalDataSource(this._box);

  static const boxName = 'chat';
  static const _messagesKey = 'messages';

  final Box<dynamic> _box;

  List<ChatMessage> load() {
    final raw = _box.get(_messagesKey);
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) ?_fromMap(item),
    ];
  }

  Future<void> save(List<ChatMessage> messages) =>
      _box.put(_messagesKey, [for (final m in messages) _toMap(m)]);

  Future<void> clear() => _box.delete(_messagesKey);

  static Map<String, Object?> _toMap(ChatMessage m) => {
    'id': m.id,
    'role': m.role.name,
    'text': m.text,
    'createdAt': m.createdAt.millisecondsSinceEpoch,
    'status': m.status.name,
    'failure': m.failure?.kind.name,
    'imageName': m.imageName,
    'autoText': m.textIsAutomatic,
  };

  /// Null for a broken entry, so one bad row never loses the whole chat.
  static ChatMessage? _fromMap(Map<dynamic, dynamic> map) {
    final id = map['id'];
    final role = _byName(ChatRole.values, map['role']);
    final createdAt = map['createdAt'];
    if (id is! String || role == null || createdAt is! int) return null;

    var status =
        _byName(MessageStatus.values, map['status']) ?? MessageStatus.done;
    // The app closed while this reply was streaming: keep what arrived as "stopped".
    if (status == MessageStatus.streaming) status = MessageStatus.stopped;

    final failureKind = _byName(ChatFailureKind.values, map['failure']);
    return ChatMessage(
      id: id,
      role: role,
      text: map['text'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
      status: status,
      failure: failureKind == null ? null : ChatFailure(failureKind),
      imageName: map['imageName'] as String?,
      textIsAutomatic: map['autoText'] == true,
    );
  }

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
