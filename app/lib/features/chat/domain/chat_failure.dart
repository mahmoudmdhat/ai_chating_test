import 'package:equatable/equatable.dart';

/// What went wrong, as a kind the UI turns into a translated sentence.
enum ChatFailureKind { network, rateLimited, tooLarge, badRequest, server }

/// A failed reply. [detail] is for logs and tests only; the UI never shows it.
class ChatFailure extends Equatable implements Exception {
  const ChatFailure(this.kind, [this.detail]);

  /// Maps an HTTP status from the backend (before the stream starts).
  factory ChatFailure.fromStatus(int status, [String? detail]) {
    final kind = switch (status) {
      429 => ChatFailureKind.rateLimited,
      413 => ChatFailureKind.tooLarge,
      400 || 415 => ChatFailureKind.badRequest,
      _ => ChatFailureKind.server,
    };
    return ChatFailure(kind, detail);
  }

  final ChatFailureKind kind;
  final String? detail;

  @override
  List<Object?> get props => [kind];

  @override
  String toString() =>
      'ChatFailure(${kind.name}${detail == null ? '' : ': $detail'})';
}
