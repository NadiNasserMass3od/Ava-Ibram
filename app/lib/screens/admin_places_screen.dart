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
  String _filter = 'الكل';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AdminPlace> get _visible {
    final q = _q.trim().toLowerCase();
    return _rows.where((p) {
      final hit = q.isEmpty ||
          p.address.toLowerCase().contains(q) ||
          (p.floor ?? '').contains(q) ||
          (p.apartmentNo ?? '').contains(q) ||
          p.servants.any((s) => s.name.toLowerCase().contains(q));
      if (!hit) return false;
      switch (_filter) {
        case 'عليه موقع':
          return p.hasLocation;
        case 'مسند':
          return p.servants.isNotEmpty;
        case 'مش مسند':
          return p.servants.isEmpty;
        case 'فيه مخدومين':
          return p.people > 0;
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
                      filters: const ['الكل', 'مسند', 'مش مسند', 'عليه موقع', 'فيه مخدومين'],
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
                                trailing: Icon(Icons.people_outline, size: 20, color: context.mutedText),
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
