import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:ai_assistant/features/chat/presentation/widgets/message_bubble.dart';
import 'package:ai_assistant/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(ChatMessage message, {VoidCallback? onSavePdf, Locale? locale}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ListView(
        reverse: true,
        children: [
          MessageBubble(
            message: message,
            animateIn: false,
            onSavePdf: onSavePdf ?? () {},
          ),
        ],
      ),
    ),
  );
}

void main() {
  final streaming = ChatMessage.streamingReply().copyWith(text: 'Hello');
  final done = streaming.copyWith(status: MessageStatus.done);

  testWidgets('no actions while the reply is still typing', (tester) async {
    await tester.pumpWidget(_app(streaming));
    expect(find.byTooltip('Save as PDF'), findsNothing);
  });

  testWidgets('a finished reply shows copy and PDF buttons', (tester) async {
    var saved = 0;
    await tester.pumpWidget(_app(done, onSavePdf: () => saved++));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Copy'), findsOneWidget);
    await tester.tap(find.byTooltip('Save as PDF'));
    expect(saved, 1);
  });

  testWidgets('the reply text survives when the actions appear', (
    tester,
  ) async {
    await tester.pumpWidget(_app(streaming));
    await tester.pumpWidget(_app(done));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hello', findRichText: true), findsWidgets);
    expect(find.byTooltip('Save as PDF'), findsOneWidget);
  });

  testWidgets('user messages and stopped replies get no actions', (
    tester,
  ) async {
    await tester.pumpWidget(_app(ChatMessage.user('Hi there')));
    expect(find.byTooltip('Save as PDF'), findsNothing);

    await tester.pumpWidget(
      _app(streaming.copyWith(status: MessageStatus.stopped)),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Save as PDF'), findsNothing);
  });

  testWidgets('Arabic tooltip', (tester) async {
    await tester.pumpWidget(_app(done, locale: const Locale('ar')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('حفظ PDF'), findsOneWidget);
  });
}
