import 'dart:typed_data';

import 'package:markdown/markdown.dart' as md;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../drawing/data/svg_png.dart';
import '../../drawing/domain/svg_drawings.dart';
import 'bidi_spans.dart';
import 'pdf_fonts.dart';

/// A reply's Markdown as a PDF (EX-1). Parsed with the same `markdown`
/// package that draws the bubble, so the file has the same structure.
Future<Uint8List> buildReplyPdf(
  String markdown,
  PdfFonts fonts, {
  Future<Uint8List> Function(String svg) drawToPng = _drawToPng,
}) async {
  // Drawings (EX-2) go in as pictures. Flutter draws them, because the pdf
  // package's own SVG support can't join Arabic letters in a drawing's text.
  final drawings = <String, Uint8List>{};
  for (final svg in splitDrawings(markdown, isStreaming: false).drawings) {
    if (svg == null || drawings.containsKey(svg)) continue;
    try {
      drawings[svg] = await drawToPng(svg);
    } on Object {
      // Can't draw it: the PDF shows its code instead.
    }
  }
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(
      base: fonts.latin,
      bold: fonts.latinBold,
      fontFallback: [fonts.arabic],
    ),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: _Paper.faint),
        ),
      ),
      build: (_) => MarkdownPdf(fonts, drawings: drawings).convert(markdown),
    ),
  );
  return doc.save();
}

Future<Uint8List> _drawToPng(String svg) => svgToPng(svg, width: 900);

/// The PDF's own colors. A printed page is always white, so it does not
/// follow the app's light/dark theme; every PDF color lives here.
abstract final class _Paper {
  static const faint = PdfColors.grey600;
  static const line = PdfColors.grey400;
  static const codeBorder = PdfColors.grey300;
  static const code = PdfColors.grey100;
  static const header = PdfColors.grey200;
}

/// One piece of inline text with its look.
class _Run {
  const _Run(this.text, {this.bold = false, this.code = false});

  final String text;
  final bool bold;
  final bool code;
}

/// Markdown AST → `pdf` widgets.
class MarkdownPdf {
  MarkdownPdf(this.fonts, {this.drawings = const {}});

  final PdfFonts fonts;

  /// PNG of each drawing, by its cleaned SVG.
  final Map<String, Uint8List> drawings;

  static const _bodySize = 12.0;
  static const _headingSizes = [20.0, 17.0, 15.0, 13.0, 12.0, 12.0];

