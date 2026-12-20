import 'package:equatable/equatable.dart';

/// Reads the text in an image on the device, with no internet (OC-1).
abstract interface class TextRecognizer {
  /// Throws [OcrException] when the image can't be read.
  Future<RecognizedText> recognize(String imagePath);
}

/// What the native side found (OC-3): all the text, and each block with
/// its box in image pixels.
class RecognizedText extends Equatable {
  const RecognizedText({required this.text, this.blocks = const []});

  factory RecognizedText.fromMap(Map<Object?, Object?> map) {
    final blocks = map['blocks'];
    return RecognizedText(
      text: map['text'] as String? ?? '',
      blocks: [
        if (blocks is List)
          for (final block in blocks)
            if (block is Map) OcrBlock.fromMap(block),
      ],
    );
  }

  final String text;
  final List<OcrBlock> blocks;

  bool get isEmpty => text.trim().isEmpty;

  @override
  List<Object?> get props => [text, blocks];
}

class OcrBlock extends Equatable {
  const OcrBlock({
    required this.text,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  factory OcrBlock.fromMap(Map<Object?, Object?> map) {
    double number(String key) => (map[key] as num?)?.toDouble() ?? 0;
    return OcrBlock(
      text: map['text'] as String? ?? '',
      left: number('left'),
      top: number('top'),
      width: number('width'),
      height: number('height'),
    );
  }

  final String text;
  final double left;
  final double top;
  final double width;
  final double height;

  @override
  List<Object?> get props => [text, left, top, width, height];
}

/// The native side could not read the image. [code] comes from the
/// platform: `no_file`, `bad_args` or `failed`.
class OcrException implements Exception {
  const OcrException(this.code);

  final String code;

  @override
  String toString() => 'OcrException($code)';
}
