import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/reply_exporter.dart';
import 'markdown_pdf.dart';
import 'pdf_fonts.dart';

/// Builds the PDF on the device (no network) and hands it to the share sheet.
class PdfReplyExporter implements ReplyExporter {
  PdfReplyExporter({
    Future<PdfFonts> Function()? loadFonts,
    Future<Directory> Function()? tempDir,
    Future<void> Function(File file)? share,
    DateTime Function()? now,
  }) : _loadFonts = loadFonts ?? PdfFonts.load,
       _tempDir = tempDir ?? getTemporaryDirectory,
       _share = share ?? _shareFile,
       _now = now ?? DateTime.now;

  final Future<PdfFonts> Function() _loadFonts;
  final Future<Directory> Function() _tempDir;
  final Future<void> Function(File file) _share;
  final DateTime Function() _now;

  /// Fonts are read once; a failed read is tried again next time.
  Future<PdfFonts>? _fonts;

  @override
  Future<void> exportPdf(String markdown) async {
    try {
      await _share(await writePdf(markdown));
    } catch (e) {
      throw ExportException(e);
    }
  }

  /// Writes the PDF to the temp folder and returns it.
  Future<File> writePdf(String markdown) async {
    final Uint8List bytes = await buildReplyPdf(markdown, await _fontsOnce());
    final dir = await _tempDir();
    final file = File('${dir.path}/${fileName(_now())}');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<PdfFonts> _fontsOnce() async {
    final pending = _fonts ??= _loadFonts();
    try {
      return await pending;
    } catch (_) {
      _fonts = null;
      rethrow;
    }
  }

  /// `reply-2026-12-20-1430.pdf`: sorts by date, no spaces or Arabic, so
  /// every app on the share sheet accepts it.
  static String fileName(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'reply-${time.year}-${two(time.month)}-${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}.pdf';
  }

  static Future<void> _shareFile(File file) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')]),
    );
  }
}
