import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Assistant'**
  String get appTitle;

  /// No description provided for @inputHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get inputHint;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @replyStopped.
  ///
  /// In en, this message translates to:
  /// **'Reply stopped'**
  String get replyStopped;

  /// No description provided for @messageCopied.
  ///
  /// In en, this message translates to:
  /// **'Message copied'**
  String get messageCopied;

  /// No description provided for @clearChat.
  ///
  /// In en, this message translates to:
  /// **'Clear chat'**
  String get clearChat;

  /// No description provided for @clearChatBody.
  ///
  /// In en, this message translates to:
  /// **'Messages will be deleted from this device and can\'t be restored.'**
  String get clearChatBody;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @emptyTitle.
  ///
  /// In en, this message translates to:
  /// **'How can I help you?'**
  String get emptyTitle;

  /// No description provided for @emptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask in Arabic or English.'**
  String get emptySubtitle;

  /// No description provided for @suggestionCats.
  ///
  /// In en, this message translates to:
  /// **'Write a short paragraph about cats'**
  String get suggestionCats;

  /// No description provided for @suggestionSse.
  ///
  /// In en, this message translates to:
  /// **'Explain Server-Sent Events in two sentences'**
  String get suggestionSse;

  /// No description provided for @suggestionNames.
  ///
  /// In en, this message translates to:
  /// **'Suggest three names for a chat app'**
  String get suggestionNames;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Make sure it\'s running.'**
  String get errorNetwork;

  /// No description provided for @errorBusy.
  ///
  /// In en, this message translates to:
  /// **'The service is busy. Try again in a minute.'**
  String get errorBusy;

  /// No description provided for @errorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The message is too large.'**
  String get errorTooLarge;

  /// No description provided for @errorBadRequest.
  ///
  /// In en, this message translates to:
  /// **'This message couldn\'t be sent.'**
  String get errorBadRequest;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorServer;

  /// Button above the keyboard that closes it.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get keyboardDone;

  /// No description provided for @attachImage.
  ///
  /// In en, this message translates to:
  /// **'Attach image'**
  String get attachImage;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Photo library'**
  String get gallery;

  /// No description provided for @removeImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removeImage;

  /// Sent for an image without text. Names the language: a bare 'Describe this image.' sometimes got a Spanish or Portuguese reply.
  ///
  /// In en, this message translates to:
  /// **'Describe this image in English.'**
  String get describeImagePrompt;

  /// No description provided for @imageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The image is too large. Choose a smaller one.'**
  String get imageTooLarge;

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image not available'**
  String get imageUnavailable;

  /// No description provided for @imagePickFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the image.'**
  String get imagePickFailed;

  /// No description provided for @voiceStart.
  ///
  /// In en, this message translates to:
  /// **'Record a voice message'**
  String get voiceStart;

  /// No description provided for @voiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get voiceStop;

  /// No description provided for @voiceCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel recording'**
  String get voiceCancel;

  /// No description provided for @transcribing.
  ///
  /// In en, this message translates to:
  /// **'Turning your voice into text…'**
  String get transcribing;

  /// No description provided for @micDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone access was not allowed. Turn it on in Settings.'**
  String get micDenied;

  /// No description provided for @voiceEmpty.
  ///
  /// In en, this message translates to:
  /// **'I didn\'t catch any speech. Try again.'**
  String get voiceEmpty;

  /// No description provided for @voiceFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t turn the recording into text. Try again.'**
  String get voiceFailed;

  /// Button next to the picked image: read its text on the device (OC-1)
  ///
  /// In en, this message translates to:
  /// **'Extract text'**
  String get ocrExtract;

  /// The extract button while reading
  ///
  /// In en, this message translates to:
  /// **'Reading the text…'**
  String get ocrRunning;

  /// SnackBar: the image has no text (OC-6)
  ///
  /// In en, this message translates to:
  /// **'I couldn\'t find any text in the image.'**
  String get ocrNoText;

  /// SnackBar: OCR failed (OC-6)
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the image. Try again.'**
  String get ocrFailed;

  /// Screen reader label: tap the picked image to see it full screen
  ///
  /// In en, this message translates to:
  /// **'Open image'**
  String get openImage;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// Button under a finished reply that saves it as a PDF file.
  ///
  /// In en, this message translates to:
  /// **'Save as PDF'**
  String get savePdf;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the file. Try again.'**
  String get exportFailed;

  /// Shown in a reply while the model is still writing an SVG drawing.
  ///
  /// In en, this message translates to:
  /// **'Drawing…'**
  String get drawing;

  /// No description provided for @openDrawing.
  ///
  /// In en, this message translates to:
  /// **'Open drawing'**
  String get openDrawing;

  /// No description provided for @shareImage.
  ///
  /// In en, this message translates to:
  /// **'Share as image'**
  String get shareImage;

  /// No description provided for @drawingFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t show the drawing.'**
  String get drawingFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
