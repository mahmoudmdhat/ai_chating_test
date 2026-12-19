import 'dart:io';

/// App settings that change per machine. Override the backend address with
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5080`.
abstract final class AppConfig {
  static const _fromDefine = String.fromEnvironment('API_BASE_URL');

  /// The backend address, always ending with "/" so paths resolve under it.
  ///
  /// Defaults: the Android emulator sees the Mac as 10.0.2.2; the iOS simulator
  /// shares the Mac's localhost.
  static Uri get apiBaseUri {
    final raw = _fromDefine.isNotEmpty
        ? _fromDefine
        : (Platform.isAndroid
              ? 'http://10.0.2.2:5080'
              : 'http://localhost:5080');
    return Uri.parse(raw.endsWith('/') ? raw : '$raw/');
  }
}
