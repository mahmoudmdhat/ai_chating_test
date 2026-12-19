import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/chat_failure.dart';
import '../domain/chat_message.dart';
import 'sse_parser.dart';

/// Talks to the .NET backend: `POST /api/chat/stream`, reply over SSE.
class ChatRemoteDataSource {
  ChatRemoteDataSource({required this._client, required Uri baseUri})
    : _streamUri = baseUri.resolve('api/chat/stream');

  /// The backend accepts at most 30 messages (Chat:MaxMessages).
  static const maxHistory = 30;

  /// Base64 characters of images per request (IM-6): under the server's
  /// 15 MB body limit, with room for the text around them.
  static const imageBudget = 14 * 1000 * 1000;

  final http.Client _client;
  final Uri _streamUri;

  /// [images] maps [ChatMessage.imageName] to base64; a missing one is sent as text only.
  Stream<String> streamReply(
    List<ChatMessage> history, {
    Map<String, String> images = const {},
    required Future<void> cancel,
  }) async* {
    final request =
        http.AbortableRequest('POST', _streamUri, abortTrigger: cancel)
          ..headers['Content-Type'] = 'application/json'
          ..headers['Accept'] = 'text/event-stream'
          ..body = jsonEncode({
            'messages': buildHistory(history, images: images),
          });

    final http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } on http.RequestAbortedException {
      return; // Stop before the server answered.
    } on http.ClientException catch (e) {
      throw ChatFailure(ChatFailureKind.network, e.message);
    }

    if (response.statusCode != 200) {
      final body = await response.stream.bytesToString();
      throw ChatFailure.fromStatus(response.statusCode, body);
    }

    try {
      await for (final event in parseSse(response.stream)) {
        switch (event) {
          case DeltaEvent(:final text):
            yield text;
          case DoneEvent():
            return;
          case ErrorEvent(:final message):
            throw ChatFailure(ChatFailureKind.server, message);
        }
      }
    } on http.RequestAbortedException {
      return; // Stop in the middle of the reply.
    } on http.ClientException catch (e) {
      throw ChatFailure(ChatFailureKind.network, e.message);
    }

    // The connection closed without "done": the reply was cut off.
    throw const ChatFailure(ChatFailureKind.network, 'Stream ended early');
  }

  /// What the backend gets: the last [maxHistory] useful messages.
  /// Failed or empty replies are left out; they mean nothing to the model.
  ///
  /// Images go with their messages (IM-5), newest first, until [imageBudget]
  /// is used; older ones are then sent as their text only (IM-6).
  static List<Map<String, Object?>> buildHistory(
    List<ChatMessage> messages, {
    Map<String, String> images = const {},
  }) {
    final useful = messages.where(
      (m) =>
          m.isUser ||
          (m.status != MessageStatus.error && m.text.trim().isNotEmpty),
    );
    final recent =
        (useful.length > maxHistory
                ? useful.skip(useful.length - maxHistory)
                : useful)
            .toList();

    // Pick which images fit, starting from the newest message.
    final sent = <String>{};
    var used = 0;
    for (final m in recent.reversed) {
      final base64 = images[m.imageName];
      if (base64 == null || used + base64.length > imageBudget) continue;
      used += base64.length;
      sent.add(m.imageName!);
    }

    return [
      for (final m in recent)
        {
          'role': m.role.name,
          'text': m.text,
          if (sent.contains(m.imageName))
            'image': {'mimeType': 'image/jpeg', 'base64': images[m.imageName]},
        },
    ];
  }
}