  List<pw.Widget> convert(String markdown) {
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false, // the PDF wants "&", not "&amp;"
    ).parseLines(withoutEmoji(markdown).split('\n'));
    return [for (final node in nodes) ..._block(node)];
  }

  List<pw.Widget> _block(md.Node node) {
    if (node is md.Text) {
      return [
        _paragraph([_Run(node.text)]),
      ];
    }
    if (node is! md.Element) return const [];

    switch (node.tag) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final level = int.parse(node.tag.substring(1));
        return [
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
            child: _paragraph(
              _inline(node),
              size: _headingSizes[level - 1],
              bold: true,
            ),
          ),
        ];
      case 'p':
        return [_spaced(_paragraph(_inline(node)))];
      case 'ul' || 'ol':
        return [_spaced(_list(node, ordered: node.tag == 'ol'))];
      case 'pre':
        final drawing = _drawing(node.textContent);
        return [_spaced(drawing ?? _codeBlock(node.textContent))];
      case 'blockquote':
        return [_spaced(_quote(node))];
      case 'hr':
        return [pw.Divider(color: _Paper.line)];
      case 'table':
        return [_spaced(_table(node))];
      default:
        return [_spaced(_paragraph(_inline(node)))];
    }
  }

  pw.Widget _spaced(pw.Widget child) =>
      pw.Padding(padding: const pw.EdgeInsets.only(bottom: 8), child: child);

  /// Flattens inline Markdown (bold, code, links…) into runs.
  List<_Run> _inline(md.Node node, {bool bold = false, bool code = false}) {
    if (node is md.Text) return [_Run(node.text, bold: bold, code: code)];
    if (node is! md.Element) return const [];
    switch (node.tag) {
      case 'br':
        return const [_Run('\n')];
      case 'img':
        return [_Run(node.attributes['alt'] ?? '', bold: bold)];
      case 'code':
        return [_Run(node.textContent, bold: bold, code: true)];
    }
    final isBold = bold || node.tag == 'strong' || node.tag == 'b';
    return [
      for (final child in node.children ?? const <md.Node>[])
        ..._inline(child, bold: isBold, code: code),
    ];
  }

  /// A paragraph that reads the right way: its direction comes from its
  /// first Arabic or Latin letter, like a chat bubble.
  pw.Widget _paragraph(
    List<_Run> runs, {
    double size = _bodySize,
    bool bold = false,
  }) {
    final text = runs.map((run) => run.text).join();
    final rtl = isRtl(text);
    final direction = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
    return pw.Directionality(
      textDirection: direction,
      // A short paragraph shrinks to its text; pdf would park it on the
      // left even in Arabic, so pin it to its start side.
      child: pw.Align(
        alignment: rtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        child: pw.RichText(
          textDirection: direction,
          // pdf aligns left by default; short Arabic lines must hug the right.
          textAlign: rtl ? pw.TextAlign.right : pw.TextAlign.left,
          text: pw.TextSpan(
            style: pw.TextStyle(fontSize: size, lineSpacing: 3),
            children: [
              for (final run in runs)
                ...bidiSpans(
                  run.text,
                  fonts: fonts,
                  rtl: rtl,
                  fontSize: size,
                  bold: bold || run.bold,
                  code: run.code,
                ),
            ],
          ),
        ),
      ),
    );
  }

  pw.Widget _list(md.Element list, {required bool ordered, int depth = 0}) {
    final items = (list.children ?? const <md.Node>[])
        .whereType<md.Element>()
        .where((e) => e.tag == 'li')
        .toList();
    final start = int.tryParse(list.attributes['start'] ?? '') ?? 1;
    final rtl = isRtl(list.textContent);
    return pw.Directionality(
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          for (final (index, item) in items.indexed)
            pw.Padding(
              padding: pw.EdgeInsetsDirectional.only(
                start: depth * 14.0,
                bottom: 3,
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 18,
                    child: pw.Text(
                      ordered ? '${start + index}.' : '•',
                      style: pw.TextStyle(
                        font: fonts.latin,
                        fontSize: _bodySize,
                      ),
                    ),
                  ),
                  pw.Expanded(child: _listItem(item, depth)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// A list item holds inline text (a tight list) or blocks (a loose list).
  pw.Widget _listItem(md.Element item, int depth) {
    final children = item.children ?? const <md.Node>[];
    final inline = <md.Node>[];
    final blocks = <pw.Widget>[];
    void flushInline() {
      if (inline.isEmpty) return;
      blocks.add(_paragraph([for (final n in inline) ..._inline(n)]));
      inline.clear();
    }

    for (final child in children) {
      if (child is md.Element && (child.tag == 'ul' || child.tag == 'ol')) {
        flushInline();
        blocks.add(_list(child, ordered: child.tag == 'ol', depth: depth + 1));
      } else if (child is md.Element && child.tag == 'p') {
        flushInline();
        blocks.add(_paragraph(_inline(child)));
      } else {
        inline.add(child);
      }
    }
    flushInline();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: blocks,
    );
  }

  /// An SVG drawing (EX-2) as a picture, or null to show it as code.
  pw.Widget? _drawing(String code) {
    final svg = sanitizeSvg(code);
    final png = svg == null ? null : drawings[svg];
    if (png == null) return null;
    return pw.Center(
      child: pw.SizedBox(
        height: 260,
        child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
      ),
    );
  }

  pw.Widget _codeBlock(String code) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      color: _Paper.code,
      border: pw.Border.all(color: _Paper.codeBorder),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: pw.Directionality(
      textDirection: pw.TextDirection.ltr, // code always reads left to right
      child: pw.Text(
        code.trimRight(),
        style: pw.TextStyle(
          font: fonts.mono,
          fontFallback: [fonts.latin, fonts.arabic],
          fontSize: 10,
        ),
      ),
    ),
  );

  pw.Widget _quote(md.Element quote) {
    final rtl = isRtl(quote.textContent);
    return pw.Directionality(
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      child: pw.Container(
        padding: const pw.EdgeInsetsDirectional.only(start: 10),
        // The bar sits on the start side: right in Arabic, left in English.
        decoration: pw.BoxDecoration(
          border: rtl
              ? const pw.Border(
                  right: pw.BorderSide(color: _Paper.line, width: 3),
                )
              : const pw.Border(
                  left: pw.BorderSide(color: _Paper.line, width: 3),
                ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (final child in quote.children ?? const <md.Node>[])
              ..._block(child),
          ],
        ),
      ),
    );
  }

  pw.Widget _table(md.Element table) {
    final rows = <List<(md.Element, bool)>>[];
    void collect(md.Node node) {
      if (node is! md.Element) return;
      if (node.tag == 'tr') {
        rows.add([
          for (final cell
              in (node.children ?? const <md.Node>[]).whereType<md.Element>())
            (cell, cell.tag == 'th'),
        ]);
        return;
      }
      node.children?.forEach(collect);
    }

    collect(table);
    final rtl = isRtl(table.textContent);
    return pw.Directionality(
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      child: pw.Table(
        border: pw.TableBorder.all(color: _Paper.line, width: 0.5),
        children: [
          for (final row in rows)
            pw.TableRow(
              decoration: row.any((cell) => cell.$2)
                  ? const pw.BoxDecoration(color: _Paper.header)
                  : null,
              children: [
                for (final (cell, header) in row)
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: _paragraph(_inline(cell), size: 11, bold: header),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// RTL when the first Arabic or Latin letter is Arabic.
bool isRtl(String text) {
  for (final rune in text.runes) {
    switch (scriptOf(rune)) {
      case Script.arabic:
        return true;
      case Script.latin:
        return false;
      case Script.neutral:
        continue;
    }
  }
  return false;
}

/// Emoji (and the space after one) removed: the embedded fonts have none,
/// so a PDF reader would show an empty box instead.
String withoutEmoji(String text) => text.replaceAll(_emoji, '');

final _emoji = RegExp(
  r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}'
  r'\u{E0020}-\u{E007F}\u{FE0F}\u{200D}]+ ?',
  unicode: true,
);
