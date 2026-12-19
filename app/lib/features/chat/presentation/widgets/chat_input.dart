import 'package:flutter/material.dart';

import '../../../../core/text_direction.dart';
import '../../../../l10n/app_localizations.dart';

/// The text field and one round button: Send, or Stop while a reply is arriving.
class ChatInput extends StatefulWidget {
  const ChatInput({
    super.key,
    required this.isStreaming,
    required this.onSend,
    required this.onStop,
  });

  final bool isStreaming;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.isStreaming) return;
    widget.onSend(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 12),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) {
          final canSend = value.text.trim().isNotEmpty && !widget.isStreaming;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  // L10N-3: the field flips direction with the first letter typed.
                  textDirection: textDirectionOf(value.text),
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: l10n.inputHint),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: widget.isStreaming
                    ? IconButton.filled(
                        key: const ValueKey('stop'),
                        tooltip: l10n.stop,
                        onPressed: widget.onStop,
                        icon: const Icon(Icons.stop_rounded),
                      )
                    : IconButton.filled(
                        key: const ValueKey('send'),
                        tooltip: l10n.send,
                        onPressed: canSend ? _send : null,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
