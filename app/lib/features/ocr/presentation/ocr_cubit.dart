import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/text_recognizer.dart';
import 'ocr_state.dart';

/// "Extract text" button: running → text or a notice (OC-1, OC-4, OC-6).
class OcrCubit extends Cubit<OcrState> {
  OcrCubit(this._recognizer) : super(const OcrState());

  final TextRecognizer _recognizer;

  /// Bumped by every [recognize] and [cancel]; an older result is dropped.
  int _request = 0;

  bool _isStale(int request) => isClosed || request != _request;

  Future<void> recognize(String imagePath) async {
    if (state.isRunning) return;
    final request = ++_request;
    emit(OcrState(isRunning: true, event: state.event));
    try {
      final result = await _recognizer.recognize(imagePath);
      if (_isStale(request)) return;
      emit(
        result.isEmpty
            ? OcrState(notice: OcrNotice.noText, event: state.event + 1)
            : OcrState(text: result.text.trim(), event: state.event + 1),
      );
    } on OcrException {
      if (_isStale(request)) return;
      emit(OcrState(notice: OcrNotice.failed, event: state.event + 1));
    }
  }

  /// The image was removed or sent: a late result must not reach the field.
  void cancel() {
    if (!state.isRunning) return;
    _request++;
    emit(OcrState(event: state.event));
  }
}
