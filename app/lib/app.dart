import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/keyboard_done_bar.dart';
import 'features/chat/domain/chat_repository.dart';
import 'features/chat/domain/voice_recorder.dart';
import 'features/chat/presentation/chat_page.dart';
import 'features/chat/presentation/cubit/chat_cubit.dart';
import 'features/chat/presentation/cubit/voice_cubit.dart';
import 'features/export/domain/reply_exporter.dart';
import 'features/export/presentation/export_cubit.dart';
import 'features/ocr/domain/text_recognizer.dart';
import 'features/ocr/presentation/ocr_cubit.dart';
import 'l10n/app_localizations.dart';

class App extends StatelessWidget {
  const App({
    super.key,
    required this.repository,
    required this.transcriber,
    required this.createRecorder,
    required this.textRecognizer,
    required this.replyExporter,
  });

  final ChatRepository repository;
  final Transcriber transcriber;

  /// A new recorder per [VoiceCubit]: the cubit disposes it when it closes.
  final VoiceRecorder Function() createRecorder;

  /// On-device OCR: Kotlin + ML Kit / Swift + Vision (OC-2).
  final TextRecognizer textRecognizer;
  final ReplyExporter replyExporter;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Arabic first: a device language we don't support falls back to Arabic (L10N-1).
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => KeyboardDoneBar(child: child!),
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ChatCubit(repository)..load()),
          BlocProvider(
            create: (_) => VoiceCubit(createRecorder(), transcriber),
          ),
          BlocProvider(create: (_) => OcrCubit(textRecognizer)),
          BlocProvider(create: (_) => ExportCubit(replyExporter)),
        ],
        child: const ChatPage(),
      ),
    );
  }
}
