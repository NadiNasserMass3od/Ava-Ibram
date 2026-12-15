import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';

/// الحضور والغياب: كل يوم، حالة كل خادم (حاضر / غايب / بإذن)
class AdminAttendanceScreen extends StatefulWidget {
  const AdminAttendanceScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  List<Map<String, dynamic>> _rows = const [];
  DateTime _day = DateTime.now();
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _dayIso =>
      '${_day.year.toString().padLeft(4, '0')}-${_day.month.toString().padLeft(2, '0')}-${_day.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.get('/api/admin/attendance?day=$_dayIso');
      final list = (res['rows'] as List?) ?? const [];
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

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'حضور يوم إمتى؟',
    );
    if (picked == null || !mounted) return;
    setState(() => _day = picked);
    await _load();
  }

  Future<void> _set(Map<String, dynamic> row, String status) async {
    try {
      await widget.session.api.post('/api/admin/attendance', {
        'servant_id': row['servant_id'],
        'day': _dayIso,
        'status': status,
      });
      if (!mounted) return;
      setState(() {
        row['status'] = status;
      });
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
        return 'متسجلش';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.event),
            title: Text(formatDate(_dayIso), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('اضغط تغيّر اليوم'),
            trailing: const Icon(Icons.edit_calendar_outlined),
            onTap: _pickDay,
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorView(error: _error!, onRetry: _load)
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
          ),
        ],
      ),
    );
  }
}
