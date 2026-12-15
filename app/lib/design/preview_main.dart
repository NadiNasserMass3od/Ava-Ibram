// معاينة اتجاهات التصميم — شاشات وهمية للاختيار بس (مش بتتكلم مع الـAPI)
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const _dir = int.fromEnvironment('DIRECTION', defaultValue: 1);

void main() => runApp(const PreviewApp());

class PreviewApp extends StatelessWidget {
  const PreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = Uri.base.queryParameters['screen'] ?? 'login';
    final dark = Uri.base.queryParameters['dark'] == '1';
    final spec = DirSpec.of(_dir);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: spec.theme(dark),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()),
      home: screen == 'admin'
          ? MockAdminHome(spec: spec)
          : screen == 'places'
              ? MockPlaces(spec: spec)
              : MockLogin(spec: spec),
    );
  }
}

/// مواصفات اتجاه التصميم
class DirSpec {
  const DirSpec({
    required this.id,
    required this.name,
    required this.radius,
    required this.space,
    required this.header,
    required this.cardBorder,
    required this.shadow,
    required this.buttonStyle,
    required this.numbersBig,
    required this.goldDetail,
  });

  final int id;
  final String name;
  final double radius;
  final double space;
  final String header; // plain | band | gradient
  final bool cardBorder;
  final bool shadow;
  final String buttonStyle; // filled | gold
  final bool numbersBig;
  final bool goldDetail;

  static DirSpec of(int d) => d == 3 ? _c : d == 2 ? _b : _a;

  static const _a = DirSpec(
    id: 1,
    name: 'هادئ وكنسي',
    radius: 8,
    space: 16,
    header: 'plain',
    cardBorder: true,
    shadow: false,
    buttonStyle: 'filled',
    numbersBig: false,
    goldDetail: true,
  );

  static const _b = DirSpec(
    id: 2,
    name: 'حديث ونظيف',
    radius: 16,
    space: 20,
    header: 'band',
    cardBorder: false,
    shadow: true,
    buttonStyle: 'filled',
    numbersBig: false,
    goldDetail: false,
  );

  static const _c = DirSpec(
    id: 3,
    name: 'غني وأنيق',
    radius: 18,
    space: 20,
    header: 'gradient',
    cardBorder: false,
    shadow: true,
    buttonStyle: 'gold',
    numbersBig: true,
    goldDetail: true,
  );

  ThemeData theme(bool dark) {
    late final Color bg, card, ink, muted, primary, accent, line;
    if (id == 1) {
      bg = dark ? const Color(0xFF14120E) : const Color(0xFFFAF7F0);
      card = dark ? const Color(0xFF1D1A15) : Colors.white;
      ink = dark ? const Color(0xFFF2EDE2) : const Color(0xFF17342B);
      muted = dark ? const Color(0xFFA79E8C) : const Color(0xFF6B7B74);
      primary = dark ? const Color(0xFF8FBFAE) : const Color(0xFF17342B);
      accent = const Color(0xFFC9A227);
      line = dark ? const Color(0xFF33302A) : const Color(0xFFE6DFD0);
    } else if (id == 2) {
      bg = dark ? const Color(0xFF0E1514) : const Color(0xFFF4F6F5);
      card = dark ? const Color(0xFF18211F) : Colors.white;
      ink = dark ? const Color(0xFFF1F5F4) : const Color(0xFF11201D);
      muted = dark ? const Color(0xFF9FB0AC) : const Color(0xFF5C6F6A);
      primary = dark ? const Color(0xFF5FCFBB) : const Color(0xFF14655A);
      accent = const Color(0xFFC9A227);
      line = dark ? const Color(0xFF263331) : const Color(0xFFE2E8E6);
    } else {
      bg = dark ? const Color(0xFF0B1210) : const Color(0xFFF7F4EC);
      card = dark ? const Color(0xFF141C19) : Colors.white;
      ink = dark ? const Color(0xFFF6F1E4) : const Color(0xFF0B3F38);
      muted = dark ? const Color(0xFFB3A98F) : const Color(0xFF6E7A72);
      primary = dark ? const Color(0xFF5FCFBB) : const Color(0xFF0B3F38);
      accent = const Color(0xFFD4AF37);
      line = dark ? const Color(0xFF2C332E) : const Color(0xFFEDE4D2);
    }
    final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: dark ? Brightness.dark : Brightness.light).copyWith(
      primary: primary,
      onPrimary: dark ? const Color(0xFF04231E) : Colors.white,
      secondary: accent,
      surface: card,
      error: dark ? const Color(0xFFFF8A80) : const Color(0xFFC0392B),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: cardBorder ? BorderSide(color: line) : BorderSide.none,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'PlexArabic',
      textTheme: TextTheme(
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink),
        titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink),
        bodyMedium: TextStyle(fontSize: 13, height: 1.5, color: ink),
        bodySmall: TextStyle(fontSize: 12, height: 1.5, color: muted),
        labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: shadow ? 2 : 0,
        shadowColor: dark ? Colors.black : const Color(0x14000000),
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF16201D) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: primary, width: 1.6)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 50),
          backgroundColor: buttonStyle == 'gold' ? accent : primary,
          foregroundColor: buttonStyle == 'gold' ? const Color(0xFF241B00) : (dark ? const Color(0xFF04231E) : Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(id == 1 ? 6 : 999), side: BorderSide(color: line)),
        backgroundColor: card,
        labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink),
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: dark ? const Color(0xFF04231E) : Colors.white,
        elevation: shadow ? 3 : 0,
        extendedTextStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(id == 1 ? 10 : 16)),
      ),
    );
  }
}

