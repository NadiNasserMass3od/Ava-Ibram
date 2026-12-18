import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// سجل الزيارات: كل الزيارات اللي اتسجلت على الفرع، الأحدث الأول
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  List<Map<String, dynamic>> _rows = const [];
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

  List<Map<String, dynamic>> get _visible {
    final q = _q.trim().toLowerCase();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _rows.where((v) {
      final present = ((v['present'] as List?) ?? const []).map((e) => '$e').join(' ');
      final hit = q.isEmpty ||
          '${v['address'] ?? ''}'.toLowerCase().contains(q) ||
          '${v['servant_name'] ?? ''}'.toLowerCase().contains(q) ||
          '${v['campaign_name'] ?? ''}'.toLowerCase().contains(q) ||
          present.toLowerCase().contains(q) ||
          '${v['visited_at'] ?? ''}'.contains(q);
      if (!hit) return false;
      final at = DateTime.tryParse('${v['visited_at'] ?? ''}')?.toLocal();
      switch (_filter) {
        case 'النهاردة':
          return at != null && !at.isBefore(today);
        case 'آخر ٧ أيام':
          return at != null && at.isAfter(today.subtract(const Duration(days: 7)));
        case 'آخر ٣٠ يوم':
          return at != null && at.isAfter(today.subtract(const Duration(days: 30)));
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
      final res = await widget.session.api.get('/api/admin/visits?limit=200');
      final list = (res['visits'] as List?) ?? const [];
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
                      hint: 'دوّر بالمكان أو الخادم أو الافتقاد',
                      filters: const ['الكل', 'النهاردة', 'آخر ٧ أيام', 'آخر ٣٠ يوم'],
                      selected: _filter,
                      onFilter: (f) => setState(() => _filter = f),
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
                            Icon(Icons.history, size: 40, color: context.faintText),
                            SizedBox(height: 8),
                            Text(
                              'مفيش زيارات متسجلة لسه.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.mutedText),
                            ),
                          ],
                        )
                          : const NoMatches())
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          itemCount: _visible.length,
                          itemBuilder: (context, i) {
                            final v = _visible[i];
                            final present = ((v['present'] as List?) ?? const [])
                                .map((e) => '$e')
                                .where((e) => e.isNotEmpty)
                                .toList();
                            final apt = (v['apartment_no'] as String?) ?? '';
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            apt.isEmpty ? '${v['address'] ?? ''}' : '${v['address'] ?? ''} — شقة $apt',
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        Text(
                                          formatDateTime(v['visited_at'] as String?),
                                          style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'الخادم: ${v['servant_name'] ?? ''} · الافتقاد: ${v['campaign_name'] ?? ''}',
                                      style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                                    ),
                                    if (present.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text('اللي كانوا موجودين: ${present.join('، ')}', style: const TextStyle(fontSize: AppFontSize.caption)),
                                    ],
                                    if (((v['notes'] as String?) ?? '').isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text('ملاحظات: ${v['notes']}', style: const TextStyle(fontSize: AppFontSize.caption)),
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
    );
  }
}
