import 'package:flutter/foundation.dart';

/// المكان الوحيد اللي بيتظبط فيه عنوان الـAPI.
///
/// في التطوير:
///   flutter run -d chrome --web-port 8080 --dart-define=API_BASE=http://127.0.0.1:8787
///   flutter run -d android --dart-define=API_BASE=http://10.0.2.2:8787
/// وفي البناء النهائي:
///   flutter build apk --dart-define=API_BASE=https://anba-abram-api.ACCOUNT.workers.dev
///   flutter build web --dart-define=API_BASE=https://anba-abram-api.ACCOUNT.workers.dev
class AppConfig {
  const AppConfig._();

  static const String _fromEnv = String.fromEnvironment('API_BASE');

  /// الافتراضي لو محدش حدد API_BASE: محاكي الأندرويد بيشوف الكمبيوتر على 10.0.2.2
  static String get apiBase {
    if (_fromEnv.isNotEmpty) return _fromEnv;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8787';
    }
    return 'http://127.0.0.1:8787';
  }

  /// البورت اللي بنشغل عليه نسخة الويب في التطوير (لازم يبقى في ALLOWED_ORIGINS)
  static const int webDevPort = 8080;
}
