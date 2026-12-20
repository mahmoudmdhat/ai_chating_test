import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'core/app_config.dart';
import 'features/chat/data/chat_local_data_source.dart';
import 'features/chat/data/chat_remote_data_source.dart';
import 'features/chat/data/chat_repository_impl.dart';
import 'features/chat/data/image_store.dart';
import 'features/chat/data/transcribe_remote_data_source.dart';
import 'features/chat/data/voice_recorder_impl.dart';
import 'features/export/data/pdf_reply_exporter.dart';
import 'features/ocr/data/ocr_channel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  final box = await Hive.openBox<dynamic>(ChatLocalDataSource.boxName);
  final documents = await getApplicationDocumentsDirectory();

  final client = http.Client();
  final repository = ChatRepositoryImpl(
    remote: ChatRemoteDataSource(client: client, baseUri: AppConfig.apiBaseUri),
    local: ChatLocalDataSource(box),
    images: ImageStore(Directory('${documents.path}/images')),
  );
  final transcriber = TranscribeRemoteDataSource(
    client: client,
    baseUri: AppConfig.apiBaseUri,
  );

  runApp(
    App(
      repository: repository,
      transcriber: transcriber,
      createRecorder: VoiceRecorderImpl.new,
      textRecognizer: const OcrChannel(),
      replyExporter: PdfReplyExporter(),
    ),
  );
}
