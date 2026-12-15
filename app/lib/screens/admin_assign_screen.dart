import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// الإسناد السنوي: كل مكان ليه خادم أو أكتر، وده بيفضل طول السنة.
/// الافتقاد مالهاش علاقة بالإسناد — هو بس الفترة اللي بتتسجل عليها الزيارات.
class AdminAssignScreen extends StatefulWidget {
  const AdminAssignScreen({super.key, required this.session, this.section});
  final Session session;
  final String? section;

  @override
  State<AdminAssignScreen> createState() => _AdminAssignScreenState();
}

class _AdminAssignScreenState extends State<AdminAssignScreen> {
  List<AdminPlace> _places = const [];
  List<ServantRow> _servants = const [];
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
    return _places.where((p) {
      final hit = q.isEmpty ||
          p.address.toLowerCase().contains(q) ||
          p.servants.any((s) => s.name.toLowerCase().contains(q));
      if (!hit) return false;
      switch (_filter) {
        case 'مسند':
          return p.servants.isNotEmpty;
        case 'مش مسند':
          return p.servants.isEmpty;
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
      final placesRes = await widget.session.api.get('/api/admin/places$q');
      final servantsRes = await widget.session.api.get('/api/admin/servants');
      if (!mounted) return;
      setState(() {
        _places = ((placesRes['places'] as List?) ?? const [])
            .map((e) => AdminPlace.fromJson((e as Map).cast<String, dynamic>()))
            .toList();
        _servants = ((servantsRes['servants'] as List?) ?? const [])
            .map((e) => ServantRow.fromJson((e as Map).cast<String, dynamic>()))
            .where((s) => s.active && s.role == 'servant')
            .toList();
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

  Future<void> _edit(AdminPlace place) async {
    if (_servants.isEmpty) {
      showInfo(context, 'مفيش خدام على الفرع. ضيف خدام الأول من تبويب الخدام.');
      return;
    }
    final current = place.servants.map((s) => s.id).toSet();
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => _ServantPicker(
        title: 'مين مسؤول عن ${place.address}؟',
        servants: _servants,
        selected: current,
      ),
    );
    if (chosen == null || !mounted) return;

    final toAdd = chosen.difference(current);
    final toRemove = current.difference(chosen);
    try {
      for (final id in toAdd) {
        await widget.session.api.post('/api/admin/places/${place.id}/servants', {'servant_id': id});
      }
      for (final id in toRemove) {
        await widget.session.api.post('/api/admin/places/${place.id}/servants/$id/remove', {});
      }
      if (!mounted) return;
      showInfo(context, 'اتحفظ المسؤولين');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorView(error: _error!, onRetry: _load);
    if (_places.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'مفيش أماكن على الفرع.\nضيف الأماكن الأول من تبويب الأماكن.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.mutedText),
          ),
        ),
      );
    }
    final visible = _visible;
    return Column(
      children: [
        SearchFilterBar(
          controller: _searchCtrl,
          hint: 'دوّر بعنوان المكان أو اسم الخادم',
          filters: const ['الكل', 'مسند', 'مش مسند'],
          selected: _filter,
          onFilter: (f) => setState(() => _filter = f),
          onChanged: (v) => setState(() => _q = v),
        ),
        Expanded(
          child: RefreshIndicator(
      onRefresh: _load,
      child: visible.isEmpty
          ? const NoMatches()
          : ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        itemCount: visible.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: EdgeInsets.fromLTRB(4, 4, 4, 10),
              child: Text(
                'مسؤول كل مكان بيفضل طول السنة. اضغط على المكان واختار المسؤولين عنه.',
                style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
              ),
            );
          }
          final p = visible[i - 1];
          final names = p.servants.map((s) => s.name).toList();
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(
                names.isEmpty ? Icons.person_off_outlined : Icons.people_outline,
                color: names.isEmpty ? context.faintText : context.brandColor,
              ),
              title: Text(p.address, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                [
                  if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                  names.isEmpty ? 'مفيش مسؤول' : 'المسؤول: ${names.join('، ')}',
                  'المخدومين ${p.people}',
                ].join(' · '),
                style: const TextStyle(fontSize: AppFontSize.caption),
              ),
              trailing: const Icon(Icons.edit_outlined, size: 20),
              onTap: () => _edit(p),
            ),
          );
        },
      ),
          ),
        ),
      ],
    );
  }
}

class _ServantPicker extends StatefulWidget {
  const _ServantPicker({required this.title, required this.servants, required this.selected});
  final String title;
  final List<ServantRow> servants;
  final Set<String> selected;

  @override
  State<_ServantPicker> createState() => _ServantPickerState();
}

class _ServantPickerState extends State<_ServantPicker> {
  late final Set<String> _chosen = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final s in widget.servants)
                    CheckboxListTile(
                      value: _chosen.contains(s.id),
                      title: Text(s.name),
                      subtitle: Text(s.roleLabel, style: const TextStyle(fontSize: AppFontSize.caption)),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _chosen.add(s.id);
                          } else {
                            _chosen.remove(s.id);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_chosen),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('احفظ'),
            ),
          ],
        ),
      ),
    );
  }
}
