import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// الأماكن والمخدومين: ضيف مكان (عنوان/دور/شقة/ملاحظات) وضيف المخدومين اللي فيه
class AdminPlacesScreen extends StatefulWidget {
  const AdminPlacesScreen({super.key, required this.session, this.section});
  final Session session;
  final String? section;

  @override
  State<AdminPlacesScreen> createState() => _AdminPlacesScreenState();
}

class _AdminPlacesScreenState extends State<AdminPlacesScreen> {
  List<AdminPlace> _rows = const [];
  bool _loading = true;
  Object? _error;
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AdminPlace> get _visible {
    final q = _q.trim().toLowerCase();
    return _rows.where((p) {
      return q.isEmpty ||
          p.address.toLowerCase().contains(q) ||
          (p.floor ?? '').contains(q) ||
          (p.apartmentNo ?? '').contains(q) ||
          p.servants.any((s) => s.name.toLowerCase().contains(q));
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// تعديل اسم المكان بس — مفيش أي حاجة تانية بتتغير
  Future<void> _rename(AdminPlace place) async {
    final ctrl = TextEditingController(text: place.address);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اسم المكان'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'الاسم'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await widget.session.api.patch('/api/admin/places/${place.id}/name', {'address': name});
      if (!mounted) return;
      showInfo(context, 'اتحفظ الاسم');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// حذف المكان نهائي: بنورّي الأول كل اللي هيتمسح معاه
  Future<void> _delete(AdminPlace place) async {
    Map<String, dynamic> preview;
    try {
      final res = await widget.session.api.get('/api/admin/places/${place.id}/delete-preview');
      preview = (res['preview'] as Map?)?.cast<String, dynamic>() ?? const {};
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (!mounted) return;
    final people = preview['people'] ?? place.people;
    final visits = preview['visits'] ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المكان نهائي؟'),
        content: Text(
          'هيتمسح «${place.address}» وكل اللي جواه: '
          '$people مخدوم، $visits زيارة، والإسناد وكل بيانات المكان.\n\n'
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
      await widget.session.api.delete('/api/admin/places/${place.id}');
      if (!mounted) return;
      showInfo(context, 'المكان اتحذف');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = widget.section == null ? '' : '?section=${widget.section}';
      final res = await widget.session.api.get('/api/admin/places$q');
      final list = (res['places'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _rows = list.map((e) => AdminPlace.fromJson((e as Map).cast<String, dynamic>())).toList();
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

  Future<void> _addPlace() async {
    final addrCtrl = TextEditingController();
    final floorCtrl = TextEditingController();
    final aptCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String? err;
    var busy = false;

    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> submit() async {
            if (busy) return;
            if (addrCtrl.text.trim().isEmpty) {
              setLocal(() => err = 'اكتب العنوان');
              return;
            }
            setLocal(() {
              busy = true;
              err = null;
            });
            try {
              await widget.session.api.post('/api/admin/places', {
                'address': addrCtrl.text.trim(),
                'floor': floorCtrl.text.trim(),
                'apartment_no': aptCtrl.text.trim(),
                'notes': notesCtrl.text.trim(),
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
            title: const Text('مكان جديد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'العنوان', hintText: 'الشارع ورقم العمارة'),
                  ),
                  TextField(
                    controller: floorCtrl,
                    decoration: const InputDecoration(labelText: 'الدور (اختياري)'),
                  ),
                  TextField(
                    controller: aptCtrl,
                    decoration: const InputDecoration(labelText: 'رقم الشقة (اختياري)'),
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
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
                    : const Text('أضف'),
              ),
            ],
          );
        },
      ),
    );

    addrCtrl.dispose();
    floorCtrl.dispose();
    aptCtrl.dispose();
    notesCtrl.dispose();
    if (res == true && mounted) {
      showInfo(context, 'اتضاف المكان');
      _load();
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
                      hint: 'دوّر بعنوان المكان أو اسم المسؤول',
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
                            Icon(Icons.home_work_outlined, size: 40, color: context.faintText),
                            SizedBox(height: 8),
                            Text(
                              'مفيش أماكن على الفرع.\nاضغط + وضيف أول مكان.',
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
                            final p = _visible[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Icon(Icons.home_outlined, color: context.brandColor),
                                title: Text(p.address, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  [
                                    if (p.sectionLabel.isNotEmpty) p.sectionLabel,
                                    if (p.floor != null && p.floor!.isNotEmpty) 'دور ${p.floor}',
                                    if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                                    'المخدومين ${p.people}',
                                    if (p.hasLocation) 'عليه موقع',
                                  ].join(' · '),
                                  style: const TextStyle(fontSize: AppFontSize.caption),
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'rename') _rename(p);
                                    if (v == 'delete') _delete(p);
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(value: 'rename', child: Text('تعديل الاسم')),
                                    PopupMenuItem(value: 'delete', child: Text('حذف المكان')),
                                  ],
                                ),
                                onTap: () => showInfo(
                                  context,
                                  'إضافة المخدومين بقت من الخادم المسؤول عن المكان',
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
        onPressed: _addPlace,
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('مكان جديد'),
      ),
    );
  }
}
