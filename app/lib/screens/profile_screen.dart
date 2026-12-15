import 'package:flutter/material.dart';

import '../models.dart';
import '../reminder.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'change_password_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.session});
  final Session session;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ReminderSettings _reminder = const ReminderSettings(enabled: false, hour: 19, minute: 0);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadReminder();
  }

  Future<void> _loadReminder() async {
    if (!ReminderService.supported) return;
    final settings = await ReminderStore.load();
    if (mounted) setState(() => _reminder = settings);
  }

  /// بيجيب الافتقاد المفتوحة عشان يعرف فاضل كام مكان، وبعدين يظبط التذكير
  Future<void> _applyReminder(ReminderSettings settings) async {
    await ReminderStore.save(settings);
    if (mounted) setState(() => _reminder = settings);
    if (!settings.enabled) {
      await ReminderService.cancel();
      return;
    }
    int placesLeft = 0;
    String campaignName = '';
    try {
      final res = await widget.session.api.get('/api/home');
      final list = (res['campaigns'] as List?) ?? const [];
      if (list.isNotEmpty) {
        final campaign = Campaign.fromJson((list.first as Map).cast<String, dynamic>());
        placesLeft = campaign.placesLeft;
        campaignName = campaign.name;
      }
    } catch (_) {
      // من غير نت: بنسيب التذكير بالعدد اللي عرفه التطبيق آخر مرة
    }
    await ReminderService.schedule(
      settings: settings,
      placesLeft: placesLeft,
      campaignName: campaignName,
    );
  }

  Future<void> _toggleReminder(bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (value) {
        final granted = await ReminderService.requestPermission();
        if (!granted) {
          if (mounted) {
            showInfo(context, 'محتاج إذن الإشعارات من إعدادات الموبايل عشان التذكير يشتغل');
          }
          setState(() => _reminder = _reminder.copyWith(enabled: false));
          await _applyReminder(_reminder.copyWith(enabled: false));
          return;
        }
        await _applyReminder(_reminder.copyWith(enabled: true));
        if (mounted) showInfo(context, 'التذكير اتظبط على ${_reminder.label}');
      } else {
        await _applyReminder(_reminder.copyWith(enabled: false));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _reminder.hour, minute: _reminder.minute),
    );
    if (picked == null) return;
    final settings = _reminder.copyWith(hour: picked.hour, minute: picked.minute);
    await _applyReminder(settings);
    if (mounted) showInfo(context, 'التذكير بقى على ${settings.label}');
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user!;
    return Scaffold(
      appBar: AppBar(title: const Text('بياناتي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('الاسم'),
                  subtitle: Text(user.name),
                ),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('الصفة'),
                  subtitle: Text(user.roleLabel),
                ),
                ListTile(
                  leading: const Icon(Icons.church_outlined),
                  title: const Text('الفرع'),
                  subtitle: Text(user.branchName),
                ),
                if (user.phone != null && user.phone!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.call_outlined),
                    title: const Text('التليفون'),
                    subtitle: Text(user.phone!),
                  ),
              ],
            ),
          ),
          if (ReminderService.supported) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('تذكير يومي'),
                    subtitle: const Text('على الموبايل بس، لو لسه عندك أماكن ما اتفتدتش'),
                    value: _reminder.enabled,
                    onChanged: _busy ? null : _toggleReminder,
                  ),
                  if (_reminder.enabled)
                    ListTile(
                      leading: const Icon(Icons.alarm),
                      title: const Text('وقت التذكير'),
                      trailing: Text(_reminder.label, style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: _busy ? null : _pickTime,
                    ),
                  if (_reminder.enabled)
                    ListTile(
                      leading: const Icon(Icons.notification_add_outlined),
                      title: const Text('جرّب الإشعار دلوقتي'),
                      onTap: _busy
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await ReminderService.showNow(campaignName: '');
                              messenger.showSnackBar(const SnackBar(
                                content: Text('لو مفيش إشعار ظهر، راجع إذن الإشعارات في إعدادات الموبايل'),
                              ));
                            },
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.password),
              title: const Text('تغيير كلمة السر'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ChangePasswordScreen(session: widget.session),
              )),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('تثبيت التطبيق على الآيفون', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.subtitle)),
                  SizedBox(height: 8),
                  Text(
                    'افتح الموقع في Safari، اضغط زرار المشاركة، وبعدين «إضافة إلى الشاشة الرئيسية».',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('خروج'),
                  content: const Text('هيتمسح كل حاجة من الجهاز، والتذكير هيتلغي. متأكد؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('لا')),
                    FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('أيوه')),
                  ],
                ),
              );
              if (ok == true) {
                await ReminderService.cancel();
                await ReminderStore.clear();
                await widget.session.signOut();
                navigator.popUntil((route) => route.isFirst);
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('خروج'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ],
      ),
    );
  }
}
