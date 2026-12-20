import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';

/// Draws [svg] as PNG bytes, [width] pixels wide (height keeps the drawing's
/// shape). Flutter draws the text, so Arabic in a drawing joins correctly.
Future<Uint8List> svgToPng(String svg, {double width = 1024}) async {
  final info = await vg.loadPicture(SvgStringLoader(svg), null);
  try {
    final size = info.size;
    if (size.isEmpty) throw StateError('drawing has no size');
    final scale = width / size.width;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..scale(scale)
      ..drawPicture(info.picture);
    final image = await recorder.endRecording().toImage(
      width.round(),
      (size.height * scale).round(),
    );
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    info.picture.dispose();
  }
}

/// [svgToPng] written to [dir], to share: phones open PNG everywhere, SVG not.
Future<File> writeSvgAsPng(
  String svg,
  Directory dir, {
  double width = 1024,
  DateTime? now,
}) async {
  final bytes = await svgToPng(svg, width: width);
  final time = now ?? DateTime.now();
  final file = File('${dir.path}/drawing-${time.millisecondsSinceEpoch}.png');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}
