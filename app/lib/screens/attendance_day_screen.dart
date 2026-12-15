import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'attendance_report_screen.dart';

/// صفحة كاملة ليوم حضور واحد.
/// التعديلات بتتحفظ محليًا لحد ما تضغط «حفظ» مرة واحدة.
class AttendanceDayScreen extends StatefulWidget {
  const AttendanceDayScreen({super.key, required this.session, required this.day});

  final Session session;
  final String day;

  @override
  State<AttendanceDayScreen> createState() => _AttendanceDayScreenState();
}

class _AttendanceDayScreenState extends State<AttendanceDayScreen> {
  List<Map<String, dynamic>> _rows = const [];
  final Map<String, String> _status = {};
  final Set<String> _changed = {};
  bool _loading = true;
  bool _saving = false;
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
      final res = await widget.session.api.get('/api/admin/attendance?day=${widget.day}');
      final list = ((res['rows'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
      if (!mounted) return;
      setState(() {
        _rows = list;
        _status.clear();
        _changed.clear();
        for (final r in list) {
          _status['${r['servant_id']}'] = '${r['status'] ?? 'not_set'}';
        }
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

  void _pick(Map<String, dynamic> row, String status) {
    final id = '${row['servant_id']}';
    final original = '${row['status'] ?? 'not_set'}';
    setState(() {
      _status[id] = status;
      if (status == original) {
        _changed.remove(id);
      } else {
        _changed.add(id);
      }
    });
  }

  Color _color(BuildContext context, String status) {
    switch (status) {
      case 'present':
        return context.okColor;
      case 'absent':
        return context.dangerColor;
      case 'excused':
        return context.warnColor;
      default:
        return context.faintText;
    }
  }

  String _label(String status) {
    switch (status) {
      case 'present':
        return 'حاضر';
      case 'absent':
        return 'غايب';
      case 'excused':
        return 'اعتذر';
      default:
        return 'لسه';
    }
  }

  Future<bool> _confirmLeave() async {
    if (_changed.isEmpty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديلات مش متحفظة'),
        content: Text('فيه ${_changed.length} تعديل لسه ماتحفظوش. تحب تسيبهم؟'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('رجع للصفحة')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('سيبهم')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _save() async {
    if (_changed.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.session.api.postOrQueue(
        '/api/admin/attendance/bulk',
        {
          'day': widget.day,
          'entries': [
            for (final r in _rows)
              if (_changed.contains('${r['servant_id']}'))
                {'servant_id': r['servant_id'], 'status': _status['${r['servant_id']}']},
          ],
        },
        label: 'حضور يوم ${widget.day}',
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        for (final r in _rows) {
          final id = '${r['servant_id']}';
          r['status'] = _status[id];
        }
        _changed.clear();
      });
      showInfo(context, 'اتحفظ');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  Future<void> _deleteDay() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف يوم الحضور'),
        content: Text('هيتم حذف حضور وغياب ${formatDate(widget.day)} بالكامل. مش هينفع نرجّعه.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.session.api.delete('/api/admin/attendance/days/${widget.day}');
      if (!mounted) return;
      showInfo(context, 'اليوم اتحذف');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final leave = await _confirmLeave();
        if (leave && mounted) nav.pop(true);
      },
      child: Scaffold(
        appBar: AppBar(
          title: dateTitle('حضور', widget.day),
          actions: [
            IconButton(
              tooltip: 'تقرير اليوم',
              onPressed: _saving
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => AttendanceReportScreen(session: widget.session, day: widget.day),
                      )),
              icon: const Icon(Icons.description_outlined),
            ),
            IconButton(
              tooltip: 'حذف اليوم',
              onPressed: _saving ? null : _deleteDay,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : _rows.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.xl),
                          child: Text(
                            'مفيش خدام على الفرع لسه.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.mutedText),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                        itemCount: _rows.length,
                        itemBuilder: (context, i) {
                          final r = _rows[i];
                          final id = '${r['servant_id']}';
                          final status = _status[id] ?? 'not_set';
                          final edited = _changed.contains(id);
                          return Card(
                            margin: const EdgeInsets.only(bottom: AppSpace.s),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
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
                                      if (edited)
                                        Padding(
                                          padding: const EdgeInsetsDirectional.only(end: 6),
                                          child: Text(
                                            'مش متحفظ',
                                            style: TextStyle(fontSize: AppFontSize.micro, color: context.goldInkColor),
                                          ),
                                        ),
                                      StatusTag(label: _label(status), color: _color(context, status)),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpace.s),
                                  Row(
                                    children: [
                                      Expanded(child: _statusButton(context, r, 'present', 'حاضر')),
                                      const SizedBox(width: AppSpace.xs),
                                      Expanded(child: _statusButton(context, r, 'absent', 'غايب')),
                                      const SizedBox(width: AppSpace.xs),
                                      Expanded(child: _statusButton(context, r, 'excused', 'اعتذر')),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
        bottomNavigationBar: _loading || _error != null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: (_changed.isEmpty || _saving) ? null : _save,
                      icon: _saving
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(_changed.isEmpty ? 'مفيش تعديلات' : 'حفظ'),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _statusButton(BuildContext context, Map<String, dynamic> row, String status, String label) {
    final selected = (_status['${row['servant_id']}'] ?? 'not_set') == status;
    final color = _color(context, status);
    if (!selected) {
      return OutlinedButton(
        onPressed: () => _pick(row, status),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(label),
      );
    }
    return FilledButton(
      onPressed: () => _pick(row, status),
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: status == 'excused' ? AppPalette.onGold : Colors.white,
      ),
      child: Text(label),
    );
  }
}
