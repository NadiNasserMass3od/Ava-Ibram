import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'set_admin_screen.dart';

/// مسؤولو الفرع: الفرع ممكن يكون ليه أكتر من مسؤول، ونشيل أي واحد لوحده
class BranchAdminsScreen extends StatefulWidget {
  const BranchAdminsScreen({super.key, required this.session, required this.branch});
  final Session session;
  final BranchSummary branch;

  @override
  State<BranchAdminsScreen> createState() => _BranchAdminsScreenState();
}

class _BranchAdminsScreenState extends State<BranchAdminsScreen> {
  List<Map<String, dynamic>> _admins = const [];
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
      // دايماً من السيرفر: الشاشة دي إدارة مسؤولين، فلازم تعرض آخر حالة بعد أي
      // إضافة أو حذف (الكاش الطازج ٤٥ ثانية كان بيخلي القايمة القديمة تفضل ظاهرة)
      final res = await widget.session.api
          .get('/api/owner/branches/${widget.branch.id}/admins', freshFor: Duration.zero);
      final list = (res['admins'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _admins = list.map((e) => (e as Map).cast<String, dynamic>()).toList();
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

  Future<void> _add() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SetAdminScreen(session: widget.session, branch: widget.branch)),
    );
    if (added == true) _load();
  }

  Future<void> _remove(Map<String, dynamic> admin) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('شيل المسؤول'),
        content: Text(
          'هيتعطّل حساب «${admin['name']}» ومش هيقدر يدخل تاني.\n'
          'أماكن الفرع وخدامه وسجل الزيارات هيفضلوا زي ما هم.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('شيله')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.post('/api/owner/branches/${widget.branch.id}/admins/${admin['id']}/remove', {});
      if (!mounted) return;
      showInfo(context, 'اتشال المسؤول، والبيانات زي ما هي');
      _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('مسؤولو ${widget.branch.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1),
        label: Text('أضف مسؤول'),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: () {
                    widget.session.api.invalidateReads();
                    return _load();
                  },
                  child: _admins.isEmpty
                      ? ListView(
                          padding: EdgeInsets.all(24),
                          children: [
                            SizedBox(height: 60),
                            Icon(Icons.person_off_outlined, size: 40, color: context.faintText),
                            SizedBox(height: 8),
                            Text(
                              'الفرع مفيش عليه مسؤول.\nضيف مسؤول من الزرار تحت.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.mutedText),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                          itemCount: _admins.length,
                          itemBuilder: (context, i) {
                            final a = _admins[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: (('${a['section'] ?? 'boys'}') == 'girls'
                                          ? context.goldInkColor
                                          : context.brandColor)
                                      .withValues(alpha: 0.15),
                                  child: Icon(
                                    ('${a['section'] ?? 'boys'}') == 'girls'
                                        ? Icons.female_outlined
                                        : Icons.male_outlined,
                                    color: ('${a['section'] ?? 'boys'}') == 'girls'
                                        ? context.goldInkColor
                                        : context.brandColor,
                                  ),
                                ),
                                title: Text('${a['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  'قسم ${('${a['section'] ?? 'boys'}') == 'girls' ? 'البنات' : 'الأولاد'} · ${a['username'] ?? ''}'
                                  '${a['must_change_password'] == true ? ' · لسه مغيرش كلمة السر' : ''}',
                                  style: const TextStyle(fontSize: AppFontSize.caption),
                                ),
                                trailing: IconButton(
                                  tooltip: 'شيل المسؤول',
                                  onPressed: () => _remove(a),
                                  icon: const Icon(Icons.person_remove_outlined),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
