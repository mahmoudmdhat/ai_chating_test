import 'dart:async';
import 'dart:typed_data';

import 'package:ai_assistant/features/chat/domain/chat_failure.dart';
import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:ai_assistant/features/chat/domain/chat_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_app.dart';

class MockChatRepository extends Mock implements ChatRepository {}

/// The chat screen as a whole: send, Stop and Retry (QA-3, NF-4).
void main() {
  late MockChatRepository repository;

  /// One controller per request, so Retry gets a fresh reply.
  late List<StreamController<String>> replies;

  setUpAll(() {
    registerFallbackValue(<ChatMessage>[]);
    registerFallbackValue(Future<void>.value());
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    repository = MockChatRepository();
    replies = [];
    when(() => repository.loadMessages()).thenAnswer((_) async => []);
    when(() => repository.saveMessages(any())).thenAnswer((_) async {});
    when(
      () => repository.streamReply(any(), cancel: any(named: 'cancel')),
    ).thenAnswer((invocation) {
      final reply = StreamController<String>();
      replies.add(reply);
      // Like the real data source: Stop closes the connection.
      final cancel = invocation.namedArguments[#cancel] as Future<void>;
      cancel.then((_) => reply.close());
      return reply.stream;
    });
  });

  Future<void> openChat(WidgetTester tester) async {
    await tester.pumpWidget(testApp(repository));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle(); // Mic turns into Send.
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pump();
  }

  /// Lets the reply finish typing (at most 70 letters a second).
  Future<void> typeOut(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('sends a message and shows the reply when it ends', (
    tester,
  ) async {
    await openChat(tester);
    await send(tester, 'Hi there');

    expect(find.text('Hi there'), findsOneWidget);
    expect(find.byKey(const ValueKey('stop')), findsOneWidget);

    replies.single
      ..add('Hello, ')
      ..add('how can I help?');
    await replies.single.close();
    await typeOut(tester);

    expect(find.textContaining('how can I help?'), findsOneWidget);
    expect(find.byKey(const ValueKey('stop')), findsNothing);
    expect(find.byKey(const ValueKey('mic')), findsOneWidget);
  });

  testWidgets('Stop ends the reply within 300 ms and keeps the text', (
    tester,
  ) async {
    await openChat(tester);
    await send(tester, 'Tell me a story');
    replies.single.add('Once upon a time');
    await typeOut(tester);

    // NF-4: the next frame already shows the reply as stopped, and the
    // button's 200 ms switch is over well before 300 ms.
    await tester.tap(find.byKey(const ValueKey('stop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey('stop')), findsNothing);
    expect(find.textContaining('Once upon a time'), findsOneWidget);
    // Stop is not an error: there is nothing to retry.
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a failed reply shows Retry, which asks again', (tester) async {
    await openChat(tester);
    await send(tester, 'Hi');
    replies.single.addError(const ChatFailure(ChatFailureKind.server));
    await tester.pumpAndSettle();

    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(replies, hasLength(2));

    replies.last.add('Second try works');
    await replies.last.close();
    await typeOut(tester);

    expect(find.textContaining('Second try works'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Something went wrong. Try again.'), findsNothing);
  });
}
