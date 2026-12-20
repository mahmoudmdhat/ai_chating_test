import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_localizations.dart';
import '../../export/presentation/export_cubit.dart';
import '../domain/chat_message.dart';
import 'cubit/chat_cubit.dart';
import 'cubit/chat_state.dart';
import 'widgets/chat_input.dart';
import 'widgets/empty_chat.dart';
import 'widgets/message_bubble.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  /// Messages created after this moment animate in; saved ones appear at once.
  final _openedAt = DateTime.now();

  /// Ids that already played their entrance, so scrolling back doesn't replay it.
  final _animated = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ChatCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          BlocSelector<ChatCubit, ChatState, bool>(
            selector: (state) => state.messages.isNotEmpty,
            builder: (context, hasMessages) => IconButton(
              tooltip: l10n.clearChat,
              onPressed: hasMessages ? () => _confirmClear(context) : null,
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        ],
      ),
      body: BlocListener<ExportCubit, ExportState>(
        listenWhen: (before, now) => now.failed != before.failed,
        listener: (context, _) => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.exportFailed))),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: BlocBuilder<ChatCubit, ChatState>(
                  builder: (context, state) {
                    if (!state.isLoaded) return const SizedBox.shrink();
                    if (state.messages.isEmpty) {
                      return EmptyChat(
                        onSuggestion: (text) => cubit.send(text),
                      );
                    }
                    return _MessageList(
                      messages: state.messages,
                      shouldAnimate: _shouldAnimate,
                      onRetry: cubit.retry,
                      imagePath: cubit.imagePath,
                    );
                  },
                ),
              ),
              BlocSelector<ChatCubit, ChatState, bool>(
                selector: (state) => state.isStreaming,
                builder: (context, isStreaming) => ChatInput(
                  isStreaming: isStreaming,
                  onSend: (text, image) => cubit.send(
                    text,
                    image: image,
                    imagePrompt: l10n.describeImagePrompt,
                  ),
                  onStop: cubit.stop,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _shouldAnimate(ChatMessage message) =>
      message.createdAt.isAfter(_openedAt) && _animated.add(message.id);

  Future<void> _confirmClear(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ChatCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.clearChat),
        content: Text(l10n.clearChatBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.clear),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await cubit.clear();
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.messages,
    required this.shouldAnimate,
    required this.onRetry,
    required this.imagePath,
  });

  final List<ChatMessage> messages;
  final bool Function(ChatMessage) shouldAnimate;
  final VoidCallback onRetry;
  final String Function(String imageName) imagePath;

  @override
  Widget build(BuildContext context) {
    // reverse: true keeps the list pinned to the newest message while a reply
    // grows (CH-11), with no scroll code. Index 0 is the newest message.
    return ListView.builder(
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[messages.length - 1 - index];
        final isLast = index == 0;
        return BlocSelector<ExportCubit, ExportState, bool>(
          key: ValueKey(message.id),
          selector: (state) => state.busyMessageId == message.id,
          builder: (context, isExporting) => MessageBubble(
            message: message,
            isExporting: isExporting,
            onSavePdf: () => context.read<ExportCubit>().exportPdf(
              messageId: message.id,
              markdown: message.text,
            ),
            animateIn: shouldAnimate(message),
            imagePath: message.imageName == null
                ? null
                : imagePath(message.imageName!),
            onRetry: isLast && message.status == MessageStatus.error
                ? onRetry
                : null,
          ),
        );
      },
    );
  }
}
