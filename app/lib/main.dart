import 'package:flutter/widgets.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

import 'app.dart';
import 'core/app_config.dart';
import 'features/chat/data/chat_local_data_source.dart';
import 'features/chat/data/chat_remote_data_source.dart';
import 'features/chat/data/chat_repository_impl.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  final box = await Hive.openBox<dynamic>(ChatLocalDataSource.boxName);

  final repository = ChatRepositoryImpl(
    remote: ChatRemoteDataSource(
      client: http.Client(),
      baseUri: AppConfig.apiBaseUri,
    ),
    local: ChatLocalDataSource(box),
  );

  runApp(App(repository: repository));
}
