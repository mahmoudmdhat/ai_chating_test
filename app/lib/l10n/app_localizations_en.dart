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

  @override
  String get attachImage => 'Attach image';

  @override
  String get camera => 'Camera';

  @override
  String get gallery => 'Photo library';

  @override
  String get removeImage => 'Remove image';

  @override
  String get describeImagePrompt => 'Describe this image in English.';

  @override
  String get imageTooLarge => 'The image is too large. Choose a smaller one.';

  @override
  String get imageUnavailable => 'Image not available';

  @override
  String get imagePickFailed => 'Couldn\'t open the image.';

  @override
  String get voiceStart => 'Record a voice message';

  @override
  String get voiceStop => 'Stop recording';

  @override
  String get voiceCancel => 'Cancel recording';

  @override
  String get transcribing => 'Turning your voice into text…';

  @override
  String get micDenied =>
      'Microphone access was not allowed. Turn it on in Settings.';

  @override
  String get voiceEmpty => 'I didn\'t catch any speech. Try again.';

  @override
  String get voiceFailed =>
      'Couldn\'t turn the recording into text. Try again.';

  @override
  String get ocrExtract => 'Extract text';

  @override
  String get ocrRunning => 'Reading the text…';

  @override
  String get ocrNoText => 'I couldn\'t find any text in the image.';

  @override
  String get ocrFailed => 'Couldn\'t read the image. Try again.';

  @override
  String get openImage => 'Open image';

  @override
  String get copy => 'Copy';

  @override
  String get savePdf => 'Save as PDF';

  @override
  String get exportFailed => 'Couldn\'t create the file. Try again.';

  @override
  String get drawing => 'Drawing…';

  @override
  String get openDrawing => 'Open drawing';

  @override
  String get shareImage => 'Share as image';

  @override
  String get drawingFailed => 'Couldn\'t show the drawing.';
}
