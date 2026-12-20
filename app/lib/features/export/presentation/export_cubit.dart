import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/reply_exporter.dart';

/// Which reply is being turned into a PDF, and one-shot failure events.
class ExportState {
  const ExportState({this.busyMessageId, this.failed = 0});

  /// The reply whose PDF is being built (its button shows a spinner).
  final String? busyMessageId;

  /// Bumped on each failure, so the page shows the SnackBar exactly once.
  final int failed;

  bool get isBusy => busyMessageId != null;
}

class ExportCubit extends Cubit<ExportState> {
  ExportCubit(this._exporter) : super(const ExportState());

  final ReplyExporter _exporter;

  Future<void> exportPdf({
    required String messageId,
    required String markdown,
  }) async {
    if (state.isBusy) return; // one file at a time
    emit(ExportState(busyMessageId: messageId, failed: state.failed));
    try {
      await _exporter.exportPdf(markdown);
      if (isClosed) return;
      emit(ExportState(failed: state.failed));
    } on ExportException {
      if (isClosed) return;
      emit(ExportState(failed: state.failed + 1));
    }
  }
}
