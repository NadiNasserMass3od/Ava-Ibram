import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// الافتقادات: فتح افتقاد بتاريخ فتح وقفل، مدّ التاريخ، قفل الافتقاد
class AdminCampaignsScreen extends StatefulWidget {
  const AdminCampaignsScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminCampaignsScreen> createState() => _AdminCampaignsScreenState();
}

class _AdminCampaignsScreenState extends State<AdminCampaignsScreen> {
  List<AdminCampaign> _rows = const [];
  bool _loading = true;
  Object? _error;
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AdminCampaign> get _visible {
    final q = _q.trim().toLowerCase();
    return _rows.where((c) {
      return q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.startsOn.contains(q) ||
          c.endsOn.contains(q);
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
      final res = await widget.session.api.get('/api/admin/campaigns');
      final list = (res['campaigns'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _rows = list.map((e) => AdminCampaign.fromJson((e as Map).cast<String, dynamic>())).toList();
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

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<DateTime?> _pickDate(DateTime initial, String help) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: help,
    );
  }

  Future<void> _create() async {
    final nameCtrl = TextEditingController();
    var starts = DateTime.now();
    var ends = DateTime.now().add(const Duration(days: 30));
    String? err;
    var busy = false;

    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> submit() async {
            if (busy) return;
            if (nameCtrl.text.trim().isEmpty) {
              setLocal(() => err = 'اكتب اسم الافتقاد');
              return;
            }
            setLocal(() {
              busy = true;
              err = null;
            });
            try {
              await widget.session.api.post('/api/campaigns', {
                'name': nameCtrl.text.trim(),
                'starts_on': _iso(starts),
                'ends_on': _iso(ends),
              });
              if (ctx.mounted) Navigator.of(ctx).pop(true);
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
            title: const Text('افتقاد جديد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم الافتقاد', hintText: 'مثال: افتقاد ديسمبر'),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('من'),
                    subtitle: Text(formatDate(_iso(starts))),
                    trailing: const Icon(Icons.event),
                    onTap: () async {
                      final d = await _pickDate(starts, 'تاريخ الفتح');
                      if (d != null) setLocal(() => starts = d);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('لـ'),
                    subtitle: Text(formatDate(_iso(ends))),
                    trailing: const Icon(Icons.event),
                    onTap: () async {
                      final d = await _pickDate(ends, 'تاريخ القفل');
                      if (d != null) setLocal(() => ends = d);
                    },
                  ),
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(err!, style: TextStyle(color: context.dangerColor, fontSize: AppFontSize.body)),
                    ),
                ],
              ),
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
                    : const Text('افتح الافتقاد'),
              ),
            ],
          );
        },
      ),
    );

    nameCtrl.dispose();
    if (res == true && mounted) {
      showInfo(context, 'اتفتحت الافتقاد');
      _load();
    }
  }

  Future<void> _extend(AdminCampaign c) async {
    final current = DateTime.tryParse(c.endsOn) ?? DateTime.now();
    final picked = await _pickDate(current.add(const Duration(days: 7)), 'قفل الافتقاد على إمتى؟');
    if (picked == null || !mounted) return;
    try {
      await widget.session.api.post('/api/campaigns/${c.id}/extend', {'ends_on': _iso(picked)});
      if (!mounted) return;
      showInfo(context, 'اتمدّت الافتقاد إلى ${formatDate(_iso(picked))}');
      _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _close(AdminCampaign c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('قفل الافتقاد'),
        content: Text('هتقفل «${c.name}» ومش هينفع يتسجل فيها زيارات جديدة. الزيارات القديمة هتفضل زي ما هي.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('اقفل')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.post('/api/campaigns/${c.id}/close', {});
      if (!mounted) return;
      showInfo(context, 'اتقفلت الافتقاد');
      _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// تعديل الافتقاد: الاسم والتواريخ
  Future<void> _edit(AdminCampaign c) async {
    final nameCtrl = TextEditingController(text: c.name);
    var starts = DateTime.tryParse(c.startsOn) ?? DateTime.now();
    var ends = DateTime.tryParse(c.endsOn) ?? DateTime.now().add(const Duration(days: 30));
    String? err;
    var busy = false;

    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> submit() async {
            if (busy) return;
            if (nameCtrl.text.trim().isEmpty) {
              setLocal(() => err = 'اكتب اسم الافتقاد');
              return;
            }
            if (ends.isBefore(starts)) {
              setLocal(() => err = 'تاريخ القفل لازم يكون بعد تاريخ الفتح');
              return;
            }
            setLocal(() {
              busy = true;
              err = null;
            });
            try {
              await widget.session.api.patch('/api/admin/campaigns/${c.id}', {
                'name': nameCtrl.text.trim(),
                'starts_on': _iso(starts),
                'ends_on': _iso(ends),
              });
              if (ctx.mounted) Navigator.of(ctx).pop(true);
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
            title: const Text('تعديل الافتقاد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم الافتقاد'),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('من'),
                    subtitle: Text(formatDate(_iso(starts))),
                    trailing: const Icon(Icons.event),
                    onTap: () async {
                      final d = await _pickDate(starts, 'تاريخ الفتح');
                      if (d != null) setLocal(() => starts = d);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('لـ'),
                    subtitle: Text(formatDate(_iso(ends))),
                    trailing: const Icon(Icons.event),
                    onTap: () async {
                      final d = await _pickDate(ends, 'تاريخ القفل');
                      if (d != null) setLocal(() => ends = d);
                    },
                  ),
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(err!, style: TextStyle(color: context.dangerColor, fontSize: AppFontSize.body)),
                    ),
                ],
              ),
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
                    : const Text('احفظ'),
              ),
            ],
          );
        },
      ),
    );

    nameCtrl.dispose();
    if (res == true && mounted) {
      showInfo(context, 'الافتقاد اتعدّل');
      _load();
    }
  }

  /// حذف الافتقاد نهائي: بنورّي الأول كل اللي هيتمسح معاه
  Future<void> _delete(AdminCampaign c) async {
    Map<String, dynamic> preview;
    try {
      final res = await widget.session.api.get('/api/admin/campaigns/${c.id}/delete-preview');
      preview = (res['preview'] as Map?)?.cast<String, dynamic>() ?? const {};
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (!mounted) return;
    final places = preview['places'] ?? c.placesTotal;
    final servants = preview['servants'] ?? 0;
    final visits = preview['visits'] ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الافتقاد نهائي؟'),
        content: Text(
          'هيتمسح: الافتقاد «${c.name}» وكل الزيارات اللي جواه ($visits زيارة مسجلة).\n\n'
          'مش هيتمسح: الأماكن ($places) والخدام ($servants) والمخدومين — كلهم هيفضلوا زي ما هم.\n\n'
          'الحذف نهائي ومش هيرجع تاني.',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('رجع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('احذف نهائي'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.delete('/api/admin/campaigns/${c.id}');
      if (!mounted) return;
      showInfo(context, 'الافتقاد اتحذف');
      await _load();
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
                      hint: 'دوّر باسم الافتقاد أو التاريخ',
                      onChanged: (v) => setState(() => _q = v),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                  onRefresh: () {
                    widget.session.api.invalidateReads();
                    return _load();
                  },
                  child: _visible.isEmpty
                      ? (_rows.isEmpty
                      ? ListView(
                          padding: EdgeInsets.all(24),
                          children: [
                            SizedBox(height: 60),
                            Icon(Icons.campaign_outlined, size: 40, color: context.faintText),
                            SizedBox(height: 8),
                            Text(
                              'مفيش افتقادات على الفرع.\nاضغط + وافتح افتقاد بتاريخ بداية ونهاية.',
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
                            final c = _visible[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            c.name,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title),
                                          ),
                                        ),
                                        StatusTag(
                                          label: c.closed ? 'مقفولة' : 'مفتوحة',
                                          color: c.closed ? context.warnColor : context.okColor,
                                        ),
                                        PopupMenuButton<String>(
                                          onSelected: (v) {
                                            if (v == 'edit') _edit(c);
                                            if (v == 'delete') _delete(c);
                                          },
                                          itemBuilder: (context) => const [
                                            PopupMenuItem(value: 'edit', child: Text('تعديل الافتقاد')),
                                            PopupMenuItem(value: 'delete', child: Text('حذف الافتقاد')),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      formatRange(c.startsOn, c.endsOn),
                                      style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'أماكن ${c.placesTotal} · تم الافتقاد ${c.placesDone} (${ltr('${c.percent}%')}) · خدام ${c.servantsCount}',
                                      style: const TextStyle(fontSize: AppFontSize.caption),
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: (c.percent / 100).clamp(0.0, 1.0),
                                        minHeight: 8,
                                        backgroundColor: context.hairline,
                                      ),
                                    ),
                                    if (!c.closed) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          TextButton.icon(
                                            onPressed: () => _extend(c),
                                            icon: const Icon(Icons.more_time, size: 18),
                                            label: const Text('مدّ التاريخ'),
                                          ),
                                          const Spacer(),
                                          TextButton.icon(
                                            onPressed: () => _close(c),
                                            icon: const Icon(Icons.lock_outline, size: 18),
                                            label: const Text('اقفل'),
                                          ),
                                        ],
                                      ),
                                    ],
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
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('افتقاد جديد'),
      ),
    );
  }
}
