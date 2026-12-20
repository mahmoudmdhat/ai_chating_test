/// Turns a finished reply into a file the user can share or save (EX-1).
abstract interface class ReplyExporter {
  /// Builds the file and opens the system share sheet.
  /// Throws [ExportException] when the file can't be made.
  Future<void> exportPdf(String markdown);
}

class ExportException implements Exception {
  const ExportException(this.cause);

  final Object cause;

  @override
  String toString() => 'ExportException($cause)';
}
