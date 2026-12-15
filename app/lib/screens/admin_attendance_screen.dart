import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';

/// الحضور والغياب: قايمة أيام، كل يوم فيه إحصائياته، وتفتح اليوم تسجّل حالة كل خادم.
class AdminAttendanceScreen extends StatefulWidget {
  const AdminAttendanceScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  List<Map<String, dynamic>> _days = const [];
  String? _openDay;
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  bool _loadingDay = false;
  Object? _error;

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
      final res = await widget.session.api.get('/api/admin/attendance/days');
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

  Future<void> _openDayView(String day) async {
    setState(() {
      _openDay = day;
      _loadingDay = true;
      _rows = const [];
    });
    try {
      final res = await widget.session.api.get('/api/admin/attendance?day=$day');
      final list = (res['rows'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _rows = list.map((e) => (e as Map).cast<String, dynamic>()).toList();
        _loadingDay = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingDay = false);
      showError(context, e);
    }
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

  Future<void> _set(Map<String, dynamic> row, String status) async {
    final day = _openDay;
    if (day == null) return;
    try {
      await widget.session.api.post('/api/admin/attendance', {
        'servant_id': row['servant_id'],
        'day': day,
        'status': status,
      });
      if (!mounted) return;
      setState(() => row['status'] = status);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Color _color(String status) {
    switch (status) {
      case 'present':
        return kBrand;
      case 'absent':
        return Colors.red;
      case 'excused':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String _label(String status) {
    switch (status) {
      case 'present':
        return 'حاضر';
      case 'absent':
        return 'غايب';
      case 'excused':
        return 'بإذن';
      default:
        return 'لسه';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_openDay != null) return _buildDay();
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _loadDays)
              : RefreshIndicator(
                  onRefresh: _loadDays,
                  child: _days.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 60),
                            Icon(Icons.event_note_outlined, size: 40, color: Colors.black38),
                            SizedBox(height: 8),
                            Text(
                              'مفيش أيام حضور لسه.\nاضغط + وسجّل أول يوم.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.black54),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                          itemCount: _days.length,
                          itemBuilder: (context, i) {
                            final d = _days[i];
                            final day = '${d['day'] ?? ''}'.split('T').first;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(Icons.event, color: kBrand),
                                title: Text(formatDate(day), style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  'حاضر ${d['present'] ?? 0} · غايب ${d['absent'] ?? 0} · بإذن ${d['excused'] ?? 0}'
                                  ' · من ${d['total'] ?? 0}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(Icons.chevron_left),
                                onTap: () => _openDayView(day),
                              ),
                            );
                          },
                        ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDay,
        icon: const Icon(Icons.add),
        label: const Text('يوم جديد'),
      ),
    );
  }

  Widget _buildDay() {
    return Scaffold(
      appBar: AppBar(
        title: Text('حضور ${formatDate(_openDay!)}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward),
          onPressed: () {
            setState(() => _openDay = null);
            _loadDays();
          },
        ),
      ),
      body: _loadingDay
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'مفيش خدام على الفرع لسه.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _rows.length,
                  itemBuilder: (context, i) {
                    final r = _rows[i];
                    final status = '${r['status'] ?? 'not_set'}';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${r['name'] ?? ''}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Chip(
                                  label: Text(_label(status), style: const TextStyle(fontSize: 11)),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: _color(status).withValues(alpha: 0.12),
                                  side: BorderSide.none,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _set(r, 'present'),
                                    child: const Text('حاضر'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _set(r, 'absent'),
                                    child: const Text('غايب'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _set(r, 'excused'),
                                    child: const Text('بإذن'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
