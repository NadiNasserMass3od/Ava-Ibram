import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../ui.dart';

/// الأماكن والأفراد: ضيف مكان (عنوان/دور/شقة/ملاحظات) وضيف الأفراد اللي فيه
class AdminPlacesScreen extends StatefulWidget {
  const AdminPlacesScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminPlacesScreen> createState() => _AdminPlacesScreenState();
}

class _AdminPlacesScreenState extends State<AdminPlacesScreen> {
  List<AdminPlace> _rows = const [];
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
      final res = await widget.session.api.get('/api/admin/places');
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

  Future<void> _addPerson(AdminPlace place) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final collegeCtrl = TextEditingController();
    final yearCtrl = TextEditingController();
    final townCtrl = TextEditingController();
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
              setLocal(() => err = 'اكتب الاسم');
              return;
            }
            setLocal(() {
              busy = true;
              err = null;
            });
            try {
              await widget.session.api.post('/api/admin/places/${place.id}/people', {
                'name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'college': collegeCtrl.text.trim(),
                'study_year': yearCtrl.text.trim(),
                'town': townCtrl.text.trim(),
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
            title: const Text('فرد جديد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(place.address, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'الاسم'),
                  ),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'التليفون (اختياري)'),
                  ),
                  TextField(
                    controller: collegeCtrl,
                    decoration: const InputDecoration(labelText: 'الكلية (اختياري)'),
                  ),
                  TextField(
                    controller: yearCtrl,
                    decoration: const InputDecoration(labelText: 'السنة الدراسية (اختياري)'),
                  ),
                  TextField(
                    controller: townCtrl,
                    decoration: const InputDecoration(labelText: 'البلدة (اختياري)'),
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
                    : const Text('أضف'),
              ),
            ],
          );
        },
      ),
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
    collegeCtrl.dispose();
    yearCtrl.dispose();
    townCtrl.dispose();
    if (res == true && mounted) {
      showInfo(context, 'اتضاف الأفراد');
      _load();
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
                            Icon(Icons.home_work_outlined, size: 40, color: Colors.black38),
                            SizedBox(height: 8),
                            Text(
                              'مفيش أماكن على الفرع.\nاضغط + وضيف أول مكان.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.black54),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _rows.length,
                          itemBuilder: (context, i) {
                            final p = _rows[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(Icons.home_outlined, color: kBrand),
                                title: Text(p.address, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  [
                                    if (p.floor != null && p.floor!.isNotEmpty) 'دور ${p.floor}',
                                    if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                                    'أفراد ${p.people}',
                                    if (p.hasLocation) 'عليه موقع',
                                  ].join(' · '),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(Icons.person_add_alt_1, size: 20),
                                onTap: () => _addPerson(p),
                              ),
                            );
                          },
                        ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addPlace,
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('مكان جديد'),
      ),
    );
  }
}
