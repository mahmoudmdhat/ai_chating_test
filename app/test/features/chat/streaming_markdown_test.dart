import 'package:ai_assistant/features/chat/presentation/widgets/fade_tail.dart';
import 'package:ai_assistant/features/chat/presentation/widgets/streaming_markdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';

/// Removes fade markers, so tests can compare plain text.
String _strip(String text) =>
    String.fromCharCodes(text.runes.where((r) => r < 0xE000 || r > 0xE009));

int _markers(String text) =>
    text.runes.where((r) => r >= 0xE001 && r <= 0xE009).length;

String _visibleText(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((w) => w.text.toPlainText())
    .join();

void main() {
  group('markFadingTail', () {
    test('only the last letters get a marker; the text is unchanged', () {
      const text = 'Hello world, how are you';
      final marked = markFadingTail(
        text,
        head: text.length.toDouble(),
        fadeLength: 5,
      );
      expect(_strip(marked), text);
      expect(_markers(marked), inInclusiveRange(1, 5));
      expect(marked.startsWith('Hello world'), isTrue); // old part untouched
    });

    test('Markdown syntax and digits never get a marker', () {
      const text = '1. **ab**';
      final marked = markFadingTail(text, head: 9, fadeLength: 20);
      expect(_strip(marked), text);
      expect(marked.contains('1. **'), isTrue);
      expect(marked.endsWith('**'), isTrue);
    });

    test('no markers inside an open code block', () {
      const text = '```dart\nvoid main';
      expect(markFadingTail(text, head: 20, fadeLength: 10), text);
    });

    test('an emoji keeps both halves together', () {
      const text = 'Hi 😀';
      final marked = markFadingTail(text, head: 5, fadeLength: 10);
      expect(_strip(marked), text);
    });
  });

  group('StreamingMarkdown', () {
    Widget wrap(String text, {required bool streaming}) => MaterialApp(
      home: Scaffold(
        body: StreamingMarkdown(
          text: text,
          isStreaming: streaming,
          styleSheet: MarkdownStyleSheet(),
        ),
      ),
    );

    testWidgets('a finished reply shows at once', (tester) async {
      await tester.pumpWidget(wrap('Hello **world**', streaming: false));
      expect(_visibleText(tester), 'Hello world');
    });

    testWidgets('a streaming reply types itself out, then shows all', (
      tester,
    ) async {
      const text = 'Cats are graceful and independent animals.';
      await tester.pumpWidget(wrap(text, streaming: true));
      await tester.pump(const Duration(milliseconds: 200));
      final early = _visibleText(tester);
      expect(early.length, lessThan(text.length)); // still typing
      expect(early, endsWith('▍')); // cursor while streaming

      await tester.pumpWidget(wrap(text, streaming: false));
      await tester.pumpAndSettle();
      expect(_visibleText(tester), text);
    });

    testWidgets('bold stays bold while fading', (tester) async {
      await tester.pumpWidget(wrap('Some **bold words**', streaming: true));
      await tester.pump(const Duration(milliseconds: 700));
      final spans = <TextSpan>[];
      for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
        w.text.visitChildren((span) {
          if (span is TextSpan && (span.text ?? '').trim().isNotEmpty) {
            spans.add(span);
          }
          return true;
        });
      }
      final bold = spans.where((s) => s.text!.contains(RegExp('[a-z]')));
      expect(bold.any((s) => s.style?.fontWeight == FontWeight.bold), isTrue);
      expect(_visibleText(tester), isNot(contains('**')));
    });

    testWidgets('reduced motion shows the text at once', (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: wrap('No animation here', streaming: true),
        ),
      );
      expect(_visibleText(tester), 'No animation here ▍');
    });
  });
}
