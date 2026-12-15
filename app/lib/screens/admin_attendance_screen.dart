import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'attendance_day_screen.dart';

/// الحضور والغياب: قايمة أيام، كل يوم فيه إحصائياته، وتفتح اليوم تسجّل حالة كل خادم.
class AdminAttendanceScreen extends StatefulWidget {
  const AdminAttendanceScreen({super.key, required this.session, this.section});
  final Session session;
  final String? section;

  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  List<Map<String, dynamic>> _days = const [];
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

  int _n(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

  List<Map<String, dynamic>> get _visible {
    final q = _q.trim();
    return _days.where((d) {
      final day = '${d['day'] ?? ''}'.split('T').first;
      final hit = q.isEmpty || day.contains(q) || formatDate(day).contains(q);
      if (!hit) return false;
      switch (_filter) {
        case 'فيه غياب':
          return _n(d['absent']) > 0 || _n(d['excused']) > 0;
        case 'كامل':
          return _n(d['total']) > 0 && _n(d['present']) == _n(d['total']);
        default:
          return true;
      }
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadDays();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadDays() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = widget.section == null ? '' : '?section=${widget.section}';
      final res = await widget.session.api.get('/api/admin/attendance/days$q');
      final list = (res['days'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _days = list.map((e) => (e as Map).cast<String, dynamic>()).toList();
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

  /// يوم الحضور في صفحة كاملة — التعديلات بتتحفظ مرة واحدة
  Future<void> _openDayView(String day) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AttendanceDayScreen(session: widget.session, day: day),
    ));
    if (changed == true && mounted) await _loadDays();
  }

  Future<void> _addDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'يوم الحضور',
    );
    if (picked == null || !mounted) return;
    final day = _iso(picked);
    try {
      await widget.session.api.post('/api/admin/attendance/days', {'day': day});
      if (!mounted) return;
      await _loadDays();
      if (!mounted) return;
      await _openDayView(day);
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
              ? ErrorView(error: _error!, onRetry: _loadDays)
              : Column(
                  children: [
                    SearchFilterBar(
                      controller: _searchCtrl,
                      hint: 'دوّر بالتاريخ — مثال 2026/12/15',
                      filters: const ['الكل', 'فيه غياب', 'كامل'],
                      selected: _filter,
                      onFilter: (f) => setState(() => _filter = f),
                      onChanged: (v) => setState(() => _q = v),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                  onRefresh: _loadDays,
                  child: _visible.isEmpty
                      ? (_days.isEmpty
                      ? ListView(
                          padding: EdgeInsets.all(24),
                          children: [
                            SizedBox(height: 60),
                            Icon(Icons.event_note_outlined, size: 40, color: context.faintText),
                            SizedBox(height: 8),
                            Text(
                              'مفيش أيام حضور لسه.\nاضغط + وسجّل أول يوم.',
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
                            final d = _visible[i];
                            final day = '${d['day'] ?? ''}'.split('T').first;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Icon(Icons.event, color: context.brandColor),
                                title: Text(formatDate(day), style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text.rich(
                                  TextSpan(
                                    style: const TextStyle(fontSize: AppFontSize.caption),
                                    children: [
                                      TextSpan(text: 'حاضر ${d['present'] ?? 0}', style: TextStyle(color: context.okColor, fontWeight: FontWeight.w600)),
                                      const TextSpan(text: ' · '),
                                      TextSpan(text: 'غايب ${d['absent'] ?? 0}', style: TextStyle(color: context.dangerColor, fontWeight: FontWeight.w600)),
                                      const TextSpan(text: ' · '),
                                      TextSpan(text: 'اعتذر ${d['excused'] ?? 0}', style: TextStyle(color: context.warnColor, fontWeight: FontWeight.w600)),
                                      TextSpan(text: ' · من ${d['total'] ?? 0}', style: TextStyle(color: context.mutedText)),
                                    ],
                                  ),
                                ),
                                trailing: TextButton.icon(
                                  onPressed: () => _openDayView(day),
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  label: const Text('تعديل'),
                                ),
                                onTap: () => _openDayView(day),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDay,
        icon: const Icon(Icons.add),
        label: const Text('يوم جديد'),
      ),
    );
  }

}
