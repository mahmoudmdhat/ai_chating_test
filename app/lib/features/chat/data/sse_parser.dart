import 'dart:convert';

/// One event from the backend's `text/event-stream`.
sealed class ChatStreamEvent {
  const ChatStreamEvent();
}

final class DeltaEvent extends ChatStreamEvent {
  const DeltaEvent(this.text);
  final String text;
}

final class DoneEvent extends ChatStreamEvent {
  const DoneEvent();
}

final class ErrorEvent extends ChatStreamEvent {
  const ErrorEvent(this.message);
  final String message;
}

/// Turns raw bytes into events.
///
/// `utf8.decoder` keeps state between chunks, so an Arabic letter split across
/// two network chunks is still decoded correctly.
Stream<ChatStreamEvent> parseSse(Stream<List<int>> bytes) async* {
  final lines = bytes.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    final event = parseSseLine(line);
    if (event != null) yield event;
  }
}

/// One `data: {...}` line → an event. Anything else (blank lines, comments,
/// bad JSON, unknown types) → null.
ChatStreamEvent? parseSseLine(String line) {
  if (!line.startsWith('data:')) return null;
  final Object? json;
  try {
    json = jsonDecode(line.substring(5).trim());
  } on FormatException {
    return null;
  }
  if (json is! Map<String, dynamic>) return null;

  return switch (json['type']) {
    'delta' => DeltaEvent(json['text'] as String? ?? ''),
    'done' => const DoneEvent(),
    'error' => ErrorEvent(json['message'] as String? ?? ''),
    _ => null,
  };
}
