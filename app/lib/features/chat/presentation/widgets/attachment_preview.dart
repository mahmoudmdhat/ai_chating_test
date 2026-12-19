import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

/// The picked image above the field, with a ✕ to remove it (IM-1).
class AttachmentPreview extends StatelessWidget {
  const AttachmentPreview({
    super.key,
    required this.bytes,
    required this.onRemove,
  });

  final Uint8List bytes;
  final VoidCallback onRemove;

  static const _size = 72.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final preview = Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: _size,
            height: _size,
            fit: BoxFit.cover,
            cacheWidth: (_size * 3).round(), // don't decode a 1600px image
          ),
        ),
        PositionedDirectional(
          top: -8,
          end: -8,
          child: IconButton.filledTonal(
            tooltip: AppLocalizations.of(context).removeImage,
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
}
