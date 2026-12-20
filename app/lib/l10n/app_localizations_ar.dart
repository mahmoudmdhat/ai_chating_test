// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'AI Assistant';

  @override
  String get inputHint => 'اكتب رسالتك';

  @override
  String get send => 'إرسال';

  @override
  String get stop => 'إيقاف';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get replyStopped => 'تم إيقاف الرد';

  @override
  String get messageCopied => 'تم نسخ الرسالة';

  @override
  String get clearChat => 'مسح المحادثة';

  @override
  String get clearChatBody =>
      'سيتم حذف الرسائل من هذا الجهاز ولا يمكن استرجاعها.';

  @override
  String get clear => 'مسح';

  @override
  String get cancel => 'إلغاء';

  @override
  String get emptyTitle => 'كيف يمكنني مساعدتك؟';

  @override
  String get emptySubtitle => 'اكتب سؤالك بالعربية أو الإنجليزية.';

  @override
  String get suggestionCats => 'اكتب فقرة قصيرة عن القطط';

  @override
  String get suggestionSse => 'اشرح Server-Sent Events في جملتين';

  @override
  String get suggestionNames => 'اقترح ثلاثة أسماء لتطبيق محادثة';

  @override
  String get errorNetwork => 'تعذر الاتصال بالخادم. تأكد من أنه يعمل.';

  @override
  String get errorBusy => 'الخدمة مشغولة الآن. حاول مرة أخرى بعد دقيقة.';

  @override
  String get errorTooLarge => 'الرسالة كبيرة جدا.';

  @override
  String get errorBadRequest => 'تعذر إرسال هذه الرسالة.';

  @override
  String get errorServer => 'حدثت مشكلة في الرد. حاول مرة أخرى.';

  @override
  String get keyboardDone => 'تم';

  @override
  String get attachImage => 'إرفاق صورة';

  @override
  String get camera => 'الكاميرا';

  @override
  String get gallery => 'معرض الصور';

  @override
  String get removeImage => 'إزالة الصورة';

  @override
  String get describeImagePrompt => 'صف هذه الصورة باللغة العربية.';

  @override
  String get imageTooLarge => 'الصورة كبيرة جداً. اختر صورة أصغر.';

  @override
  String get imageUnavailable => 'الصورة غير متاحة';

  @override
  String get imagePickFailed => 'تعذر فتح الصورة.';

  @override
  String get voiceStart => 'تسجيل رسالة صوتية';

  @override
  String get voiceStop => 'إيقاف التسجيل';

  @override
  String get voiceCancel => 'إلغاء التسجيل';

  @override
  String get transcribing => 'جارٍ تحويل الصوت إلى نص…';

  @override
  String get micDenied => 'لم يُسمح باستخدام الميكروفون. فعّله من الإعدادات.';

  @override
  String get voiceEmpty => 'لم أسمع كلاماً. حاول مرة أخرى.';

  @override
  String get voiceFailed => 'تعذر تحويل التسجيل إلى نص. حاول مرة أخرى.';

  @override
  String get ocrExtract => 'استخرج النص';

  @override
  String get ocrRunning => 'جارٍ قراءة النص…';

  @override
  String get ocrNoText => 'لم أجد نصاً في الصورة.';

  @override
  String get ocrFailed => 'تعذّرت قراءة الصورة. حاول مرة أخرى.';

  @override
  String get openImage => 'عرض الصورة';

  @override
  String get copy => 'نسخ';

  @override
  String get savePdf => 'حفظ PDF';

  @override
  String get exportFailed => 'تعذّر إنشاء الملف. حاول مرة أخرى.';

  @override
  String get drawing => 'جارٍ الرسم…';

  @override
  String get openDrawing => 'عرض الرسمة';

  @override
  String get shareImage => 'مشاركة كصورة';

  @override
  String get drawingFailed => 'تعذّر عرض الرسمة.';
}
