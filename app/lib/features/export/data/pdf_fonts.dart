import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

/// Fonts embedded in an exported PDF. A PDF only shows the letters its fonts
/// have, so Arabic needs an Arabic font inside the file (Noto, SIL OFL).
class PdfFonts {
  PdfFonts({
    required this.arabic,
    required this.arabicBold,
    required this.latin,
    required this.latinBold,
  });

  static const _dir = 'assets/fonts';

  /// Reads the bundled fonts. Call once and keep the result.
  static Future<PdfFonts> load([AssetBundle? bundle]) async {
    final assets = bundle ?? rootBundle;
    Future<pw.Font> font(String name) async =>
        pw.Font.ttf(await assets.load('$_dir/$name.ttf'));
    final fonts = await Future.wait([
      font('NotoNaskhArabic-Regular'),
      font('NotoNaskhArabic-Bold'),
      font('NotoSans-Regular'),
      font('NotoSans-Bold'),
    ]);
    return PdfFonts(
      arabic: fonts[0],
      arabicBold: fonts[1],
      latin: fonts[2],
      latinBold: fonts[3],
    );
  }

  final pw.Font arabic;
  final pw.Font arabicBold;
  final pw.Font latin;
  final pw.Font latinBold;

  /// Code: a fixed-width font built into every PDF reader (Latin only).
  final pw.Font mono = pw.Font.courier();
}
