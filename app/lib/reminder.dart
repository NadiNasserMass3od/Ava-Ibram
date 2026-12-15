import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class ReminderSettings {
  const ReminderSettings({required this.enabled, required this.hour, required this.minute});

  final bool enabled;
  final int hour;
  final int minute;

  String get label => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  ReminderSettings copyWith({bool? enabled, int? hour, int? minute}) => ReminderSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );
}

class ReminderStore {
  static const _enabledKey = 'reminder_enabled';
  static const _hourKey = 'reminder_hour';
  static const _minuteKey = 'reminder_minute';

  static Future<ReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReminderSettings(
      enabled: prefs.getBool(_enabledKey) ?? false,
      hour: prefs.getInt(_hourKey) ?? 19,
      minute: prefs.getInt(_minuteKey) ?? 0,
    );
  }

  static Future<void> save(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, settings.enabled);
    await prefs.setInt(_hourKey, settings.hour);
    await prefs.setInt(_minuteKey, settings.minute);
  }

  /// بيتشال مع الخروج، زي أي إعداد تاني على الجهاز
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enabledKey);
    await prefs.remove(_hourKey);
    await prefs.remove(_minuteKey);
  }
}

/// تذكير يومي محلي (مش من السيرفر) — أندرويد بس.
/// الويب والآيفون بيتجاهلوه بالكامل من غير ما يحصل أي خطأ.
class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static const int _id = 7301;
  static const String _channelId = 'visit_reminders';
  static bool _ready = false;

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> init() async {
    if (!supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        _channelId,
        'تذكير الافتقاد',
        description: 'تذكير يومي بالأماكن اللي لسه ما اتفتدتش',
        importance: Importance.defaultImportance,
      ));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// إذن الإشعارات (أندرويد ١٣+). بيرجع true لو مسموح.
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    if (!_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      // أندرويد أقدم من ١٣ بيرجع null لأن مفيش إذن أصلاً
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasPermission() async {
    if (!supported || !_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final enabled = await android?.areNotificationsEnabled();
      return enabled ?? false;
    } catch (_) {
      return false;
    }
  }

  /// إشعار تجريبي فوري، عشان يتأكد إن الإذن والقناة شغالين
  static Future<void> showNow({required String campaignName}) async {
    if (!supported || !_ready) return;
    try {
      await _plugin.show(
        id: _id,
        title: 'تذكير الافتقاد شغال',
        body: 'ده إشعار تجريبي. التذكير اليومي هيمشي على الوقت اللي اخترته.',
        notificationDetails: _details,
      );
    } catch (_) {}
  }

  /// بيعيد جدولة التذكير بالوقت والعدد اللي التطبيق عرفه دلوقتي.
  /// لو خلصت كل الأماكن، بيلغي التذكير.
  static Future<void> schedule({
    required ReminderSettings settings,
    required int placesLeft,
    required String campaignName,
  }) async {
    if (!supported || !_ready) return;
    try {
      if (!settings.enabled || placesLeft <= 0) {
        await cancel();
        return;
      }
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, settings.hour, settings.minute);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));

      await _plugin.zonedSchedule(
        id: _id,
        title: 'افتقاد لسه',
        body: placesLeft == 1
            ? 'فاضل مكان واحد في افتقاد «$campaignName». افتح البرنامج وكمّل.'
            : 'فاضل $placesLeft أماكن في افتقاد «$campaignName». افتح البرنامج وكمّل.',
        scheduledDate: when,
        notificationDetails: _details,
        // تقريبي مقصود: مش بنطلب صلاحية exact alarm، والجدولة بتفضل شغالة بعد قفل التطبيق
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        // يتكرر كل يوم على نفس الوقت
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'reminder',
      );
    } catch (_) {
      // لو الجدولة فشلت، التطبيق يكمل عادي
    }
  }

  static Future<void> cancel() async {
    if (!supported) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'تذكير الافتقاد',
      channelDescription: 'تذكير يومي بالأماكن اللي لسه ما اتفتدتش',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );
}
