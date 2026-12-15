import 'package:flutter/material.dart';

/// نظام التصميم: ألوان الخدمة، الخطوط، وأشكال الكروت والأزرار.
/// الفاتح والغامق الاتنين متعرّفين هنا، والتبديل بينهم من الإعدادات.
class AppPalette {
  static const brand = Color(0xFF14655A); // أخضر مائل للأزرق — لون الخدمة
  static const brandDeep = Color(0xFF0B3F38);
  static const gold = Color(0xFFC9A227); // للتمييز والتقدّم
  static const ink = Color(0xFF12211E);
  static const paper = Color(0xFFF6F8F6);
  static const surfaceDark = Color(0xFF101A18);
  static const surfaceDarkAlt = Color(0xFF172523);
  static const danger = Color(0xFFC0392B);
  static const warning = Color(0xFFD68910);
}

ThemeData buildLightTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppPalette.brand,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppPalette.brand,
    secondary: AppPalette.gold,
    surface: Colors.white,
  );
  return _base(scheme);
}

ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppPalette.brand,
    brightness: Brightness.dark,
  ).copyWith(
    primary: const Color(0xFF5FCFBB),
    secondary: AppPalette.gold,
    surface: AppPalette.surfaceDarkAlt,
  );
  return _base(scheme).copyWith(
    scaffoldBackgroundColor: AppPalette.surfaceDark,
    cardTheme: CardThemeData(
      color: AppPalette.surfaceDarkAlt,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppPalette.surfaceDark,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
  );
}

ThemeData _base(ColorScheme scheme) {
  final light = scheme.brightness == Brightness.light;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: light ? AppPalette.paper : AppPalette.surfaceDark,
    splashFactory: InkSparkle.splashFactory,
    cardTheme: CardThemeData(
      color: light ? Colors.white : AppPalette.surfaceDarkAlt,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: light ? AppPalette.paper : AppPalette.surfaceDark,
      foregroundColor: light ? AppPalette.ink : Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: light ? AppPalette.ink : Colors.white,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : AppPalette.surfaceDarkAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide.none,
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
  );
}
