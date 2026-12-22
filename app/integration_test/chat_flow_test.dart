import 'dart:convert';
import 'dart:io';

import 'package:ai_assistant/features/chat/data/chat_local_data_source.dart';
import 'package:ai_assistant/features/chat/data/chat_remote_data_source.dart';
import 'package:ai_assistant/features/chat/data/chat_repository_impl.dart';
import 'package:ai_assistant/features/chat/data/image_store.dart';
import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

import '../test/helpers/test_app.dart';

/// The whole path on a real device (QA-4): screen → cubit → repository →
/// HTTP + SSE → a fake backend on localhost, and the reply saved in Hive.
///
/// Run on a simulator: `flutter test integration_test -d "iPhone 18 Pro"`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;
  late Directory dir;
  late Box<dynamic> box;
  final requests = <Map<String, dynamic>>[];

  setUp(() async {
    requests.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_fakeBackend(requests));

    dir = await Directory.systemTemp.createTemp('chat_flow_');
    Hive.init(dir.path);
    box = await Hive.openBox<dynamic>(ChatLocalDataSource.boxName);
  });

  tearDown(() async {
    await server.close(force: true);
    await Hive.close();
    await dir.delete(recursive: true);
  });

  testWidgets('a message goes to the backend and the reply streams in', (
    tester,
  ) async {
    final local = ChatLocalDataSource(box);
    final repository = ChatRepositoryImpl(
      remote: ChatRemoteDataSource(
        client: http.Client(),
        baseUri: Uri.parse('http://127.0.0.1:${server.port}/'),
      ),
      local: local,
      images: ImageStore(Directory('${dir.path}/images')),
    );

    await tester.pumpWidget(testApp(repository));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'أهلاً');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send')));

    await _waitFor(tester, find.textContaining('أهلاً بيك! أقدر أساعدك'));
    await _waitFor(tester, find.byKey(const ValueKey('mic')));

    // The backend got the user's message in the agreed shape.
    final messages = requests.single['messages'] as List<dynamic>;
    expect(messages.last, {'role': 'user', 'text': 'أهلاً'});

    // Both messages are saved, the reply as done.
    final saved = local.load();
    expect(saved.map((m) => m.role), [ChatRole.user, ChatRole.model]);
    expect(saved.last.status, MessageStatus.done);
    expect(saved.last.text, 'أهلاً بيك! أقدر أساعدك إزاي؟');
  });
}

/// Answers `POST /api/chat/stream` like the .NET backend: a few `delta`
/// events with pauses, then `done`.
void Function(HttpRequest) _fakeBackend(List<Map<String, dynamic>> requests) {
  return (request) async {
    final body = await utf8.decoder.bind(request).join();
    if (request.uri.path != '/api/chat/stream') {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    requests.add(jsonDecode(body) as Map<String, dynamic>);

    final response = request.response
      ..headers.contentType = ContentType(
        'text',
        'event-stream',
        charset: 'utf-8',
      );
    for (final text in ['أهلاً بيك! ', 'أقدر ', 'أساعدك إزاي؟']) {
      response.write(
        'data: ${jsonEncode({'type': 'delta', 'text': text})}\n\n',
      );
      await response.flush();
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    response.write('data: ${jsonEncode({'type': 'done'})}\n\n');
    await response.close();
  };
}

/// Pumps frames until [finder] finds something, or fails after [timeout].
Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for $finder');
}
