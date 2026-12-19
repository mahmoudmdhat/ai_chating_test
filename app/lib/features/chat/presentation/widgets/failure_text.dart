import '../../../../l10n/app_localizations.dart';
import '../../domain/chat_failure.dart';

/// A failure as a translated sentence. Server messages (English) are never shown as-is.
extension ChatFailureText on ChatFailure? {
  String text(AppLocalizations l10n) => switch (this?.kind) {
    ChatFailureKind.network => l10n.errorNetwork,
    ChatFailureKind.rateLimited => l10n.errorBusy,
    ChatFailureKind.tooLarge => l10n.errorTooLarge,
    ChatFailureKind.badRequest => l10n.errorBadRequest,
    ChatFailureKind.server || null => l10n.errorServer,
  };
}
