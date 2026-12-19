import 'package:flutter/widgets.dart';

/// The direction of [text], taken from its first "strong" letter:
/// Arabic → RTL, Latin → LTR. Returns null when there is none (only digits,
/// spaces, emoji or symbols), so the caller keeps the app's direction.
///
/// This lets an Arabic reply and an English reply sit in the same chat, each
/// reading the right way, whatever the app's language is.
TextDirection? textDirectionOf(String text) {
  for (final rune in text.runes) {
    if (_isArabicScript(rune)) return TextDirection.rtl;
    if (_isLatinLetter(rune)) return TextDirection.ltr;
  }
  return null;
}

bool _isArabicScript(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) || // Arabic
    (rune >= 0x0750 && rune <= 0x077F) || // Arabic Supplement
    (rune >= 0x08A0 && rune <= 0x08FF) || // Arabic Extended-A
    (rune >= 0xFB50 && rune <= 0xFDFF) || // Presentation Forms-A
    (rune >= 0xFE70 && rune <= 0xFEFF); //   Presentation Forms-B

bool _isLatinLetter(int rune) =>
    (rune >= 0x41 && rune <= 0x5A) || // A-Z
    (rune >= 0x61 && rune <= 0x7A) || // a-z
    (rune >= 0xC0 && rune <= 0x24F); //  Latin-1 letters and Latin Extended
