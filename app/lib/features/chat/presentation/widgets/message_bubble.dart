import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../../../core/text_direction.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/chat_message.dart';
import '../image_viewer_page.dart';
import 'failure_text.dart';
import 'reply_actions.dart';
import 'streaming_markdown.dart';
import 'typing_dots.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.animateIn,
    this.onRetry,
    this.imagePath,
    this.onSavePdf,
    this.isExporting = false,
  });

  final ChatMessage message;

  /// Saves a finished reply as a PDF. Null hides the reply's action row.
  final VoidCallback? onSavePdf;

  /// This reply's PDF is being built.
  final bool isExporting;

  /// Full path of [ChatMessage.imageName], if the message has an image.
  final String? imagePath;

  /// Fade + slide in. Only for messages that are new while the page is open.
  final bool animateIn;

  /// Shown under a failed reply when it is the last message.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final bubble = _Bubble(
      message: message,
      onRetry: onRetry,
      imagePath: imagePath,
      onSavePdf: onSavePdf,
      isExporting: isExporting,
    );
    if (!animateIn || MediaQuery.disableAnimationsOf(context)) return bubble;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
      child: bubble,
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    this.onRetry,
    this.imagePath,
    this.onSavePdf,
    this.isExporting = false,
  });

  final ChatMessage message;
  final VoidCallback? onRetry;
  final String? imagePath;
  final VoidCallback? onSavePdf;
  final bool isExporting;

  /// Copy and PDF buttons, only under a reply that finished normally.
  bool get _showActions =>
      onSavePdf != null &&
      !message.isUser &&
      message.status == MessageStatus.done &&
      message.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    final isError = message.status == MessageStatus.error;

    final background = isUser
        ? scheme.primaryContainer
        : isError
        ? scheme.errorContainer
        : scheme.surfaceContainerHigh;
    final foreground = isUser
        ? scheme.onPrimaryContainer
        : isError
        ? scheme.onErrorContainer
        : scheme.onSurface;

    final bubble = Align(
      // "end" is the right side in English and the left side in Arabic.
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Material(
            color: background,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(18),
              topEnd: const Radius.circular(18),
              bottomStart: Radius.circular(isUser ? 18 : 4),
              bottomEnd: Radius.circular(isUser ? 4 : 18),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onLongPress: message.text.isEmpty ? null : () => _copy(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                // While a reply types out, each new line would make the
                // bubble (and the list pinned to the bottom) jump a full line.
                // AnimatedSize grows it smoothly and reveals the new line.
                child: AnimatedSize(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  alignment: AlignmentDirectional.topStart,
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: foreground),
                    child: _content(context, foreground),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // The bubble always stays the Column's first child, so the typing state
    // survives when the actions appear under it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        bubble,
        if (_showActions)
          ReplyActions(
            onCopy: () => _copy(context),
            onSavePdf: onSavePdf!,
            isExporting: isExporting,
          ),
      ],
    );
  }

  Widget _content(BuildContext context, Color foreground) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    if (message.isStreaming && message.text.isEmpty) return const TypingDots();

    if (message.status == MessageStatus.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 18, color: foreground),
              const SizedBox(width: 8),
              Flexible(child: Text(message.failure.text(l10n))),
            ],
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(l10n.retry),
            ),
          ],
        ],
      );
    }

    if (message.isUser && imagePath != null) {
      return _imageMessage(context, imagePath!, foreground);
    }

    final direction = textDirectionOf(message.text);
    final body = message.isUser
        ? Text(
            message.text,
            textDirection: direction,
            style: theme.textTheme.bodyLarge?.copyWith(color: foreground),
          )
        : Directionality(
            textDirection: direction ?? Directionality.of(context),
            // Types itself out letter by letter, new letters fading in.
            child: StreamingMarkdown(
              text: message.text,
              isStreaming: message.isStreaming,
              styleSheet: _markdownStyle(theme, foreground),
            ),
          );

    if (message.status != MessageStatus.stopped) return body;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.text.isNotEmpty) ...[body, const SizedBox(height: 6)],
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.stop_circle_outlined,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              l10n.replyStopped,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// IM-4: the image, and under it the user's text (not the automatic question).
  Widget _imageMessage(BuildContext context, String path, Color foreground) {
    final theme = Theme.of(context);
    final heroTag = 'image-${message.id}';
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240, maxHeight: 320),
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: 720, // 240 logical px at 3x
          // IM-4: the file can be gone (deleted, restored backup).
          errorBuilder: (context, _, _) => Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image_outlined, color: foreground),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(AppLocalizations.of(context).imageUnavailable),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => ImageViewerPage.open(context, path, heroTag),
          child: Hero(tag: heroTag, child: image),
        ),
        if (!message.textIsAutomatic && message.text.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            message.text,
            textDirection: textDirectionOf(message.text),
            style: theme.textTheme.bodyLarge?.copyWith(color: foreground),
          ),
        ],
      ],
    );
  }

  MarkdownStyleSheet _markdownStyle(ThemeData theme, Color foreground) {
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    return MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: text.bodyLarge?.copyWith(color: foreground),
      listBullet: text.bodyLarge?.copyWith(color: foreground),
      h1: text.titleLarge?.copyWith(color: foreground),
      h2: text.titleMedium?.copyWith(color: foreground),
      h3: text.titleSmall?.copyWith(color: foreground),
      code: text.bodyMedium?.copyWith(
        fontFamily: 'monospace',
        color: scheme.onSurface,
        backgroundColor: scheme.surfaceContainerHighest,
      ),
      codeblockDecoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      blockquoteDecoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).messageCopied;
    await Clipboard.setData(ClipboardData(text: message.text));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copied)));
  }
}
