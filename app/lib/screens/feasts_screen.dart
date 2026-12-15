import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../reminder.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// الأعياد: أعياد ميلاد الخدام والأمناء، اللي عيده النهاردة فوق،
/// وتذكير يومي للأمين بتشغيل/إيقاف ووقت.
class FeastsScreen extends StatefulWidget {
  const FeastsScreen({super.key, required this.session});
  final Session session;

  @override
  State<FeastsScreen> createState() => _FeastsScreenState();
}

class _FeastsScreenState extends State<FeastsScreen> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  Object? _error;
  FeastReminderSettings _reminder = const FeastReminderSettings();

  @override
  void initState() {
    super.initState();
    _load();
    _loadReminder();
  }

  Future<void> _loadReminder() async {
    final s = await FeastReminderStore.load();
    if (mounted) setState(() => _reminder = s);
  }

  Future<void> _applyReminder(FeastReminderSettings next) async {
    setState(() => _reminder = next);
    await FeastReminderStore.save(next);
    if (next.enabled && !kIsWeb) {
      final ok = await ReminderService.requestPermission();
      if (!ok && mounted) {
        showInfo(context, 'محتاج إذن الإشعارات من إعدادات الموبايل عشان التذكير يشتغل');
      }
    }
    await FeastReminderService.schedule(next);
    if (mounted) showInfo(context, next.enabled ? 'التذكير بقى على ${next.label}' : 'التذكير اتوقف');
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _reminder.hour, minute: _reminder.minute),
    );
    if (picked == null) return;
    await _applyReminder(_reminder.copyWith(hour: picked.hour, minute: picked.minute));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.get('/api/admin/birthdays');
      final list = (res['birthdays'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _rows = list.map((e) => (e as Map).cast<String, dynamic>()).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  DateTime? _birth(Map<String, dynamic> row) {
    final raw = '${row['birth_date'] ?? ''}'.split('T').first;
    return DateTime.tryParse(raw);
  }

  /// عيده النهاردة: نفس اليوم والشهر
  List<Map<String, dynamic>> get _today {
    final now = DateTime.now();
    return _rows.where((r) {
      final b = _birth(r);
      return b != null && b.day == now.day && b.month == now.month;
    }).toList();
  }

  /// اللي جاي خلال الشهر ده (من غير النهاردة)
  List<Map<String, dynamic>> get _thisMonth {
    final now = DateTime.now();
    return _rows.where((r) {
      final b = _birth(r);
      return b != null && b.month == now.month && b.day > now.day;
    }).toList();
  }

  Map<int, List<Map<String, dynamic>>> get _byMonth {
    final map = <int, List<Map<String, dynamic>>>{};
    for (final r in _rows) {
      final b = _birth(r);
      if (b == null) continue;
      map.putIfAbsent(b.month, () => []).add(r);
    }
    return map;
  }

  Future<void> _greet(Map<String, dynamic> row) async {
    final phone = '${row['phone'] ?? ''}'.trim();
    if (phone.isEmpty) {
      showInfo(context, 'مفيش رقم تليفون مسجل لـ${row['name']}');
      return;
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final intl = digits.startsWith('0') ? '20${digits.substring(1)}' : digits;
    final text = Uri.encodeComponent('كل سنة وانت طيب يا ${row['name']}، عقبال سنين كتير.');
    final ok = await launchUrl(Uri.parse('https://wa.me/$intl?text=$text'), mode: LaunchMode.externalApplication);
    if (!ok && mounted) showError(context, 'مش قادر يفتح واتساب على الجهاز ده');
  }

  String _date(Map<String, dynamic> row) {
    final b = _birth(row);
    if (b == null) return '—';
    return '${b.day.toString().padLeft(2, '0')} ${_months[b.month - 1]}';
  }

  String _role(Map<String, dynamic> row) {
    switch ('${row['role'] ?? ''}') {
      case 'branch_admin':
        return 'أمين فرع';
      case 'service_admin':
        return 'أمين خدمة';
      case 'priest':
        return 'كاهن';
      default:
        return 'خادم';
    }
  }

  Widget _personRow(Map<String, dynamic> row, {bool celebrate = false}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: celebrate ? context.goldInkColor.withValues(alpha: 0.10) : null,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: (celebrate ? context.goldInkColor : context.brandColor).withValues(alpha: 0.15),
          child: Icon(
            celebrate ? Icons.cake : Icons.person_outline,
            color: celebrate ? context.goldInkColor : context.brandColor,
          ),
        ),
        title: Text('${row['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${_role(row)} · عيده ${_date(row)}${'${row['phone'] ?? ''}'.isEmpty ? '' : ' · ${row['phone']}'}',
          style: const TextStyle(fontSize: AppFontSize.caption),
        ),
        trailing: celebrate
            ? TextButton.icon(
                onPressed: () => _greet(row),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('باركله'),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الأعياد')),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorView(error: _error!, onRetry: _load);

    final today = _today;
    final month = _thisMonth;
    final byMonth = _byMonth;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('تذكير الأعياد'),
                  subtitle: Text(
                    ReminderService.supported
                        ? 'إشعار كل يوم الساعة ${_reminder.label}'
                        : 'الإشعارات على الموبايل بس',
                    style: const TextStyle(fontSize: AppFontSize.caption),
                  ),
                  value: _reminder.enabled,
                  onChanged: ReminderService.supported
                      ? (v) => _applyReminder(_reminder.copyWith(enabled: v))
                      : null,
                ),
                if (ReminderService.supported && _reminder.enabled)
                  ListTile(
                    leading: const Icon(Icons.schedule),
                    title: const Text('وقت الإشعار'),
                    subtitle: Text(_reminder.label),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: _pickTime,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'عيد النهاردة',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: AppFontSize.title,
              color: context.brandColor,
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 8),
          if (today.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'مفيش حد عيده النهاردة.',
                  style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                ),
              ),
            )
          else
            for (final row in today) _personRow(row, celebrate: true),
          if (month.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('باقي الشهر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title, color: context.brandColor, decoration: TextDecoration.none)),
            const SizedBox(height: 8),
            for (final row in month) _personRow(row),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          Text('كل الأعياد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title, color: context.brandColor)),
          const SizedBox(height: 8),
          if (_rows.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'مفيش تواريخ ميلاد مسجلة لسه.\nكل خادم يقدر يدخل تاريخ ميلاده من «بياناتي».',
                  style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                ),
              ),
            )
          else
            // كل شهر بعنوانه وتحته أعياده ظاهرة على طول — من غير طي
            for (final m in (byMonth.keys.toList()..sort())) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                child: Row(
                  children: [
                    Icon(Icons.calendar_month_outlined, size: AppIconSize.inline, color: context.brandColor),
                    const SizedBox(width: 6),
                    Text(_months[m - 1], style: TextStyle(fontWeight: FontWeight.bold, color: context.brandColor, decoration: TextDecoration.none)),
                    const SizedBox(width: 6),
                    Text(
                      '(${byMonth[m]!.length})',
                      style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                    ),
                  ],
                ),
              ),
              for (final row in byMonth[m]!) _personRow(row),
            ],
        ],
      ),
    );
  }
}
