import 'dart:io';

import 'package:ai_assistant/features/chat/data/chat_local_data_source.dart';
import 'package:ai_assistant/features/chat/domain/chat_failure.dart';
import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  late Directory dir;
  late Box<dynamic> box;
  late ChatLocalDataSource source;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('chat_hive_test');
    Hive.init(dir.path);
    box = await Hive.openBox<dynamic>(ChatLocalDataSource.boxName);
    source = ChatLocalDataSource(box);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('saves and loads a conversation', () async {
    final time = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final messages = [
      ChatMessage.user('مرحبا', now: time),
      ChatMessage.streamingReply(
        now: time,
      ).copyWith(text: '**أهلا**', status: MessageStatus.done),
      ChatMessage.streamingReply(now: time).copyWith(
        status: MessageStatus.error,
        failure: const ChatFailure(ChatFailureKind.rateLimited),
      ),
    ];

    await source.save(messages);

    expect(source.load(), messages);
  });

  test('a reply that was streaming comes back as stopped', () async {
    final reply = ChatMessage.streamingReply().copyWith(text: 'half a rep');

    await source.save([ChatMessage.user('Hi'), reply]);
    final loaded = source.load();

    expect(loaded.last.status, MessageStatus.stopped);
    expect(loaded.last.text, 'half a rep');
  });

  test('skips broken entries instead of losing the chat', () async {
    await box.put('messages', [
      {'id': 'a', 'role': 'user', 'text': 'ok', 'createdAt': 1},
      {'id': 'b', 'role': 'robot', 'text': 'bad role', 'createdAt': 1},
      'not a map',
    ]);

    expect(source.load().map((m) => m.id), ['a']);
  });

  test('clear removes everything', () async {
    await source.save([ChatMessage.user('Hi')]);

    await source.clear();

    expect(source.load(), isEmpty);
  });
}
