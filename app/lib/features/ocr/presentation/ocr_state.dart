import 'package:equatable/equatable.dart';

/// Why reading gave no text. Shown once as a SnackBar (OC-6).
enum OcrNotice { noText, failed }

class OcrState extends Equatable {
  const OcrState({
    this.isRunning = false,
    this.text,
    this.notice,
    this.event = 0,
  });

  final bool isRunning;

  /// The text to put in the field (OC-4). Comes with a new [event].
  final String? text;

  /// Why there is no text. Comes with a new [event].
  final OcrNotice? notice;

  /// Bumped for each [text] or [notice], so the page reacts exactly once.
  final int event;

  @override
  List<Object?> get props => [isRunning, text, notice, event];
}
