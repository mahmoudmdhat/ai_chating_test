import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

/// How the newest letters of a streaming reply fade in, without breaking Markdown.
///
/// 1. [markFadingTail] puts an invisible marker (a private-use character) in
///    front of each of the last letters. The marker holds an opacity level 1–9.
/// 2. [FadeSyntax] turns "marker + letter" into a `fade` Markdown element.
/// 3. [FadeBuilder] draws that element as the same text, more transparent.
///
/// Markdown syntax characters (`*`, `#`, `-`, digits...) never get a marker,
/// so bold, lists and headings are parsed exactly as without the effect.

const _markerBase = 0xE000; // Unicode private use area: never in real text.
const _levels = 10; //         level 1..9 → opacity 0.1..0.9; 10 = fully visible

/// Adds fade markers to the letters of [visible] that are still appearing.
///
/// [head] is the reveal position (in UTF-16 units, may be past the end); the
/// letter at index `i` has opacity `(head - i) / fadeLength`.
String markFadingTail(
  String visible, {
  required double head,
  required int fadeLength,
}) {
  if (visible.isEmpty || _endsInsideCode(visible)) return visible;

  final firstFading = (head - fadeLength).floor().clamp(0, visible.length);
  final buffer = StringBuffer(visible.substring(0, firstFading));
  var index = firstFading;
  for (final rune in visible.substring(firstFading).runes) {
    final char = String.fromCharCode(rune);
    final level = ((head - index) / fadeLength * _levels).floor();
    if (level < _levels && level >= 0 && _canFade(char)) {
      buffer.writeCharCode(_markerBase + level.clamp(1, _levels - 1));
    }
    buffer.write(char);
    index += char.length;
  }
  return buffer.toString();
}

/// Letters and ordinary punctuation fade; whitespace, digits and anything
/// Markdown might read as syntax stay as they are.
bool _canFade(String char) =>
    char.trim().isNotEmpty && !_markdownChars.contains(char);

const _markdownChars = {
  '*', '_', '`', '~', '#', '>', '[', ']', '(', ')', '!', '|', '\\', //
  '-', '+', '=', ':', '<', '{', '}', '.', //
  '0', '1', '2', '3', '4', '5', '6', '7', '8', '9',
};

/// Inside a code block or inline code Markdown shows characters raw,
/// so markers would appear as boxes: no fade there.
bool _endsInsideCode(String text) {
  final fences = '```'.allMatches(text).length;
  if (fences.isOdd) return true;
  final lastLine = text.substring(text.lastIndexOf('\n') + 1);
  return '`'.allMatches(lastLine).length.isOdd;
}

/// "marker + one character (or emoji surrogate pair)" → `<fade level="n">c</fade>`.
class FadeSyntax extends md.InlineSyntax {
  FadeSyntax()
    : super('([\\uE001-\\uE009])([\\uD800-\\uDBFF][\\uDC00-\\uDFFF]|[^\\n])');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final level = match[1]!.codeUnitAt(0) - _markerBase;
    parser.addNode(
      md.Element.text('fade', match[2]!)..attributes['level'] = '$level',
    );
    return true;
  }
}

/// Draws a `fade` element as text in the parent's style (bold stays bold)
/// with lower opacity. Returning `Text.rich` lets Markdown merge it into the
/// same paragraph, so Arabic letters keep joining.
class FadeBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final level = int.tryParse(element.attributes['level'] ?? '') ?? _levels;
    final style = parentStyle ?? preferredStyle ?? const TextStyle();
    final color = style.color ?? DefaultTextStyle.of(context).style.color;
    return Text.rich(
      TextSpan(
        text: element.textContent,
        style: style.copyWith(
          color: color?.withValues(alpha: color.a * level / _levels),
        ),
      ),
    );
  }
}
