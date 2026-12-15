import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class ReminderSettings {
  const ReminderSettings({
    required this.enabled,
    required this.hour,
    required this.minute,
    this.weekdays = allWeekdays,
  });

  /// أيام الأسبوع بأرقام DateTime (١ = الاتنين … ٧ = الحد)
  static const Set<int> allWeekdays = {1, 2, 3, 4, 5, 6, 7};

  final bool enabled;
  final int hour;
  final int minute;

  /// الأيام اللي الإشعار بيوصل فيها. الافتراضي كل يوم.
  final Set<int> weekdays;

  String get label => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  bool get isEveryDay => weekdays.length == 7;

  ReminderSettings copyWith({bool? enabled, int? hour, int? minute, Set<int>? weekdays}) => ReminderSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        weekdays: weekdays ?? this.weekdays,
      );
}

/// أسماء الأيام بالعربي، مرتبة من السبت للجمعة زي عُرف الخدمة
const List<MapEntry<int, String>> kWeekdayNames = [
  MapEntry(6, 'السبت'),
  MapEntry(7, 'الحد'),
  MapEntry(1, 'الاتنين'),
  MapEntry(2, 'التلات'),
  MapEntry(3, 'الأربع'),
  MapEntry(4, 'الخميس'),
  MapEntry(5, 'الجمعة'),
];

class ReminderStore {
  static const _enabledKey = 'reminder_enabled';
  static const _hourKey = 'reminder_hour';
  static const _minuteKey = 'reminder_minute';
  static const _weekdaysKey = 'reminder_weekdays';

  static Future<ReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReminderSettings(
      enabled: prefs.getBool(_enabledKey) ?? false,
      hour: prefs.getInt(_hourKey) ?? 19,
      minute: prefs.getInt(_minuteKey) ?? 0,
      weekdays: _parseDays(prefs.getString(_weekdaysKey)),
    );
  }

  static Set<int> _parseDays(String? raw) {
    if (raw == null || raw.isEmpty) return ReminderSettings.allWeekdays;
    final days = raw
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    return days.isEmpty ? ReminderSettings.allWeekdays : days;
  }

  static Future<void> save(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, settings.enabled);
    await prefs.setInt(_hourKey, settings.hour);
    await prefs.setInt(_minuteKey, settings.minute);
    await prefs.setString(_weekdaysKey, (settings.weekdays.toList()..sort()).join(','));
  }

  /// بيتشال مع الخروج، زي أي إعداد تاني على الجهاز
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enabledKey);
    await prefs.remove(_hourKey);
    await prefs.remove(_minuteKey);
    await prefs.remove(_weekdaysKey);
  }
}

/// تذكير يومي محلي (مش من السيرفر) — أندرويد بس.
/// الويب والآيفون بيتجاهلوه بالكامل من غير ما يحصل أي خطأ.
class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  /// متاح لباقي الخدمات (تذكير الأعياد) عشان تستخدم نفس البلجن
  static FlutterLocalNotificationsPlugin get plugin => _plugin;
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
      final days = settings.weekdays.isEmpty ? ReminderSettings.allWeekdays : settings.weekdays;
      final body = placesLeft == 1
          ? 'لم يتم الافتقاد: مكان واحد في افتقاد «$campaignName». افتح البرنامج وكمّل.'
          : 'لم يتم الافتقاد: $placesLeft أماكن في افتقاد «$campaignName». افتح البرنامج وكمّل.';

      // إشعار لكل يوم مختار، وكل واحد متظبط على يوم الأسبوع بتاعه
      await cancel();
      for (final day in days) {
        var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, settings.hour, settings.minute);
        while (when.weekday != day || !when.isAfter(now)) {
          when = when.add(const Duration(days: 1));
        }
        await _plugin.zonedSchedule(
          id: _id + day,
          title: 'افتقاد لسه',
          body: body,
          scheduledDate: when,
          notificationDetails: _details,
          // تقريبي مقصود: مش بنطلب صلاحية exact alarm، والجدولة بتفضل شغالة بعد قفل التطبيق
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          // يتكرر أسبوعيًا على نفس اليوم والوقت
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          payload: 'reminder',
        );
      }
    } catch (_) {
      // لو الجدولة فشلت، التطبيق يكمل عادي
    }
  }

  static Future<void> cancel() async {
    if (!supported) return;
    for (var day = 1; day <= 7; day++) {
      try {
        await _plugin.cancel(id: _id + day);
      } catch (_) {}
    }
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

/// تذكير الأعياد: تشغيل/إيقاف + وقت، بيتحفظ على الجهاز
class FeastReminderSettings {
  const FeastReminderSettings({this.enabled = false, this.hour = 9, this.minute = 0});
  final bool enabled;
  final int hour;
  final int minute;

  FeastReminderSettings copyWith({bool? enabled, int? hour, int? minute}) =>
      FeastReminderSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  String get label {
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m ${hour < 12 ? 'ص' : 'م'}';
  }
}

class FeastReminderStore {
  static const _key = 'feast_reminder';

  static Future<FeastReminderSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const FeastReminderSettings();
      final parts = raw.split(':');
      return FeastReminderSettings(
        enabled: parts[0] == '1',
        hour: int.tryParse(parts[1]) ?? 9,
        minute: int.tryParse(parts[2]) ?? 0,
      );
    } catch (_) {
      return const FeastReminderSettings();
    }
  }

  static Future<void> save(FeastReminderSettings s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, '${s.enabled ? 1 : 0}:${s.hour}:${s.minute}');
    } catch (_) {}
  }
}

class FeastReminderService {
  static const int _id = 7401;
  static const String _channelId = 'feast_reminders';

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// إشعار يومي بوقت مختار: «افتح الأعياد وشوف مين عيده النهاردة»
  static Future<void> schedule(FeastReminderSettings settings) async {
    if (!supported) return;
    await ReminderService.init();
    try {
      final android = ReminderService.plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        _channelId,
        'تذكير الأعياد',
        description: 'إشعار كل يوم بأعياد الميلاد',
        importance: Importance.defaultImportance,
      ));
      await ReminderService.plugin.cancel(id: _id);
      if (!settings.enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, settings.hour, settings.minute);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await ReminderService.plugin.zonedSchedule(
        id: _id,
        title: 'الأعياد',
        body: 'افتح تبويب الأعياد وشوف مين عيده النهاردة وباركله.',
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'feast',
      );
    } catch (_) {
      // لو الجدولة فشلت، التطبيق يكمل عادي
    }
  }

  static Future<void> cancel() async {
    if (!supported) return;
    try {
      await ReminderService.plugin.cancel(id: _id);
    } catch (_) {}
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'تذكير الأعياد',
      channelDescription: 'إشعار كل يوم بأعياد الميلاد',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );
}
