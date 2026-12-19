import 'package:equatable/equatable.dart';

import 'chat_failure.dart';

enum ChatRole { user, model }

enum MessageStatus {
  /// Finished normally (every user message, and complete replies).
  done,

  /// The reply is arriving right now.
  streaming,

  /// The user pressed Stop (or the app closed); [ChatMessage.text] keeps what arrived.
  stopped,

  /// The reply failed; see [ChatMessage.failure].
  error,
}

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.status = MessageStatus.done,
    this.failure,
    this.imagePath,
  });

  factory ChatMessage.user(String text, {DateTime? now}) {
    final time = now ?? DateTime.now();
    return ChatMessage(
      id: _nextId(time),
      role: ChatRole.user,
      text: text,
      createdAt: time,
    );
  }

  /// An empty model message that fills up while the reply streams in.
  factory ChatMessage.streamingReply({DateTime? now}) {
    final time = now ?? DateTime.now();
    return ChatMessage(
      id: _nextId(time),
      role: ChatRole.model,
      text: '',
      createdAt: time,
      status: MessageStatus.streaming,
    );
  }

  final String id;
  final ChatRole role;
  final String text;
  final DateTime createdAt;
  final MessageStatus status;
  final ChatFailure? failure;

  /// Local file of an attached image (phase 03). Only the path is stored, never the bytes.
  final String? imagePath;

  bool get isUser => role == ChatRole.user;

  bool get isStreaming => status == MessageStatus.streaming;

  ChatMessage copyWith({
    String? text,
    MessageStatus? status,
    ChatFailure? failure,
  }) {
    return ChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      createdAt: createdAt,
      status: status ?? this.status,
      failure: failure ?? this.failure,
      imagePath: imagePath,
    );
  }

  @override
  List<Object?> get props => [
    id,
    role,
    text,
    createdAt,
    status,
    failure,
    imagePath,
  ];

  /// A user message and its reply are created in the same microsecond, so a counter keeps ids unique.
  static int _counter = 0;

  static String _nextId(DateTime time) =>
      '${time.microsecondsSinceEpoch}-${_counter++}';
}
