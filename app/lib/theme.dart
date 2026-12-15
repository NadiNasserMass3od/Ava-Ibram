import 'package:flutter/material.dart';

/// نظام التصميم — الاتجاه التالت (غني وأنيق):
/// هيدر أخضر غامق متدرّج، ذهبي بارز، كروت بيضا فوق كريمي، وأرقام كبيرة.
/// كل حاجة بصرية بتتعرّف هنا مرة واحدة، والشاشات بتاخد منها بس.
class AppPalette {
  // الأخضر
  static const brand = Color(0xFF0B3F38); // الأخضر الغامق — لون الهيدر والأزرار النصية
  static const brandMid = Color(0xFF14655A); // نهاية التدرّج
  static const brandLight = Color(0xFF5FCFBB); // الأخضر في الوضع الغامق

  // الذهبي
  static const gold = Color(0xFFD4AF37); // الذهبي البارز (على الأخضر الغامق)
  static const goldInk = Color(0xFF9A7A16); // ذهبي غامق مقروء على الأبيض
  static const onGold = Color(0xFF241B00); // نص فوق الزرار الذهبي

  // الخلفيات والحبر
  static const ink = Color(0xFF0B3F38);
  static const paper = Color(0xFFF7F4EC); // كريمي
  static const surfaceDark = Color(0xFF0B1210);
  static const surfaceDarkAlt = Color(0xFF141C19);
  static const creamDarkInk = Color(0xFFF6F1E4);
  static const mutedLight = Color(0xFF6E7A72);
  static const mutedDark = Color(0xFFB3A98F);
  static const lineLight = Color(0xFFEDE4D2);
  static const lineDark = Color(0xFF2C332E);

  // ألوان الحالة
  static const danger = Color(0xFFC0392B);
  static const dangerDark = Color(0xFFFF8A80);
  static const warning = Color(0xFFB9770E);
  static const warningDark = Color(0xFFE0A33A);
  static const success = Color(0xFF1E7F52);
  static const successDark = Color(0xFF6FD3A0);
}

/// مقياس النصوص: مفيش مقاس برّه القائمة دي.
class AppFontSize {
  static const display = 22.0; // عنوان الشاشة الكبير
  static const appBar = 19.0; // عنوان الشريط العلوي
  static const stat = 18.0; // أرقام متوسطة
  static const title = 16.0; // عنوان كارت أو قسم
  static const subtitle = 14.0; // سطر تفاصيل مهم
  static const body = 13.0; // نص عادي
  static const caption = 12.0; // نص مساعد
  static const micro = 11.0; // ليبل صغير (شرايط، تاجات)
}

/// المسافات: ٢ / ٤ / ٨ / ١٢ / ١٦ / ٢٤ / ٣٢
class AppSpace {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// الحواف: كارت ١٨، حقل ١٤، زرار ١٦، شرايط دايرية
class AppRadius {
  static const card = 18.0;
  static const field = 14.0;
  static const button = 16.0;
  static const pill = 999.0;
}

/// مقاسات الأيقونات
class AppIconSize {
  static const inline = 18.0;
  static const normal = 22.0;
  static const large = 28.0;
  static const hero = 40.0;
}

/// ستايلات نص جاهزة
class AppText {
  static const display = TextStyle(fontSize: AppFontSize.display, fontWeight: FontWeight.w700, height: 1.25);
  static const title = TextStyle(fontSize: AppFontSize.title, fontWeight: FontWeight.w700, height: 1.3);
  static const subtitle = TextStyle(fontSize: AppFontSize.subtitle, fontWeight: FontWeight.w600, height: 1.35);
  static const body = TextStyle(fontSize: AppFontSize.body, height: 1.5);
  static const caption = TextStyle(fontSize: AppFontSize.caption, height: 1.5);
  static const micro = TextStyle(fontSize: AppFontSize.micro, fontWeight: FontWeight.w600, height: 1.4);

