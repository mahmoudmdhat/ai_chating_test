import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ai_assistant/features/chat/data/chat_remote_data_source.dart';
import 'package:ai_assistant/features/chat/data/image_store.dart';
import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildHistory with images', () {
    ChatMessage photo(String name, [String text = 'q']) =>
        ChatMessage.user(text, imageName: name);

    test('sends an image with its message (IM-5)', () {
      final history = ChatRemoteDataSource.buildHistory(
        [photo('a.jpg', 'What is this?')],
        images: {'a.jpg': 'AAAA'},
      );

      expect(history.single, {
        'role': 'user',
        'text': 'What is this?',
        'image': {'mimeType': 'image/jpeg', 'base64': 'AAAA'},
      });
    });

    test('drops the oldest images when over the budget (IM-6)', () {
      final big = 'x' * (ChatRemoteDataSource.imageBudget ~/ 2 + 1);
      final history = ChatRemoteDataSource.buildHistory(
        [photo('old.jpg', 'old'), photo('mid.jpg', 'mid'), photo('new.jpg')],
        images: {'old.jpg': 'AAAA', 'mid.jpg': big, 'new.jpg': big},
      );

      // new + mid don't both fit, so mid is dropped; small "old" still fits.
      expect(history[0]['image'], isNotNull);
      expect(history[1].containsKey('image'), isFalse);
      expect(history[1]['text'], 'mid'); // its text stays
      expect(history[2]['image'], isNotNull);
    });

    test('a message whose file is gone is sent as text only', () {
      final history = ChatRemoteDataSource.buildHistory([
        photo('gone.jpg', 'still here'),
      ]);

      expect(history.single, {'role': 'user', 'text': 'still here'});
    });
  });

  group('ImageStore (IM-4)', () {
    late Directory temp;
    late ImageStore store;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('images_test');
      store = ImageStore(Directory('${temp.path}/images'));
    });

    tearDown(() => temp.delete(recursive: true));

    test('saves a file and reads it back as base64', () async {
      final bytes = Uint8List.fromList([1, 2, 3, 4]);

      final name = await store.save(bytes);

      expect(name, endsWith('.jpg'));
      expect(File(store.path(name)).existsSync(), isTrue);
      expect(await store.readBase64(name), base64Encode(bytes));
    });

    test('clear deletes every image', () async {
      final name = await store.save(Uint8List.fromList([1]));

      await store.clear();

      expect(await store.readBase64(name), isNull);
    });
  });
}
