import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/owner_home_screen.dart';
import 'reminder.dart';
import 'session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = await Session.load();
  // التذكير المحلي على أندرويد؛ على الويب والآيفون بيرجع فوراً من غير حاجة
  await ReminderService.init();
  runApp(AnbaApp(session: session));
}

class AnbaApp extends StatelessWidget {
  const AnbaApp({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'خدمة أنبا إبرام',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      // الوضع الغامق جاهز، وهيتفتح بعد ما الشاشات تتظبط عليه
      themeMode: ThemeMode.light,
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
    );
  }
}
