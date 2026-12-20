import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

/// Small buttons under a finished reply: copy it, or save it as a PDF (EX-1).
class ReplyActions extends StatelessWidget {
  const ReplyActions({
    super.key,
    required this.onCopy,
    required this.onSavePdf,
    this.isExporting = false,
  });

  final VoidCallback onCopy;
  final VoidCallback onSavePdf;

  /// This reply's PDF is being built: the PDF button shows a spinner.
  final bool isExporting;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    // Fades in once, when the reply finishes.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.copy,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: color,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded),
            ),
            IconButton(
              tooltip: l10n.savePdf,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: color,
              onPressed: isExporting ? null : onSavePdf,
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: isExporting
                    ? SizedBox.square(
                        key: const ValueKey('busy'),
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: color,
                        ),
                      )
                    : const Icon(
                        Icons.picture_as_pdf_outlined,
                        key: ValueKey('pdf'),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
