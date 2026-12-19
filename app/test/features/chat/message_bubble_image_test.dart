import 'dart:io';

import 'package:ai_assistant/features/chat/domain/chat_message.dart';
import 'package:ai_assistant/features/chat/presentation/image_viewer_page.dart';
import 'package:ai_assistant/features/chat/presentation/widgets/message_bubble.dart';
import 'package:ai_assistant/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping the image opens the viewer', (tester) async {
    final message = ChatMessage.user(
      'Describe this image in English.',
      imageName: 'a.jpg',
      textIsAutomatic: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          // Same as the chat page: a reversed list.
          body: ListView(
            reverse: true,
            children: [
              MessageBubble(
                message: message,
                animateIn: false,
                imagePath: '${Directory.systemTemp.path}/missing.jpg',
              ),
            ],
          ),
        ),
      ),
    );
    // Let the (missing) file fail to load for real, so the placeholder shows.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Describe this image in English.'), findsNothing);
    expect(find.text('Image not available'), findsOneWidget);
    await tester.tap(find.byType(Hero));
    await tester.pumpAndSettle();

    expect(find.byType(ImageViewerPage), findsOneWidget);
  });
}
