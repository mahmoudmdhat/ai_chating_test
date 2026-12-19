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

  final http.Client _client;
  final Uri _streamUri;

  Stream<String> streamReply(
    List<ChatMessage> history, {
    required Future<void> cancel,
  }) async* {
    final request =
        http.AbortableRequest('POST', _streamUri, abortTrigger: cancel)
          ..headers['Content-Type'] = 'application/json'
          ..headers['Accept'] = 'text/event-stream'
          ..body = jsonEncode({'messages': buildHistory(history)});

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
  static List<Map<String, Object?>> buildHistory(List<ChatMessage> messages) {
    final useful = messages.where(
      (m) =>
          m.isUser ||
          (m.status != MessageStatus.error && m.text.trim().isNotEmpty),
    );
    final recent = useful.length > maxHistory
        ? useful.skip(useful.length - maxHistory)
        : useful;
    return [
      for (final m in recent) {'role': m.role.name, 'text': m.text},
    ];
  }
}
