import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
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
                      child: Text(err!, style: const TextStyle(color: Colors.red, fontSize: 13)),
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
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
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
      showInfo(context, 'اتمدّت الافتقاد لـ${formatDate(_iso(picked))}');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _rows.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 60),
                            Icon(Icons.campaign_outlined, size: 40, color: Colors.black38),
                            SizedBox(height: 8),
                            Text(
                              'مفيش افتقادات على الفرع.\nاضغط + وافتح افتقاد بتاريخ بداية ونهاية.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.black54),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _rows.length,
                          itemBuilder: (context, i) {
                            final c = _rows[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            c.name,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                          ),
                                        ),
                                        Chip(
                                          label: Text(
                                            c.closed ? 'مقفولة' : 'مفتوحة',
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          backgroundColor: (c.closed ? Colors.orange : kBrand).withValues(alpha: 0.12),
                                          side: BorderSide.none,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'من ${formatDate(c.startsOn)} لـ ${formatDate(c.endsOn)}',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'أماكن ${c.placesTotal} · اتفتقدت ${c.placesDone} (${c.percent}٪) · خدام ${c.servantsCount}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: (c.percent / 100).clamp(0.0, 1.0),
                                        minHeight: 8,
                                        backgroundColor: Colors.black12,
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('افتقاد جديد'),
      ),
    );
  }
}
