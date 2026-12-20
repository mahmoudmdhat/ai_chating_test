import 'dart:io';

import 'package:ai_assistant/features/export/data/pdf_fonts.dart';
import 'package:ai_assistant/features/export/data/pdf_reply_exporter.dart';
import 'package:ai_assistant/features/export/domain/reply_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('export_test'));
  tearDown(() => temp.deleteSync(recursive: true));

  test('writes a PDF and shares that file', () async {
    File? shared;
    final exporter = PdfReplyExporter(
      tempDir: () async => temp,
      share: (file) async => shared = file,
      now: () => DateTime(2026, 12, 20, 14, 5),
    );

    await exporter.exportPdf('# مرحبا\n\nHello **world**');

    expect(shared!.path, '${temp.path}/reply-2026-12-20-1405.pdf');
    final head = shared!.readAsBytesSync().sublist(0, 5);
    expect(String.fromCharCodes(head), '%PDF-');
  });

  test('a font that fails to load becomes an ExportException', () async {
    var loads = 0;
    final exporter = PdfReplyExporter(
      loadFonts: () async {
        loads++;
        throw StateError('missing font');
      },
      tempDir: () async => temp,
      share: (_) async {},
    );

    await expectLater(
      exporter.exportPdf('hi'),
      throwsA(isA<ExportException>()),
    );
    // The failed load is not cached: the next tap tries again.
    await expectLater(exporter.exportPdf('hi'), throwsA(anything));
    expect(loads, 2);
  });

  test('a share sheet error becomes an ExportException', () async {
    final exporter = PdfReplyExporter(
      loadFonts: PdfFonts.load,
      tempDir: () async => temp,
      share: (_) async => throw const FileSystemException('no share'),
    );

    await expectLater(
      exporter.exportPdf('hi'),
      throwsA(isA<ExportException>()),
    );
  });
}
