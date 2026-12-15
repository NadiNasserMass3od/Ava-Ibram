import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اختيار الوضع (غامق/نهاري/حسب التليفون) — بيتحفظ على الجهاز
/// وبيطغى على إعداد التليفون لما المستخدم يختار حاجة بنفسه.
class ThemeModeController extends ChangeNotifier {
  ThemeModeController._(this._mode);

  /// آخر نسخة اتحمّلت — شاشة الضبط بتوصلها من هنا
  static ThemeModeController? current;

  static const _key = 'theme_mode';
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// الافتراضي: حسب التليفون
  static Future<ThemeModeController> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      current = ThemeModeController._(_parse(saved));
    } catch (_) {
      current ??= ThemeModeController._(ThemeMode.system);
    }
    return current!;
  }

  static ThemeMode _parse(String? value) {
    switch (value) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  String get _raw {
    switch (_mode) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
    }
  }

  Future<void> set(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, _raw);
    } catch (_) {
      // لو الحفظ فشل، الاختيار بيفضل شغال في الجلسة دي
    }
  }

  /// التوجل بتاع «الوضع الغامق»: بيقلب بين غامق ونهاري
  Future<void> toggleDark(bool dark) => set(dark ? ThemeMode.dark : ThemeMode.light);

  bool get isDarkSelected => _mode == ThemeMode.dark;
  bool get isLightSelected => _mode == ThemeMode.light;
  bool get isSystem => _mode == ThemeMode.system;
}
