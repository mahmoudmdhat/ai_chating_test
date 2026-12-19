import 'package:equatable/equatable.dart';

import '../../domain/chat_message.dart';

class ChatState extends Equatable {
  const ChatState({this.messages = const [], this.isLoaded = false});

  /// Oldest first.
  final List<ChatMessage> messages;

  /// False until the saved conversation has been read.
  final bool isLoaded;

  /// A reply is arriving: Send turns into Stop and new messages wait.
  bool get isStreaming => messages.any((m) => m.isStreaming);

  ChatState copyWith({List<ChatMessage>? messages, bool? isLoaded}) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }

  @override
  List<Object?> get props => [messages, isLoaded];
}
