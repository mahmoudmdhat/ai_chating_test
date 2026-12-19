import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../domain/chat_failure.dart';
import '../domain/voice_recorder.dart';

/// `POST /api/transcribe`: Gemini detects the language, writes down what was
/// said and tidies it (BE-11, VO-2).
class TranscribeRemoteDataSource implements Transcriber {
  TranscribeRemoteDataSource({required this._client, required Uri baseUri})
    : _uri = baseUri.resolve('api/transcribe');

  final http.Client _client;
  final Uri _uri;

  @override
  Future<String> transcribe(Uint8List wav) async {
    final http.Response response;
    try {
      response = await _client.post(
        _uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'audio': {'mimeType': 'audio/wav', 'base64': base64Encode(wav)},
        }),
      );
    } on http.ClientException catch (e) {
      throw ChatFailure(ChatFailureKind.network, e.message);
    }

    if (response.statusCode != 200) {
      throw ChatFailure.fromStatus(response.statusCode, response.body);
    }

    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      return (body as Map<String, dynamic>)['text'] as String? ?? '';
    } catch (e) {
      // Not the JSON we expect (FormatException, TypeError...).
      throw ChatFailure(ChatFailureKind.server, '$e');
    }
  }
}
