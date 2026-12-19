import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/chat_failure.dart';
import '../../domain/chat_message.dart';
import '../../domain/chat_repository.dart';
import 'chat_state.dart';

class ChatCubit extends Cubit<ChatState> {
  ChatCubit(this._repository) : super(const ChatState());

  final ChatRepository _repository;

  /// Completing it closes the HTTP connection (Stop).
  Completer<void>? _cancel;
  StreamSubscription<String>? _reply;

  /// Bumped by every new reply, Stop, clear and close; events for an older reply are dropped.
  int _request = 0;

  bool _isStale(int request) => isClosed || request != _request;

  Future<void> load() async {
    final messages = await _repository.loadMessages();
    if (isClosed) return;
    emit(state.copyWith(messages: messages, isLoaded: true));
  }

  /// CH-1: empty text is ignored. CH-5: nothing is sent while a reply is arriving.
  ///
  /// [image] (IM-1) is saved as a file first. An image without text is sent
  /// with [imagePrompt] ("Describe this image.") as its question (IM-3).
  Future<void> send(
    String text, {
    Uint8List? image,
    String imagePrompt = '',
  }) async {
    final trimmed = text.trim();
    if ((trimmed.isEmpty && image == null) || state.isStreaming) return;

    String? imageName;
    if (image != null) {
      try {
        imageName = await _repository.saveImage(image);
      } catch (e, stack) {
        debugPrint('ChatCubit: could not save the image: $e\n$stack');
        if (trimmed.isEmpty) return; // nothing left to send
      }
      if (isClosed || state.isStreaming) return;
    }

    final automatic = trimmed.isEmpty;
    final message = ChatMessage.user(
      automatic ? imagePrompt : trimmed,
      imageName: imageName,
      textIsAutomatic: automatic,
    );
    final reply = ChatMessage.streamingReply();
    emit(state.copyWith(messages: [...state.messages, message, reply]));
    _startReply(reply.id);
    await _save();
  }

  /// CH-4: replaces the failed reply at the end with a new one.
  Future<void> retry() async {
    final last = state.messages.lastOrNull;
    if (state.isStreaming ||
        last == null ||
        last.status != MessageStatus.error) {
      return;
    }

    final reply = ChatMessage.streamingReply();
    emit(
      state.copyWith(
        messages: [
          ...state.messages.sublist(0, state.messages.length - 1),
          reply,
        ],
      ),
    );
    _startReply(reply.id);
    await _save();
  }

  /// CH-3: stops at once and keeps the text that already arrived.
  Future<void> stop() async {
    final streaming = state.messages.where((m) => m.isStreaming).lastOrNull;
    if (streaming == null) return;

    _cancelReply();
    _replace(streaming.id, (m) => m.copyWith(status: MessageStatus.stopped));
    await _save();
  }

  /// Full path of a saved image, for the bubble.
  String imagePath(String imageName) => _repository.imagePath(imageName);

  /// CH-8 (and the images, IM-4).
  Future<void> clear() async {
    _cancelReply();
    emit(state.copyWith(messages: const []));
    await _repository.clear();
  }

  void _startReply(String replyId) {
    final request = ++_request;
    final cancel = _cancel = Completer<void>();

    _reply = _repository
        .streamReply(state.messages, cancel: cancel.future)
        .listen(
          (delta) {
            if (_isStale(request)) return;
            _replace(replyId, (m) => m.copyWith(text: m.text + delta));
          },
          onError: (Object error) {
            if (_isStale(request)) return;
            final failure = error is ChatFailure
                ? error
                : ChatFailure(ChatFailureKind.server, '$error');
            _finish(
              replyId,
              (m) => m.copyWith(status: MessageStatus.error, failure: failure),
            );
          },
          onDone: () {
            if (_isStale(request)) return;
            _finish(replyId, (m) => m.copyWith(status: MessageStatus.done));
          },
          cancelOnError: true,
        );
  }

  void _finish(String id, ChatMessage Function(ChatMessage) update) {
    _reply = null;
    _cancel = null;
    _replace(id, update);
    unawaited(_save());
  }

  /// Drops the running reply (if any) without waiting for it to wind down.
  void _cancelReply() {
    _request++;
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    unawaited(_reply?.cancel());
    _reply = null;
    _cancel = null;
  }

  void _replace(String id, ChatMessage Function(ChatMessage) update) {
    if (isClosed) return;
    emit(
      state.copyWith(
        messages: [for (final m in state.messages) m.id == id ? update(m) : m],
      ),
    );
  }

  Future<void> _save() async {
    try {
      await _repository.saveMessages(state.messages);
    } catch (e, stack) {
      // Saving is best effort: the chat keeps working in memory.
      debugPrint('ChatCubit: could not save messages: $e\n$stack');
    }
  }

  @override
  Future<void> close() {
    _cancelReply(); // closes the connection if the page goes away mid-reply
    return super.close();
  }
}
