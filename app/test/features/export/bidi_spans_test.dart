import 'package:ai_assistant/features/export/data/bidi_spans.dart';
import 'package:ai_assistant/features/export/data/markdown_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('splitScripts', () {
    test('keeps spaces between words of the same script inside the run', () {
      expect(splitScripts('مرحبا بكم'), [(Script.arabic, 'مرحبا بكم')]);
    });

    test('leaves the neutral text where scripts meet on its own', () {
      expect(splitScripts('الشكوى (Chief Complaint) ومدتها'), [
        (Script.arabic, 'الشكوى'),
        (Script.neutral, ' ('),
        (Script.latin, 'Chief Complaint'),
        (Script.neutral, ') '),
        (Script.arabic, 'ومدتها'),
      ]);
    });

    test('a text with no letters is one neutral run', () {
      expect(splitScripts('42 - 7'), [(Script.neutral, '42 - 7')]);
    });
  });

  test('mirrorBrackets swaps opening and closing brackets', () {
    expect(mirrorBrackets('(a) [b] «c»'), ')a( ]b[ »c«');
  });

  test('isRtl follows the first Arabic or Latin letter', () {
    expect(isRtl('1. الأساسيات'), isTrue);
    expect(isRtl('**Note**: ملاحظة'), isFalse);
    expect(isRtl('123'), isFalse);
  });

  test('withoutEmoji removes emoji the PDF fonts cannot show', () {
    expect(withoutEmoji('💡 **خلاصة:** done ✅'), '**خلاصة:** done ');
    expect(withoutEmoji('👨‍💻 code → run'), 'code → run');
  });
}
