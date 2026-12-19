import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_assistant/features/chat/data/transcribe_remote_data_source.dart';
import 'package:ai_assistant/features/chat/domain/chat_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final wav = Uint8List.fromList([1, 2, 3]);

  TranscribeRemoteDataSource source(MockClientHandler handler) =>
      TranscribeRemoteDataSource(
        client: MockClient(handler),
        baseUri: Uri.parse('http://localhost:5080/'),
      );

  test('posts the recording and returns the text', () async {
    late Map<String, dynamic> sent;
    final text = await source((request) async {
      expect(request.url.path, '/api/transcribe');
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response.bytes(
        utf8.encode(jsonEncode({'text': 'عايز أعمل deploy'})),
        200,
        headers: {'content-type': 'application/json'},
      );
    }).transcribe(wav);

    expect(text, 'عايز أعمل deploy');
    expect(sent['audio'], {'mimeType': 'audio/wav', 'base64': 'AQID'});
  });

  test('a busy service becomes a rateLimited failure', () async {
    final call = source(
      (_) async => http.Response('{"message":"busy"}', 429),
    ).transcribe(wav);

    await expectLater(
      call,
      throwsA(const ChatFailure(ChatFailureKind.rateLimited)),
    );
  });

  test('a Gemini failure (502) becomes a server failure', () async {
    final call = source(
      (_) async => http.Response('{"message":"x"}', 502),
    ).transcribe(wav);

    await expectLater(call, throwsA(const ChatFailure(ChatFailureKind.server)));
  });

  test('no connection becomes a network failure', () async {
    final call = source(
      (_) async => throw http.ClientException('refused'),
    ).transcribe(wav);

    await expectLater(
      call,
      throwsA(const ChatFailure(ChatFailureKind.network)),
    );
  });
}
