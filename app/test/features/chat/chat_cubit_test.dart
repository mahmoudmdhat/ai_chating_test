import 'dart:async';

import 'package:ai_assistant/features/chat/domain/chat_failure.dart';
import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:ai_assistant/features/chat/domain/chat_repository.dart';
import 'package:ai_assistant/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockChatRepository extends Mock implements ChatRepository {}

void main() {
  late MockChatRepository repository;
  late StreamController<String> reply;
  late ChatCubit cubit;

  setUpAll(() {
    registerFallbackValue(<ChatMessage>[]);
    registerFallbackValue(Future<void>.value());
  });

  setUp(() {
    repository = MockChatRepository();
    reply = StreamController<String>();
    when(() => repository.loadMessages()).thenAnswer((_) async => []);
    when(() => repository.saveMessages(any())).thenAnswer((_) async {});
    when(() => repository.clear()).thenAnswer((_) async {});
    when(
      () => repository.streamReply(any(), cancel: any(named: 'cancel')),
    ).thenAnswer((_) => reply.stream);
    cubit = ChatCubit(repository);
  });

  tearDown(() async {
    await cubit.close();
  });

  /// Lets stream events reach the cubit.
  Future<void> pump() => Future<void>.delayed(Duration.zero);

  ChatMessage lastMessage() => cubit.state.messages.last;

  test('ignores an empty message', () async {
    await cubit.send('   ');

    expect(cubit.state.messages, isEmpty);
    verifyNever(
      () => repository.streamReply(any(), cancel: any(named: 'cancel')),
    );
  });

  test('streams the reply into one bubble, then marks it done', () async {
    await cubit.send('  Hi  ');

    expect(cubit.state.messages.first.text, 'Hi');
    expect(lastMessage().status, MessageStatus.streaming);
    expect(cubit.state.isStreaming, isTrue);

    reply
      ..add('قطة')
      ..add(' نايمة');
    await pump();
    expect(lastMessage().text, 'قطة نايمة');

    await reply.close();
    await pump();
    expect(lastMessage().status, MessageStatus.done);
    expect(cubit.state.isStreaming, isFalse);
    verify(() => repository.saveMessages(any())).called(greaterThan(1));
  });

  test('does not send while a reply is arriving', () async {
    await cubit.send('first');
    await cubit.send('second');

    expect(cubit.state.messages, hasLength(2));
    verify(
      () => repository.streamReply(any(), cancel: any(named: 'cancel')),
    ).called(1);
  });

  test('stop keeps the text and closes the connection', () async {
    late Future<void> cancel;
    when(
      () => repository.streamReply(any(), cancel: any(named: 'cancel')),
    ).thenAnswer((invocation) {
      cancel = invocation.namedArguments[#cancel] as Future<void>;
      return reply.stream;
    });

    await cubit.send('Hi');
    reply.add('Half an ans');
    await pump();
    await cubit.stop();

    expect(lastMessage().status, MessageStatus.stopped);
    expect(lastMessage().text, 'Half an ans');
    await expectLater(cancel, completes);

    // Late text from the old request is dropped.
    reply.add('wer');
    await pump();
    expect(lastMessage().text, 'Half an ans');
  });

  test('an error ends the reply, and retry replaces it', () async {
    await cubit.send('Hi');
    reply.addError(const ChatFailure(ChatFailureKind.network));
    await pump();

    expect(lastMessage().status, MessageStatus.error);
    expect(lastMessage().failure, const ChatFailure(ChatFailureKind.network));

    reply = StreamController<String>();
    await cubit.retry();
    expect(cubit.state.messages, hasLength(2));
    expect(lastMessage().status, MessageStatus.streaming);

    reply.add('Hello!');
    await reply.close();
    await pump();
    expect(lastMessage().text, 'Hello!');
    expect(lastMessage().status, MessageStatus.done);
  });

  test('retry does nothing when the last reply did not fail', () async {
    await cubit.send('Hi');
    await reply.close();
    await pump();

    await cubit.retry();

    expect(cubit.state.messages, hasLength(2));
    expect(lastMessage().status, MessageStatus.done);
  });

  test('clear empties the chat and the store', () async {
    await cubit.send('Hi');

    await cubit.clear();

    expect(cubit.state.messages, isEmpty);
    verify(() => repository.clear()).called(1);
  });

  test('a reply that arrives after close does not throw', () async {
    await cubit.send('Hi');
    await cubit.close();

    // Without the isClosed / stale checks this would throw StateError.
    reply
      ..add('late text')
      ..addError(const ChatFailure(ChatFailureKind.server));
    await pump();

    expect(cubit.isClosed, isTrue);
  });

  test('load shows the saved conversation', () async {
    final saved = [ChatMessage.user('saved')];
    when(() => repository.loadMessages()).thenAnswer((_) async => saved);

    await cubit.load();

    expect(cubit.state.isLoaded, isTrue);
    expect(cubit.state.messages, saved);
  });
}
