import 'dart:convert';

import 'package:ai_assistant/features/export/data/markdown_pdf.dart';
import 'package:ai_assistant/features/export/data/pdf_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

const _reply = '''
# دليل سريع

فقرة فيها **كلام عريض** و `code`.

1. أول بند
2. تاني بند
   - nested item

| A | B |
|---|---|
| 1 | 2 |

```
print("hi")
```
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PdfFonts fonts;

  setUpAll(() async => fonts = await PdfFonts.load());

  test('every Markdown block becomes a widget', () {
    final widgets = MarkdownPdf(fonts).convert(_reply);
    // heading, paragraph, list, table, code block
    expect(widgets, hasLength(5));
  });

  test('builds a real PDF with Arabic text', () async {
    final bytes = await buildReplyPdf(_reply, fonts);
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('an Arabic paragraph is laid out right to left', () {
    final widgets = MarkdownPdf(fonts).convert('مرحبا بكم في التطبيق');
    expect(_directionOf(widgets.single), pw.TextDirection.rtl);
  });

  test('an English paragraph stays left to right', () {
    final widgets = MarkdownPdf(fonts).convert('Hello and welcome');
    expect(_directionOf(widgets.single), pw.TextDirection.ltr);
  });
}

/// The direction set around the first paragraph inside [widget].
pw.TextDirection? _directionOf(pw.Widget widget) => switch (widget) {
  pw.Directionality(:final textDirection) => textDirection,
  pw.SingleChildWidget(:final child?) => _directionOf(child),
  _ => null,
};