/// شعار الخدمة: بيستعمل صورة الأيقونة لو حمّلت، وإلا بيرسم شعار بسيط
class _Logo extends StatelessWidget {
  const _Logo({required this.size, this.onDark = false});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final ring = onDark ? const Color(0xFFD4AF37) : const Color(0xFFC9A227);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF14655A),
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 3),
      ),
      child: Icon(Icons.church_outlined, color: Colors.white, size: size * 0.5),
    );
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset('assets/icon.png', width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
      ),
    );
  }
}

/// ألوان مساعدة للشاشات
class P {
  const P(this.spec, this.c);
  final DirSpec spec;
  final BuildContext c;

  ColorScheme get s => Theme.of(c).colorScheme;
  Color get primary => s.primary;
  Color get accent => s.secondary;
  Color get ink => Theme.of(c).textTheme.bodyMedium?.color ?? s.onSurface;
  Color get muted => s.onSurfaceVariant;
  Color get line => s.outlineVariant;
  Color get card => s.surface;
  double get r => spec.radius;
  double get sp => spec.space;
}

class MockLogin extends StatelessWidget {
  const MockLogin({super.key, required this.spec});
  final DirSpec spec;

  @override
  Widget build(BuildContext context) {
    final p = P(spec, context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(p.sp),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (spec.id == 3) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF0B3F38), Color(0xFF14655A)]),
                        borderRadius: BorderRadius.circular(p.r),
                      ),
                      child: Column(
                        children: [
                          const _Logo(size: 84, onDark: true),
                          const SizedBox(height: 12),
                          const Text('خدمة أنبا إبرام', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                          const SizedBox(height: 4),
                          Text('متابعة الأماكن والافتقاد', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85))),
                        ],
                      ),
                    ),
                    SizedBox(height: p.sp),
                  ] else ...[
                    const Center(child: _Logo(size: 92)),
                    const SizedBox(height: 12),
                    Text('خدمة أنبا إبرام', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.ink)),
                    const SizedBox(height: 4),
                    Text('دخول الخدام', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.muted)),
                    SizedBox(height: p.sp * 1.5),
                  ],
                  const TextField(decoration: InputDecoration(hintText: 'اسم المستخدم', prefixIcon: Icon(Icons.person_outline))),
                  const SizedBox(height: 12),
                  const TextField(obscureText: true, decoration: InputDecoration(hintText: 'كلمة السر', prefixIcon: Icon(Icons.lock_outline))),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () {}, child: const Text('دخول')),
                  const SizedBox(height: 12),
                  Text('لو مش عندك حساب، كلّم أمين الفرع.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.muted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MockAdminHome extends StatelessWidget {
  const MockAdminHome({super.key, required this.spec});
  final DirSpec spec;

  static const _sections = ['الخدام', 'الافتقادات', 'مسؤول كل مكان', 'الأماكن', 'الزيارات', 'الحضور', 'التقرير'];

  @override
  Widget build(BuildContext context) {
    final p = P(spec, context);
    final servants = [
      ['مينا جرجس', 'خدام', '01000000002'],
      ['بيتر سامي', 'خدام', '01000000003'],
      ['أمين فرع (تجريبي)', 'أمين فرع', '01000000000'],
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة فرع تجريبي — الجيزة'),
        actions: const [Padding(padding: EdgeInsets.only(left: 12), child: Icon(Icons.account_circle_outlined))],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(p.sp, 8, p.sp, 24),
        children: [
          if (spec.header == 'gradient')
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF0B3F38), Color(0xFF14655A)]),
                borderRadius: BorderRadius.circular(p.r),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أهلاً أمين الفرع', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text('فرع تجريبي — الجيزة', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85))),
                      ],
                    ),
                  ),
                  _bigStat(const Color(0xFFD4AF37), '5', 'أماكن'),
                  const SizedBox(width: 16),
                  _bigStat(const Color(0xFFD4AF37), '20', 'مخدومين'),
                ],
              ),
            )
          else if (spec.header == 'band')
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(p.r)),
              child: Row(
                children: [
                  Icon(Icons.church_outlined, color: p.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('أهلاً أمين الفرع · فرع تجريبي — الجيزة', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.ink)),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('أهلاً أمين الفرع', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.ink)),
                  const SizedBox(height: 2),
                  Text('فرع تجريبي — الجيزة', style: TextStyle(fontSize: 12, color: p.muted)),
                ],
              ),
            ),
          SizedBox(height: p.sp * 0.75),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _sections.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: i == 0 ? p.primary : p.card,
                    borderRadius: BorderRadius.circular(spec.id == 1 ? 6 : 999),
                    border: Border.all(color: i == 0 ? p.primary : p.line),
                  ),
                  child: Text(
                    _sections[i],
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: i == 0 ? Theme.of(context).colorScheme.onPrimary : p.ink),
                  ),
                ),
            ],
          ),
          SizedBox(height: p.sp * 0.75),
          for (final s in servants)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: p.primary.withValues(alpha: 0.10),
                        child: Icon(Icons.person_outline, color: p.primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s[0], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.ink)),
                            const SizedBox(height: 2),
                            Text('${s[1]} · ${s[2]}', style: TextStyle(fontSize: 12, color: p.muted)),
                          ],
                        ),
                      ),
                      Icon(Icons.more_vert, size: 20, color: p.muted),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('خادم جديد'),
      ),
    );
  }

  Widget _bigStat(Color color, String value, String label) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.85))),
      ],
    );
  }
}

