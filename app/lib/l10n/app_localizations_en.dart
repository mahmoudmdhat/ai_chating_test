// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'AI Assistant';

  @override
  String get inputHint => 'Type a message';

  @override
  String get send => 'Send';

  @override
  String get stop => 'Stop';

  @override
  String get retry => 'Retry';

  @override
  String get replyStopped => 'Reply stopped';

  @override
  String get messageCopied => 'Message copied';

  @override
  String get clearChat => 'Clear chat';

  @override
  String get clearChatBody =>
      'Messages will be deleted from this device and can\'t be restored.';

  @override
  String get clear => 'Clear';

  @override
  String get cancel => 'Cancel';

  @override
  String get emptyTitle => 'How can I help you?';

  @override
  String get emptySubtitle => 'Ask in Arabic or English.';

  @override
  String get suggestionCats => 'Write a short paragraph about cats';

  @override
  String get suggestionSse => 'Explain Server-Sent Events in two sentences';

  @override
  String get suggestionNames => 'Suggest three names for a chat app';

  @override
  String get errorNetwork =>
      'Can\'t reach the server. Make sure it\'s running.';

  @override
  String get errorBusy => 'The service is busy. Try again in a minute.';

  @override
  String get errorTooLarge => 'The message is too large.';

  @override
  String get errorBadRequest => 'This message couldn\'t be sent.';

  @override
  String get errorServer => 'Something went wrong. Try again.';

  @override
  String get keyboardDone => 'Done';
}
