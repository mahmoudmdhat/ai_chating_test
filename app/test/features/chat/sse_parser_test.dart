import 'dart:convert';

import 'package:ai_assistant/features/chat/data/sse_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseSseLine', () {
    test('reads delta, done and error events', () {
      expect(
        parseSseLine('data: {"type":"delta","text":"قطة"}'),
        isA<DeltaEvent>().having((e) => e.text, 'text', 'قطة'),
      );
      expect(parseSseLine('data: {"type":"done"}'), isA<DoneEvent>());
      expect(
        parseSseLine('data: {"type":"error","message":"busy"}'),
        isA<ErrorEvent>().having((e) => e.message, 'message', 'busy'),
      );
    });

    test('ignores lines that are not events', () {
      for (final line in [
        '',
        ': keep-alive',
        'event: message',
        'data:',
        'data: {broken',
        'data: [1, 2]',
        'data: {"type":"unknown"}',
      ]) {
        expect(parseSseLine(line), isNull, reason: line);
      }
    });
  });

  group('parseSse', () {
    test('turns a byte stream into events in order', () async {
      final bytes = utf8.encode(
        'data: {"type":"delta","text":"Hello"}\n\n'
        'data: {"type":"delta","text":" world"}\n\n'
        'data: {"type":"done"}\n\n',
      );

      final events = await parseSse(Stream.value(bytes)).toList();

      expect(events, [
        isA<DeltaEvent>().having((e) => e.text, 'text', 'Hello'),
        isA<DeltaEvent>().having((e) => e.text, 'text', ' world'),
        isA<DoneEvent>(),
      ]);
    });

    test('decodes an Arabic letter split across two chunks', () async {
      final bytes = utf8.encode('data: {"type":"delta","text":"قطة"}\n\n');
      // Split inside the 2-byte UTF-8 sequence of the first Arabic letter.
      final splitAt = bytes.indexOf(0xD9) + 1;

      final events = await parseSse(
        Stream.fromIterable([
          bytes.sublist(0, splitAt),
          bytes.sublist(splitAt),
        ]),
      ).toList();

      expect(
        events.single,
        isA<DeltaEvent>().having((e) => e.text, 'text', 'قطة'),
      );
    });
  });
}
