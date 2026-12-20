import 'package:ai_assistant/features/drawing/domain/svg_drawings.dart';
import 'package:flutter_test/flutter_test.dart';

const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
    '<rect width="10" height="10" fill="#fff"/></svg>';

void main() {
  group('sanitizeSvg', () {
    test('keeps a plain drawing as it is', () {
      expect(sanitizeSvg('  $_svg\n'), _svg);
    });

    test('removes scripts, event handlers and outside links', () {
      const dirty =
          '<svg viewBox="0 0 10 10" onload="alert(1)">'
          '<script>steal()</script>'
          '<foreignObject><div>x</div></foreignObject>'
          '<image href="https://example.com/a.png"/>'
          '<use xlink:href="#dot"/></svg>';
      final clean = sanitizeSvg(dirty)!;
      expect(clean, isNot(contains('script')));
      expect(clean, isNot(contains('onload')));
      expect(clean, isNot(contains('foreignObject')));
      expect(clean, isNot(contains('example.com')));
      expect(clean, contains('xlink:href="#dot"')); // same-file link stays
    });

    test('is null for non-SVG, unfinished or huge code', () {
      expect(sanitizeSvg('print("hi")'), isNull);
      expect(sanitizeSvg('<svg viewBox="0 0 1 1">'), isNull);
      expect(sanitizeSvg('<svg>${'x' * maxSvgLength}</svg>'), isNull);
    });
  });

  group('splitDrawings', () {
    test('a finished svg block becomes a marker line', () {
      final result = splitDrawings(
        'Here:\n```svg\n$_svg\n```\nA logo.',
        isStreaming: false,
      );
      expect(result.drawings, [_svg]);
      expect(result.text, 'Here:\n${DrawingText.marker(0)}\nA logo.');
    });

    test('an unfinished svg block shows a placeholder while streaming', () {
      final result = splitDrawings(
        'Here:\n```svg\n<svg viewBox="0 0',
        isStreaming: true,
      );
      expect(result.drawings, [null]);
      expect(result.text, 'Here:\n${DrawingText.marker(0)}');
    });

    test('an svg block with no language counts when it starts with <svg', () {
      final result = splitDrawings('```\n$_svg\n```', isStreaming: false);
      expect(result.drawings, [_svg]);
    });

    test('other code and broken svg stay as code', () {
      const text = '```dart\nvoid main() {}\n```\n```svg\nnot svg\n```';
      final result = splitDrawings(text, isStreaming: false);
      expect(result.drawings, isEmpty);
      expect(result.text, text);
    });

    test('a stopped reply with half a drawing keeps it as code', () {
      const text = '```svg\n<svg viewBox="0 0';
      final result = splitDrawings(text, isStreaming: false);
      expect(result.drawings, isEmpty);
      expect(result.text, text);
    });
  });
}
