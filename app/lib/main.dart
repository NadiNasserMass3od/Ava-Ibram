import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/owner_home_screen.dart';
import 'reminder.dart';
import 'session.dart';
import 'theme.dart';
import 'theme_mode.dart';

// للتجربة والمراجعة بس: دخول تلقائي لو البناء اتعمل بـ--dart-define=DEMO_USER=...
const _demoUser = String.fromEnvironment('DEMO_USER');
const _demoPass = String.fromEnvironment('DEMO_PASS');
const _forceDark = bool.fromEnvironment('FORCE_DARK');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = await Session.load();
  if (!session.isLoggedIn && _demoUser.isNotEmpty) {
    try {
      await session.signIn(_demoUser, _demoPass);
    } catch (_) {
      // لو الدخول التلقائي فشل، بنكمّل عادي على شاشة الدخول
    }
  }
  // التذكير المحلي على أندرويد؛ على الويب والآيفون بيرجع فوراً من غير حاجة
  await ReminderService.init();
  final themeMode = await ThemeModeController.load();
  runApp(AppRoot(session: session, themeMode: themeMode));
}

class AppRoot extends StatelessWidget {
  const AppRoot({super.key, required this.session, required this.themeMode});

  final Session session;
  final ThemeModeController themeMode;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeMode,
      builder: (context, _) => MaterialApp(
      title: 'خدمة أنبا إبرام',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      // الوضع الغامق جاهز، وهيتفتح بعد ما الشاشات تتظبط عليه
      themeMode: _forceDark ? ThemeMode.dark : themeMode.mode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AnimatedBuilder(
        animation: session,
        builder: (context, _) {
          final user = session.user;
          if (user == null) return LoginScreen(session: session);
          if (user.mustChangePassword) {
            return ChangePasswordScreen(session: session, forced: true);
          }
          // المالك ليه لوحته، والباقي على شاشات الخادم/الأمين
          if (user.role == 'owner') {
            return OwnerHomeScreen(key: ValueKey('owner-${user.id}'), session: session);
          }
          return HomeScreen(key: ValueKey('home-${user.id}'), session: session);
        },
      ),
      ),
    );
  }
}