class MockPlaces extends StatelessWidget {
  const MockPlaces({super.key, required this.spec});
  final DirSpec spec;

  @override
  Widget build(BuildContext context) {
    final p = P(spec, context);
    final places = [
      ['شقة تجريبية ١ — شارع النموذج', 'دور ٢ · شقة ٣ · ٤ مخدومين'],
      ['شقة تجريبية ٢ — شارع النموذج', 'دور ٣ · شقة ٧ · ٤ مخدومين'],
      ['شقة تجريبية ٥ — شارع المثال', 'دور ٢ · شقة ٦ · ٤ مخدومين'],
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('الأماكن')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(p.sp, 8, p.sp, 24),
        children: [
          if (spec.id == 3)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(p.r)),
              child: Row(
                children: [
                  const Icon(Icons.place_outlined, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text('5 أماكن على الفرع', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white))),
                  Text('20 مخدوم', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.9))),
                ],
              ),
            ),
          for (final pl in places)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: p.primary.withValues(alpha: 0.10),
                        child: Icon(Icons.home_outlined, color: p.primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pl[0], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.ink)),
                            const SizedBox(height: 2),
                            Text(pl[1], style: TextStyle(fontSize: 12, color: p.muted)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_left, size: 20, color: p.muted),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('مكان جديد'),
      ),
    );
  }
}
