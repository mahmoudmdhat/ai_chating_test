import 'dart:io';

import 'package:ai_assistant/features/chat/presentation/widgets/streaming_markdown.dart';
import 'package:ai_assistant/features/drawing/data/svg_png.dart';
import 'package:ai_assistant/features/drawing/presentation/drawing_markdown.dart';
import 'package:ai_assistant/features/drawing/presentation/drawing_viewer_page.dart';
import 'package:ai_assistant/features/export/data/markdown_pdf.dart';
import 'package:ai_assistant/features/export/data/pdf_fonts.dart';
import 'package:ai_assistant/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

// Like the model's real reply: width="100%" and Arabic text inside.
const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 100" '
    'width="100%" height="100%">'
    '<rect width="100%" height="100%" fill="#F9F6F0" rx="12"/>'
    '<circle cx="50" cy="50" r="30" fill="#6F4E37"/>'
    '<text x="130" y="58" font-size="24" text-anchor="middle">بُنّ</text>'
    '</svg>';

const _reply = 'Here is a logo:\n\n```svg\n$_svg\n```\n\nA simple logo.';

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

StreamingMarkdown _markdown(String text, {required bool streaming}) =>
    StreamingMarkdown(
      text: text,
      isStreaming: streaming,
      styleSheet: MarkdownStyleSheet(),
    );

void main() {
  testWidgets('a finished reply shows the drawing, not its code', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_markdown(_reply, streaming: false)));
    await tester.pumpAndSettle();

    expect(find.byType(DrawingCard), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.textContaining('<svg', findRichText: true), findsNothing);
    expect(find.textContaining('A simple logo', findRichText: true), findsOne);
  });

  testWidgets('while the code arrives a placeholder shows', (tester) async {
    await tester.pumpWidget(
      _app(_markdown('Here:\n\n```svg\n<svg viewBox="0 0', streaming: true)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(DrawingPlaceholder), findsOneWidget);
    expect(find.text('Drawing…'), findsOneWidget);
    expect(find.textContaining('<svg', findRichText: true), findsNothing);
  });

  testWidgets('a tap opens the drawing full screen', (tester) async {
    await tester.pumpWidget(_app(_markdown(_reply, streaming: false)));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DrawingCard));
    await tester.pumpAndSettle();

    expect(find.byType(DrawingViewerPage), findsOneWidget);
    expect(find.byTooltip('Share as image'), findsOneWidget);
  });

  testWidgets('other code blocks still look like code', (tester) async {
    await tester.pumpWidget(
      _app(_markdown('```dart\nvoid main() {}\n```', streaming: false)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DrawingCard), findsNothing);
    expect(find.textContaining('void main', findRichText: true), findsOne);
  });

  test('the drawing turns into a PNG', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync('png_test');
    addTearDown(() => dir.deleteSync(recursive: true));

    final file = await writeSvgAsPng(_svg, dir, width: 400);
    final bytes = file.readAsBytesSync();
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
  });

  test('in a PDF the drawing is a picture, Arabic text included', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fonts = await PdfFonts.load();
    final png = await svgToPng(_svg, width: 200);
    final widgets = MarkdownPdf(fonts, drawings: {_svg: png}).convert(_reply);

    bool hasImage(pw.Widget w) => switch (w) {
      pw.Image() => true,
      pw.SingleChildWidget(:final child?) => hasImage(child),
      pw.SizedBox(:final child?) => hasImage(child),
      _ => false,
    };
    expect(widgets.where(hasImage), hasLength(1));

    final bytes = await buildReplyPdf(
      _reply,
      fonts,
      drawToPng: (svg) async => png,
    );
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
  });

  test('a drawing that fails to draw stays as code in the PDF', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fonts = await PdfFonts.load();
    final bytes = await buildReplyPdf(
      _reply,
      fonts,
      drawToPng: (svg) async => throw StateError('no'),
    );
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    final widgets = MarkdownPdf(fonts).convert(_reply);
    expect(widgets, hasLength(3)); // text, code block, text
  });
}
