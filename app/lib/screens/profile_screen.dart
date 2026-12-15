import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../reminder.dart';
import '../session.dart';
import '../theme.dart';
import '../theme_mode.dart';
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

  /// بيجيب الافتقاد المفتوحة عشان يعرف كام مكان لسه، وبعدين يظبط التذكير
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

  /// تعديل بياناتي: الاسم، اسم الدخول، التليفون (كلمة السر ليها شاشة لوحدها)
  Future<void> _editProfile() async {
    final user = widget.session.user;
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.name);
    final userCtrl = TextEditingController(text: user.username);
    final phoneCtrl = TextEditingController(text: user.phone ?? '');
    final birthCtrl = TextEditingController(text: user.birthDate ?? '');
    final confessionCtrl = TextEditingController(text: user.fatherOfConfession ?? '');
    final countryCtrl = TextEditingController(text: user.country ?? '');
    final collegeCtrl = TextEditingController(text: user.college ?? '');
    final yearCtrl = TextEditingController(text: user.studyYear ?? '');
    final formKey = GlobalKey<FormState>();
    const gap = SizedBox(height: 16);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل بياناتي'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'اكتب الاسم' : null,
                ),
                gap,
                TextFormField(
                  controller: userCtrl,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'اسم الدخول'),
                  validator: (v) {
                    final value = (v ?? '').trim().toLowerCase();
                    if (value.isEmpty) return 'اكتب اسم الدخول';
                    if (!RegExp(r'^[a-z0-9._-]{3,40}$').hasMatch(value)) {
                      return 'حروف إنجليزي وأرقام بس، ٣ حروف على الأقل';
                    }
                    return null;
                  },
                ),
                gap,
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'التليفون'),
                ),
                gap,
                StatefulBuilder(
                  builder: (ctx2, setLocal) => BirthDateField(
                    value: birthCtrl.text,
                    onChanged: (iso) => setLocal(() => birthCtrl.text = iso),
                  ),
                ),
                gap,
                TextFormField(
                  controller: confessionCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'أب الاعتراف'),
                ),
                gap,
                TextFormField(
                  controller: countryCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'البلد'),
                ),
                gap,
                TextFormField(
                  controller: collegeCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'الكلية'),
                ),
                gap,
                TextFormField(
                  controller: yearCtrl,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(labelText: 'السنة الدراسية'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;

    // بنبعت اللي اتغيّر بس — الحقل اللي زي ما هو مش تغيير
    final body = <String, dynamic>{};
    final newName = nameCtrl.text.trim();
    final newUsername = userCtrl.text.trim().toLowerCase();
    final newPhone = phoneCtrl.text.trim();
    final newBirth = birthCtrl.text.trim();
    final newConfession = confessionCtrl.text.trim();
    final newCountry = countryCtrl.text.trim();
    final newCollege = collegeCtrl.text.trim();
    final newYear = yearCtrl.text.trim();

    if (newName != user.name) body['name'] = newName;
    if (newUsername != user.username.toLowerCase()) body['username'] = newUsername;
    if (newPhone != (user.phone ?? '')) body['phone'] = newPhone;
    if (newBirth != (user.birthDate ?? '')) body['birth_date'] = newBirth;
    if (newConfession != (user.fatherOfConfession ?? '')) body['father_of_confession'] = newConfession;
    if (newCountry != (user.country ?? '')) body['country'] = newCountry;
    if (newCollege != (user.college ?? '')) body['college'] = newCollege;
    if (newYear != (user.studyYear ?? '')) body['study_year'] = newYear;

    if (body.isEmpty) {
      showInfo(context, 'مفيش تعديلات');
      return;
    }

    try {
      final res = await widget.session.api.post('/api/me', body);
      final updated = (res['user'] as Map?)?.cast<String, dynamic>();
      if (updated != null) await widget.session.applyUser(updated);
      if (!mounted) return;
      setState(() {});
      showInfo(context, res['unchanged'] == true ? 'مفيش تعديلات' : 'بياناتك اتعدلت');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// اختيار أيام الأسبوع اللي الإشعار يوصّل فيها
  Future<void> _toggleDay(int day, bool on) async {
    final next = Set<int>.from(_reminder.weekdays);
    if (on) {
      next.add(day);
    } else {
      if (next.length <= 1) {
        showInfo(context, 'لازم تختار يوم واحد على الأقل');
        return;
      }
      next.remove(day);
    }
    await _applyReminder(_reminder.copyWith(weekdays: next));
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
                  title: const Text('اسم الدخول'),
                  subtitle: Text(ltr(user.username)),
                ),
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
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
                    subtitle: Text(ltr(user.phone!)),
                  ),
                if (user.birthDate != null && user.birthDate!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.cake_outlined),
                    title: const Text('تاريخ الميلاد'),
                    subtitle: Text(ltr(plainDate(user.birthDate!))),
                  ),
                if (user.country != null && user.country!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.public),
                    title: const Text('البلد'),
                    subtitle: Text(user.country!),
                  ),
                if (user.fatherOfConfession != null && user.fatherOfConfession!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.church_outlined),
                    title: const Text('أب الاعتراف'),
                    subtitle: Text(user.fatherOfConfession!),
                  ),
                if (user.college != null && user.college!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.school_outlined),
                    title: const Text('الكلية'),
                    subtitle: Text(user.college!),
                  ),
                if (user.studyYear != null && user.studyYear!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('السنة الدراسية'),
                    subtitle: Text(user.studyYear!),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('تذكير يومي'),
                    subtitle: const Text('على الموبايل بس، لو لسه عندك أماكن ما اتفتدتش'),
                    value: _reminder.enabled,
                    onChanged: (_busy || !ReminderService.supported) ? null : _toggleReminder,
                  ),
                  if (_reminder.enabled)
                    ListTile(
                      leading: const Icon(Icons.alarm),
                      title: const Text('وقت التذكير'),
                      trailing: Text(_reminder.label, style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: _busy ? null : _pickTime,
                    ),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('أيام الإشعار', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(
                            _reminder.isEveryDay ? 'كل يوم' : 'الأيام المختارة بس',
                            style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final day in kWeekdayNames)
                                Builder(builder: (context) {
                                  final on = _reminder.weekdays.contains(day.key);
                                  return FilterChip(
                                    label: Text(day.value),
                                    selected: on,
                                    onSelected: _busy ? null : (v) => _toggleDay(day.key, v),
                                    showCheckmark: false,
                                    selectedColor: context.scheme.primary,
                                    backgroundColor: context.scheme.surface,
                                    side: BorderSide(color: on ? context.scheme.primary : context.hairline),
                                    labelStyle: TextStyle(
                                      fontSize: AppFontSize.caption,
                                      fontWeight: on ? FontWeight.bold : FontWeight.normal,
                                      color: on ? Colors.white : context.scheme.onSurface,
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ],
                      ),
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
          const SizedBox(height: 12),
          _ThemeCard(),
          // تذكير أعياد الميلاد: للأمين/الخادم بس — المالك ملوش صلاحية يشوف أعياد حد
          if (const ['branch_admin', 'servant'].contains(widget.session.user?.role)) ...[
            const SizedBox(height: 12),
            const _FeastReminderCard(),
          ],
          const SizedBox(height: 12),
          const _ContactCard(),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('تعديل بياناتي'),
              subtitle: const Text('الاسم، الدخول، الميلاد، التليفون، البلد، أب الاعتراف، الكلية، السنة'),
              trailing: const Icon(Icons.chevron_left),
              onTap: _editProfile,
            ),
          ),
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


/// الوضع الغامق/النهاري/حسب التليفون — الاختيار بيتحفظ على الجهاز
class _ThemeCard extends StatelessWidget {
  /// زرار اختيار الوضع: المختار خلفية أساسية ونص أبيض، وغير المختار حد واضح ونص غامق
  Widget _modeButton(
    BuildContext context,
    ThemeModeController controller,
    String label,
    ThemeMode mode,
    bool selected,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.field),
        onTap: selected ? null : () => controller.set(mode),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? context.scheme.primary : context.scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.field),
            border: Border.all(color: selected ? context.scheme.primary : context.hairline, width: selected ? 2 : 1),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppFontSize.caption,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              color: selected ? Colors.white : context.scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ThemeModeController.current;
    if (controller == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.brightness_6_outlined, color: context.brandColor),
                  const SizedBox(width: 8),
                  const Text('الوضع', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                controller.isSystem ? 'دلوقتي ماشي على إعداد التليفون' : 'الاختيار ده بيطغى على إعداد التليفون',
                style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _modeButton(context, controller, 'نهاري', ThemeMode.light, controller.isLightSelected),
                  const SizedBox(width: 8),
                  _modeButton(context, controller, 'غامق', ThemeMode.dark, controller.isDarkSelected),
                  const SizedBox(width: 8),
                  _modeButton(context, controller, 'حسب التليفون', ThemeMode.system, controller.isSystem),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تواصل معايا — واتساب على شات صاحب البرنامج على طول
class _ContactCard extends StatelessWidget {
  const _ContactCard();

  static const _name = 'نادي ناصر';
  static const _phone = '01279187774';
  static const _waLink = 'https://wa.me/201279187774';

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.support_agent, color: context.brandColor),
                const SizedBox(width: 8),
                const Text('تواصل معايا', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
              ],
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: const Text(_name),
              subtitle: Directionality(
                textDirection: TextDirection.ltr,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(_phone),
                ),
              ),
            ),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: () async {
                final ok = await launchUrl(Uri.parse(_waLink), mode: LaunchMode.externalApplication);
                if (!ok && context.mounted) showError(context, 'مش قادر يفتح واتساب على الجهاز ده');
              },
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: const Text('افتح واتساب'),
            ),
            const SizedBox(height: 8),
            Text(
              'للمشاكل أو اقتراح تعديلات. اكتبلي وأنا أرد عليك.',
              style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}


/// تذكير أعياد الميلاد — في الضبط، وبيظهر للأمين بس
class _FeastReminderCard extends StatefulWidget {
  const _FeastReminderCard();

  @override
  State<_FeastReminderCard> createState() => _FeastReminderCardState();
}

class _FeastReminderCardState extends State<_FeastReminderCard> {
  FeastReminderSettings _reminder = const FeastReminderSettings();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await FeastReminderStore.load();
    if (mounted) setState(() => _reminder = s);
  }

  Future<void> _apply(FeastReminderSettings next) async {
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
    await _apply(_reminder.copyWith(hour: picked.hour, minute: picked.minute));
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.cake_outlined),
            title: const Text('تذكير أعياد الميلاد'),
            subtitle: Text(
              ReminderService.supported
                  ? 'إشعار كل يوم الساعة ${_reminder.label}'
                  : 'الإشعارات على الموبايل بس',
              style: const TextStyle(fontSize: AppFontSize.caption),
            ),
            value: _reminder.enabled,
            onChanged: ReminderService.supported
                ? (v) => _apply(_reminder.copyWith(enabled: v))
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
    );
  }
}
