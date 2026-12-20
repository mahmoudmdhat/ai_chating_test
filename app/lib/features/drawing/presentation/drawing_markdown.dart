import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:markdown/markdown.dart' as md;

import '../../../l10n/app_localizations.dart';
import 'drawing_viewer_page.dart';

/// A marker line `=={0}==` (see `splitDrawings`) → a `drawing` block.
class DrawingBlockSyntax extends md.BlockSyntax {
  const DrawingBlockSyntax();

  @override
  RegExp get pattern => RegExp(r'^=={(\d+)}==\s*$');

  @override
  md.Node parse(md.BlockParser parser) {
    final index = pattern.firstMatch(parser.current.content)![1]!;
    parser.advance();
    return md.Element.empty('drawing')..attributes['index'] = index;
  }
}

/// Draws a `drawing` block: the picture, or a placeholder while its code is
/// still arriving.
class DrawingBuilder extends MarkdownElementBuilder {
  DrawingBuilder(this.drawings);

  final List<String?> drawings;

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final index = int.tryParse(element.attributes['index'] ?? '');
    if (index == null || index >= drawings.length) return null;
    final svg = drawings[index];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: svg == null
          ? const DrawingPlaceholder()
          : DrawingCard(key: ValueKey(svg.hashCode), svg: svg),
    );
  }
}

/// Shown while the model is still writing the drawing's code.
class DrawingPlaceholder extends StatelessWidget {
  const DrawingPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            AppLocalizations.of(context).drawing,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// The drawing in the bubble. A tap opens it full screen.
class DrawingCard extends StatelessWidget {
  const DrawingCard({super.key, required this.svg});

  final String svg;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    final picture = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: SvgPicture.string(
          svg,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image_outlined, color: scheme.error),
                const SizedBox(width: 8),
                Flexible(child: Text(l10n.drawingFailed)),
              ],
            ),
          ),
        ),
      ),
    );

    // Fades in and grows a little when the drawing first appears.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.scale(scale: 0.95 + 0.05 * value, child: child),
      ),
      child: Semantics(
        button: true,
        label: l10n.openDrawing,
        child: GestureDetector(
          onTap: () => DrawingViewerPage.open(context, svg),
          child: picture,
        ),
      ),
    );
  }
}
