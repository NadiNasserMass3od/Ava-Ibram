import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// الخدام والحسابات: إضافة خادم بكلمة سر مؤقتة، تعطيل/تشغيل، تصفير كلمة السر
class AdminServantsScreen extends StatefulWidget {
  const AdminServantsScreen({super.key, required this.session, this.section});
  final Session session;
  final String? section;

  @override
  State<AdminServantsScreen> createState() => _AdminServantsScreenState();
}

class _AdminServantsScreenState extends State<AdminServantsScreen> {
  List<ServantRow> _rows = const [];
  bool _loading = true;
  Object? _error;
  final _searchCtrl = TextEditingController();
  String _q = '';
  String _filter = 'الكل';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ServantRow> get _visible {
    final q = _q.trim().toLowerCase();
    return _rows.where((r) {
      final hit = q.isEmpty ||
          r.name.toLowerCase().contains(q) ||
          r.username.toLowerCase().contains(q) ||
          (r.phone ?? '').contains(q);
      if (!hit) return false;
      switch (_filter) {
        case 'خدام':
          return r.role == 'servant';
        case 'أمناء':
          return r.role == 'branch_admin' || r.role == 'service_admin';
        case 'موقوف':
          return !r.active;
        default:
          return true;
      }
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = widget.section == null ? '' : '?section=${widget.section}';
      final res = await widget.session.api.get('/api/admin/servants$q');
      final list = (res['servants'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _rows = list.map((e) => ServantRow.fromJson((e as Map).cast<String, dynamic>())).toList();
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

  Future<void> _add() async {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String? err;
    var busy = false;

    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> submit() async {
            if (busy) return;
            if (nameCtrl.text.trim().isEmpty || userCtrl.text.trim().isEmpty) {
              setLocal(() => err = 'الاسم واليوزر مطلوبين');
              return;
            }
            setLocal(() {
              busy = true;
              err = null;
            });
            try {
              final r = await widget.session.api.post('/api/admin/servants', {
                'name': nameCtrl.text.trim(),
                'username': userCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
              });
              if (ctx.mounted) Navigator.of(ctx).pop(r);
            } on ApiException catch (e) {
              setLocal(() {
                busy = false;
                err = e.message;
              });
            } catch (e) {
              setLocal(() {
                busy = false;
                err = 'حصلت مشكلة: $e';
              });
            }
          }

          return AlertDialog(
            title: const Text('خادم جديد'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                ),
                TextField(
                  controller: userCtrl,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(labelText: 'اليوزر (حروف إنجليزي)'),
                ),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'التليفون (اختياري)'),
                ),
                if (err != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(err!, style: TextStyle(color: context.dangerColor, fontSize: AppFontSize.body)),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(ctx).pop(),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 16, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('أضف'),
              ),
            ],
          );
        },
      ),
    );

    nameCtrl.dispose();
    userCtrl.dispose();
    phoneCtrl.dispose();

    if (res == null || !mounted) return;
    final servant = (res['servant'] as Map?)?.cast<String, dynamic>() ?? const {};
    await showTempPassword(
      context,
      password: '${res['temp_password'] ?? ''}',
      accountLabel: '${servant['name']} (${servant['username']})',
    );
    if (mounted) _load();
  }

  Future<void> _toggle(ServantRow row) async {
    final turningOff = row.active;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(turningOff ? 'تعطيل الحساب' : 'تشغيل الحساب'),
        content: Text(
          turningOff
              ? 'هيتعطّل حساب «${row.name}» ومش هيقدر يدخل، والزيارات اللي سجلها هتفضل زي ما هي.'
              : 'هيرجع «${row.name}» يقدر يدخل تاني.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('أيوه')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.post('/api/admin/servants/${row.id}/active', {'active': !row.active});
      if (!mounted) return;
      showInfo(context, turningOff ? 'اتعطّل الحساب' : 'اتشغّل الحساب');
      _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _resetPassword(ServantRow row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('كلمة سر جديدة'),
        content: Text('هنعمل كلمة سر مؤقتة جديدة لـ«${row.name}»، وهيتطلب يغيرها أول دخول.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('اعمل')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final res = await widget.session.api.post('/api/admin/servants/${row.id}/password', {});
      if (!mounted) return;
      await showTempPassword(
        context,
        password: '${res['temp_password'] ?? ''}',
        accountLabel: '${row.name} (${row.username})',
      );
      if (mounted) _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : Column(
                  children: [
                    SearchFilterBar(
                      controller: _searchCtrl,
                      hint: 'دوّر بالاسم أو اليوزر أو التليفون',
                      filters: const ['الكل', 'خدام', 'أمناء', 'موقوف'],
                      selected: _filter,
                      onFilter: (f) => setState(() => _filter = f),
                      onChanged: (v) => setState(() => _q = v),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                  onRefresh: _load,
                  child: _visible.isEmpty
                      ? (_rows.isEmpty
                      ? ListView(
                          padding: EdgeInsets.all(24),
                          children: [
                            SizedBox(height: 60),
                            Icon(Icons.people_outline, size: 40, color: context.faintText),
                            SizedBox(height: 8),
                            Text(
                              'مفيش خدام على الفرع لسه.\nاضغط + واعمل أول حساب.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.mutedText),
                            ),
                          ],
                        )
                          : const NoMatches())
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
                          itemCount: _visible.length,
                          itemBuilder: (context, i) {
                            final r = _visible[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: (r.active ? context.brandColor : context.faintText).withValues(alpha: 0.15),
                                  child: Icon(
                                    r.active ? Icons.person_outline : Icons.person_off_outlined,
                                    color: r.active ? context.brandColor : context.faintText,
                                  ),
                                ),
                                title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  '${r.roleLabel} · ${r.username}'
                                  '${r.phone != null && r.phone!.isNotEmpty ? ' · ${r.phone}' : ''}'
                                  '${r.active ? '' : ' · متعطّل'}'
                                  '${r.mustChange ? ' · لسه مغيرش كلمة السر' : ''}',
                                  style: const TextStyle(fontSize: AppFontSize.caption),
                                ),
                                // أمين الفرع: مفيش أي إجراءات من الشاشة دي
                                trailing: r.role == 'branch_admin' ? null : PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'toggle') _toggle(r);
                                    if (v == 'password') _resetPassword(r);
                                  },
                                  itemBuilder: (context) => [
                                    PopupMenuItem(value: 'password', child: const Text('كلمة سر جديدة')),
                                    PopupMenuItem(
                                      value: 'toggle',
                                      child: Text(r.active ? 'تعطيل الحساب' : 'تشغيل الحساب'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('خادم جديد'),
      ),
    );
  }
}
