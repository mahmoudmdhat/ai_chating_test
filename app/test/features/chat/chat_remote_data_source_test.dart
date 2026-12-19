import 'dart:async';
import 'dart:convert';

import 'package:ai_assistant/features/chat/data/chat_remote_data_source.dart';
import 'package:ai_assistant/features/chat/domain/chat_failure.dart';
import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final history = [ChatMessage.user('Hi')];

  ChatRemoteDataSource sourceWith(MockClientStreamHandler handler) =>
      ChatRemoteDataSource(
        client: MockClient.streaming(handler),
        baseUri: Uri.parse('http://localhost:5080/'),
      );

  MockClientStreamHandler sse(
    String body, {
    int status = 200,
    void Function(http.BaseRequest, String)? onRequest,
  }) {
    return (request, bodyStream) async {
      onRequest?.call(request, await bodyStream.bytesToString());
      return http.StreamedResponse(
        Stream.value(utf8.encode(body)),
        status,
        headers: {'content-type': 'text/event-stream'},
      );
    };
  }

  Future<List<String>> collect(ChatRemoteDataSource source) =>
      source.streamReply(history, cancel: Completer<void>().future).toList();

  test('posts the messages as JSON to /api/chat/stream', () async {
    late http.BaseRequest sent;
    late String sentBody;
    final source = sourceWith(
      sse(
        'data: {"type":"done"}\n\n',
        onRequest: (request, body) {
          sent = request;
          sentBody = body;
        },
      ),
    );

    await collect(source);

    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'http://localhost:5080/api/chat/stream');
    expect(sent.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(sentBody), {
      'messages': [
        {'role': 'user', 'text': 'Hi'},
      ],
    });
  });

  test('yields Arabic deltas until done', () async {
    final source = sourceWith(
      sse(
        'data: {"type":"delta","text":"قطة"}\n\n'
        'data: {"type":"delta","text":" نايمة"}\n\n'
        'data: {"type":"done"}\n\n',
      ),
    );

    expect(await collect(source), ['قطة', ' نايمة']);
  });

  test('an error event becomes a server failure', () async {
    final source = sourceWith(
      sse(
        'data: {"type":"delta","text":"Hi"}\n\n'
        'data: {"type":"error","message":"The AI service is busy."}\n\n',
      ),
    );

    await expectLater(
      collect(source),
      throwsA(const ChatFailure(ChatFailureKind.server)),
    );
  });

  test('HTTP errors map to failure kinds', () async {
    final cases = {
      400: ChatFailureKind.badRequest,
      413: ChatFailureKind.tooLarge,
      429: ChatFailureKind.rateLimited,
      500: ChatFailureKind.server,
    };
    for (final MapEntry(key: status, value: kind) in cases.entries) {
      final source = sourceWith(sse('{"message":"x"}', status: status));
      await expectLater(
        collect(source),
        throwsA(ChatFailure(kind)),
        reason: '$status',
      );
    }
  });

  test('a stream that ends without done is a network failure', () async {
    final source = sourceWith(sse('data: {"type":"delta","text":"Hi"}\n\n'));

    await expectLater(
      collect(source),
      throwsA(const ChatFailure(ChatFailureKind.network)),
    );
  });

  test('an unreachable server is a network failure', () async {
    final source = sourceWith(
      (request, body) => throw http.ClientException('Connection refused'),
    );

    await expectLater(
      collect(source),
      throwsA(const ChatFailure(ChatFailureKind.network)),
    );
  });

  group('buildHistory', () {
    test('leaves out failed and empty replies', () {
      final messages = [
        ChatMessage.user('one'),
        ChatMessage.streamingReply().copyWith(
          status: MessageStatus.error,
          failure: const ChatFailure(ChatFailureKind.network),
        ),
        ChatMessage.user('two'),
        ChatMessage.streamingReply().copyWith(text: 'answer'),
        ChatMessage.user('three'),
        ChatMessage.streamingReply(), // the reply being written now
      ];

      expect(ChatRemoteDataSource.buildHistory(messages), [
        {'role': 'user', 'text': 'one'},
        {'role': 'user', 'text': 'two'},
        {'role': 'model', 'text': 'answer'},
        {'role': 'user', 'text': 'three'},
      ]);
    });

    test('keeps only the last 30 messages', () {
      final messages = [for (var i = 0; i < 40; i++) ChatMessage.user('$i')];

      final history = ChatRemoteDataSource.buildHistory(messages);

      expect(history, hasLength(ChatRemoteDataSource.maxHistory));
      expect(history.first['text'], '10');
      expect(history.last['text'], '39');
    });
  });
}
