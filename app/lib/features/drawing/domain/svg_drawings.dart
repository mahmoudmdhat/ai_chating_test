// EX-2 without an image model: the text model draws by writing SVG code in a
// fenced block, and the app shows it as a picture.

/// Largest SVG we draw. Bigger blocks stay as code.
const maxSvgLength = 200 * 1024;

final _script = RegExp(r'<script[\s\S]*?</script\s*>', caseSensitive: false);
final _foreign = RegExp(
  r'<foreignObject[\s\S]*?</foreignObject\s*>',
  caseSensitive: false,
);
final _handlers = RegExp(
  r'''\son[a-z]+\s*=\s*("[^"]*"|'[^']*')''',
  caseSensitive: false,
);
// Links to anything but an id in the same drawing (#grad1).
final _outsideLinks = RegExp(
  r'''\s(xlink:)?href\s*=\s*("(?!#)[^"]*"|'(?!#)[^']*')''',
  caseSensitive: false,
);

/// The SVG without scripts, event handlers or links to other files, or null
/// when it is not an SVG or is too big to draw.
String? sanitizeSvg(String code) {
  final svg = code.trim();
  if (svg.length > maxSvgLength) return null;
  if (!svg.toLowerCase().startsWith('<svg') &&
      !svg.toLowerCase().startsWith('<?xml')) {
    return null;
  }
  if (!svg.toLowerCase().contains('</svg>')) return null;
  return svg
      .replaceAll(_script, '')
      .replaceAll(_foreign, '')
      .replaceAll(_handlers, '')
      .replaceAll(_outsideLinks, '');
}

/// A reply with each drawing swapped for a one-line marker (`=={0}==`).
class DrawingText {
  const DrawingText(this.text, this.drawings);

  /// The Markdown to show: short, so typing it out stays quick.
  final String text;

  /// One entry per marker: the cleaned SVG, or null while it is still
  /// arriving.
  final List<String?> drawings;

  static String marker(int index) => '\n\n=={$index}==\n\n';
}

final _closedBlock = RegExp(
  r'```[ \t]*(svg|xml|html)?[ \t]*\r?\n([\s\S]*?)```',
  caseSensitive: false,
);

/// Finds the drawings in [text]. A closed block becomes a drawing when its
/// code is a usable SVG (else it stays as code). While [isStreaming], an
/// unfinished SVG block at the end becomes a "drawing…" placeholder.
DrawingText splitDrawings(String text, {required bool isStreaming}) {
  final drawings = <String?>[];
  var out = text.replaceAllMapped(_closedBlock, (match) {
    final svg = sanitizeSvg(match[2]!);
    if (svg == null) return match[0]!;
    drawings.add(svg);
    return DrawingText.marker(drawings.length - 1);
  });

  if (isStreaming) {
    final open = out.lastIndexOf('```');
    if (open != -1 && '```'.allMatches(out).length.isOdd) {
      final rest = out.substring(open + 3);
      final firstLine = rest.split('\n').first.trim().toLowerCase();
      final body = rest.contains('\n')
          ? rest.substring(rest.indexOf('\n') + 1).trimLeft().toLowerCase()
          : '';
      final isSvg =
          firstLine == 'svg' ||
          (firstLine.isEmpty || firstLine == 'xml' || firstLine == 'html') &&
              (body.startsWith('<svg') || body.startsWith('<?xml'));
      if (isSvg) {
        drawings.add(null);
        out = out.substring(0, open) + DrawingText.marker(drawings.length - 1);
      }
    }
  }
  return DrawingText(out, drawings);
}
