import 'package:pdf/widgets.dart' as pw;

import 'pdf_fonts.dart';

/// The `pdf` package joins Arabic letters and lays out an RTL paragraph, but
/// mixed Arabic + English needs help (found by testing, see plan 05):
///
/// 1. Each script gets its own font, or the other script shows as boxes.
/// 2. In an RTL paragraph, brackets must be mirrored and the neutral pieces
///    between scripts (spaces, brackets, dots) reversed, because the package
///    lays those pieces out left to right.
/// 3. Arabic inside an LTR paragraph goes in as its own RTL piece, or its
///    letters come out in the wrong order.
enum Script { arabic, latin, neutral }

Script scriptOf(int rune) {
  if ((rune >= 0x0600 && rune <= 0x06FF) ||
      (rune >= 0x0750 && rune <= 0x077F) ||
      (rune >= 0x08A0 && rune <= 0x08FF) ||
      (rune >= 0xFB50 && rune <= 0xFDFF) ||
      (rune >= 0xFE70 && rune <= 0xFEFF)) {
    return Script.arabic;
  }
  if ((rune >= 0x41 && rune <= 0x5A) ||
      (rune >= 0x61 && rune <= 0x7A) ||
      (rune >= 0xC0 && rune <= 0x24F)) {
    return Script.latin;
  }
  return Script.neutral;
}

/// Splits [text] into runs: text of one script (with the spaces and signs
/// between its words kept inside), and the neutral text where scripts meet.
List<(Script, String)> splitScripts(String text) {
  final runes = text.runes.toList();
  final runs = <(Script, String)>[];
  var i = 0;
  while (i < runes.length) {
    final script = scriptOf(runes[i]);
    var end = i + 1;
    if (script == Script.neutral) {
      while (end < runes.length && scriptOf(runes[end]) == Script.neutral) {
        end++;
      }
    } else {
      // Extend over neutrals only while the same script follows them.
      for (var j = i + 1; j < runes.length; j++) {
        final next = scriptOf(runes[j]);
        if (next == script) {
          end = j + 1;
        } else if (next != Script.neutral) {
          break;
        }
      }
    }
    runs.add((script, String.fromCharCodes(runes.sublist(i, end))));
    i = end;
  }
  return runs;
}

const _mirrored = {
  '(': ')',
  ')': '(',
  '[': ']',
  ']': '[',
  '{': '}',
  '}': '{',
  '<': '>',
  '>': '<',
  '«': '»',
  '»': '«',
};

/// Swaps opening and closing brackets, as RTL text shows them.
String mirrorBrackets(String text) =>
    text.split('').map((char) => _mirrored[char] ?? char).join();

/// Spans for [text] inside a paragraph of the given direction.
List<pw.InlineSpan> bidiSpans(
  String text, {
  required PdfFonts fonts,
  required bool rtl,
  required double fontSize,
  bool bold = false,
  bool code = false,
}) {
  final arabic = bold ? fonts.arabicBold : fonts.arabic;
  final latin = code ? fonts.mono : (bold ? fonts.latinBold : fonts.latin);
  final arabicStyle = pw.TextStyle(
    font: arabic,
    fontFallback: [latin],
    fontSize: fontSize,
  );
  final latinStyle = pw.TextStyle(
    font: latin,
    fontFallback: [arabic],
    fontSize: fontSize,
  );

  return [
    for (final (script, run) in splitScripts(text))
      switch (script) {
        Script.latin => pw.TextSpan(text: run, style: latinStyle),
        Script.arabic when !rtl => pw.WidgetSpan(
          // Lines the Arabic piece up with the English baseline.
          baseline: -fontSize * 0.3,
          child: pw.Text(
            mirrorBrackets(run),
            textDirection: pw.TextDirection.rtl,
            style: arabicStyle,
          ),
        ),
        Script.arabic => pw.TextSpan(
          text: mirrorBrackets(run),
          style: arabicStyle,
        ),
        Script.neutral when rtl => pw.TextSpan(
          // By code point, so an emoji is not split in half.
          text: String.fromCharCodes(
            mirrorBrackets(run).runes.toList().reversed,
          ),
          style: latinStyle,
        ),
        Script.neutral => pw.TextSpan(text: run, style: latinStyle),
      },
  ];
}
