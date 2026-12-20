import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

/// The picked image above the field, with a ✕ to remove it (IM-1),
/// and an "Extract text" button that reads it on the device (OC-1).
class AttachmentPreview extends StatelessWidget {
  const AttachmentPreview({
    super.key,
    required this.bytes,
    required this.onRemove,
    this.onExtract,
    this.isExtracting = false,
    this.onOpen,
    this.heroTag,
  });

  final Uint8List bytes;
  final VoidCallback onRemove;

  /// Null hides the button (no file path to read).
  final VoidCallback? onExtract;
  final bool isExtracting;

  /// Tap on the image: open it full screen. Null: not tappable.
  final VoidCallback? onOpen;

  /// Same tag as the viewer, so the image flies into place.
  final Object? heroTag;

  static const _size = 72.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final thumbnail = Stack(
      clipBehavior: Clip.none,
      children: [
        _tappable(
          context,
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              cacheWidth: (_size * 3).round(), // don't decode a 1600px image
              errorBuilder: (context, _, _) => Container(
                width: _size,
                height: _size,
                color: scheme.surfaceContainerHighest,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: -8,
          end: -8,
          child: IconButton.filledTonal(
            tooltip: l10n.removeImage,
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHighest,
              foregroundColor: scheme.onSurface,
            ),
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ],
    );

    final preview = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        thumbnail,
        if (onExtract != null) ...[
          const SizedBox(width: 16),
          // Long labels shrink instead of overflowing on narrow screens.
          Flexible(
            child: FilledButton.tonalIcon(
              // Pressing again while reading does nothing.
              onPressed: isExtracting ? null : onExtract,
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: isExtracting
                    ? SizedBox.square(
                        key: const ValueKey('running'),
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onSecondaryContainer,
                        ),
                      )
                    : const Icon(
                        Icons.document_scanner_outlined,
                        key: ValueKey('idle'),
                      ),
              ),
              label: Text(
                isExtracting ? l10n.ocrRunning : l10n.ocrExtract,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ],
    );

    if (reduceMotion) return preview;

    // Fade + grow from 0.9 when it appears.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.scale(scale: 0.9 + 0.1 * value, child: child),
      ),
      child: preview,
    );
  }

  Widget _tappable(BuildContext context, Widget image) {
    final tag = heroTag;
    final child = tag == null ? image : Hero(tag: tag, child: image);
    final open = onOpen;
    if (open == null) return child;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).openImage,
      child: GestureDetector(onTap: open, child: child),
    );
  }
}