  /// رقم كبير: نفس المقاس في كل الشاشات، بأرقام ثابتة العرض
  static const number = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const numberSmall = TextStyle(
    fontSize: AppFontSize.stat,
    fontWeight: FontWeight.w700,
    height: 1.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// تدرّج الهيدر — أخضر غامق، هوية الاتجاه التالت
const LinearGradient kBrandGradient = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: [AppPalette.brand, AppPalette.brandMid],
);

ThemeData buildLightTheme() => _base(Brightness.light);
ThemeData buildDarkTheme() => _base(Brightness.dark);

ThemeData _base(Brightness brightness) {
  final light = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppPalette.brand,
    brightness: brightness,
  ).copyWith(
    primary: light ? AppPalette.brand : AppPalette.brandLight,
    onPrimary: light ? Colors.white : const Color(0xFF04231E),
    secondary: AppPalette.gold,
    onSecondary: AppPalette.onGold,
    surface: light ? Colors.white : AppPalette.surfaceDarkAlt,
    onSurface: light ? AppPalette.ink : AppPalette.creamDarkInk,
    onSurfaceVariant: light ? AppPalette.mutedLight : AppPalette.mutedDark,
    outline: light ? const Color(0xFFA9B3AD) : const Color(0xFF8C9488),
    outlineVariant: light ? AppPalette.lineLight : AppPalette.lineDark,
    error: light ? AppPalette.danger : AppPalette.dangerDark,
  );
  final bg = light ? AppPalette.paper : AppPalette.surfaceDark;
  final card = light ? Colors.white : AppPalette.surfaceDarkAlt;
  final ink = light ? AppPalette.ink : AppPalette.creamDarkInk;
  final line = light ? AppPalette.lineLight : AppPalette.lineDark;

  final cardShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'PlexArabic',
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    splashFactory: InkSparkle.splashFactory,
    iconTheme: IconThemeData(size: AppIconSize.normal, color: ink.withValues(alpha: 0.88)),
    primaryIconTheme: const IconThemeData(size: AppIconSize.normal, color: Colors.white),
    textTheme: TextTheme(
      displaySmall: AppText.display.copyWith(color: ink),
      headlineSmall: AppText.display.copyWith(color: ink),
      titleLarge: AppText.display.copyWith(color: ink),
      titleMedium: AppText.title.copyWith(color: ink),
      titleSmall: AppText.subtitle.copyWith(color: ink),
      bodyLarge: AppText.subtitle.copyWith(color: ink),
      bodyMedium: AppText.body.copyWith(color: ink),
      bodySmall: AppText.caption.copyWith(color: scheme.onSurfaceVariant),
      labelLarge: AppText.subtitle.copyWith(color: ink),
      labelMedium: AppText.caption.copyWith(color: ink),
      labelSmall: AppText.micro.copyWith(color: scheme.onSurfaceVariant),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 2,
      shadowColor: light ? const Color(0x14000000) : const Color(0x99000000),
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: cardShape.copyWith(side: BorderSide(color: light ? line : line.withValues(alpha: 0.7))),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: ink, size: AppIconSize.normal),
      titleTextStyle: TextStyle(
        fontFamily: 'PlexArabic',
        fontSize: AppFontSize.appBar,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : AppPalette.surfaceDarkAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.m),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: AppFontSize.body),
      hintStyle: TextStyle(color: scheme.outline, fontSize: AppFontSize.body),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
        backgroundColor: AppPalette.gold,
        foregroundColor: AppPalette.onGold,
        disabledBackgroundColor: AppPalette.gold.withValues(alpha: 0.45),
        disabledForegroundColor: AppPalette.onGold.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: const TextStyle(fontFamily: 'PlexArabic', fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.55)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: const TextStyle(fontFamily: 'PlexArabic', fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
        foregroundColor: scheme.primary,
        textStyle: const TextStyle(fontFamily: 'PlexArabic', fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppPalette.gold,
      foregroundColor: AppPalette.onGold,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      extendedTextStyle: const TextStyle(fontFamily: 'PlexArabic', fontSize: 14, fontWeight: FontWeight.w700),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
      side: BorderSide(color: line),
      backgroundColor: card,
      selectedColor: light ? AppPalette.brand : AppPalette.brandLight,
      labelStyle: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: ink),
      secondaryLabelStyle: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: light ? Colors.white : const Color(0xFF04231E)),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.xs),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.xs),
      iconColor: AppPalette.brand,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: light ? AppPalette.brand : AppPalette.surfaceDarkAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
      contentTextStyle: const TextStyle(fontFamily: 'PlexArabic', fontSize: 14, color: Colors.white),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      titleTextStyle: AppText.title.copyWith(color: ink),
      contentTextStyle: AppText.body.copyWith(color: ink),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: AppSpace.l),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
  );
}
