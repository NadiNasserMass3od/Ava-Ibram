import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../ui.dart';
import 'create_branch_screen.dart';
import 'profile_screen.dart';
import 'set_admin_screen.dart';

class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({super.key, required this.session});
  final Session session;

  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen> {
  OwnerOverview _overview = OwnerOverview();
  List<BranchSummary> _branches = const [];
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
      final res = await widget.session.api.get('/api/owner/overview');
      final list = (res['branches'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _overview = OwnerOverview.fromJson((res['overview'] as Map?)?.cast<String, dynamic>() ?? const {});
        _branches = list.map((e) => BranchSummary.fromJson((e as Map).cast<String, dynamic>())).toList();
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

  Future<void> _createBranch() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CreateBranchScreen(session: widget.session)),
    );
    if (created == true) _load();
  }

  Future<void> _setAdmin(BranchSummary branch) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SetAdminScreen(session: widget.session, branch: branch)),
    );
    if (done == true) _load();
  }

  Future<void> _disableAdmin(BranchSummary branch) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعطيل أمين الفرع'),
        content: Text(
          'هيتعطّل حساب «${branch.adminName}» ومش هيقدر يدخل تاني.\n'
          'بيانات الفرع (الأماكن والنفر والخدام وسجل الافتقاد) هتفضل زي ما هي.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('أيوه')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.session.api.post('/api/owner/branches/${branch.id}/admin/disable', {});
      messenger.showSnackBar(const SnackBar(content: Text('اتعطّل حساب الأمين، والبيانات زي ما هي')));
      _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'حصلت مشكلة: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة المالك'),
        actions: [
          IconButton(
            tooltip: 'بياناتي',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ProfileScreen(session: widget.session)),
            ),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createBranch,
        icon: const Icon(Icons.add_business),
        label: const Text('فرع جديد'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      Text(
                        'أهلاً ${widget.session.user!.name}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                          child: Row(
                            children: [
                              _Stat(label: 'فروع', value: _overview.branches),
                              _Stat(label: 'أمناء', value: _overview.admins),
                              _Stat(label: 'خدام', value: _overview.servants),
                              _Stat(label: 'زيارات', value: _overview.visits),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('الفروع', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (_branches.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: const [
                                Icon(Icons.account_tree_outlined, size: 36, color: Colors.black38),
                                SizedBox(height: 8),
                                Text('مفيش فروع لسه', style: TextStyle(fontWeight: FontWeight.bold)),
                                SizedBox(height: 4),
                                Text(
                                  'ابدأ بزرار «فرع جديد»، وبعدها عيّن أمين خدمة للفرع.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Colors.black54),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._branches.map((b) => _BranchCard(
                              branch: b,
                              onSetAdmin: () => _setAdmin(b),
                              onDisable: b.hasAdmin ? () => _disableAdmin(b) : null,
                            )),
                    ],
                  ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch, required this.onSetAdmin, this.onDisable});
  final BranchSummary branch;
  final VoidCallback onSetAdmin;
  final VoidCallback? onDisable;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.church_outlined, color: kBrand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(branch.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ],
            ),
            if (branch.responsibleName != null && branch.responsibleName!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('المسؤول: ${branch.responsibleName}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: branch.hasAdmin ? kBrand.withValues(alpha: 0.07) : Colors.orange.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(branch.hasAdmin ? Icons.badge_outlined : Icons.person_off_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      branch.hasAdmin
                          ? 'أمين الخدمة: ${branch.adminName} (${branch.adminUsername})'
                          : 'مفيش أمين خدمة على الفرع ده',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              children: [
                Text('${branch.places} مكان', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                Text('${branch.people} نفر', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                Text('${branch.servants} خادم', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                Text('${branch.visits} زيارة', style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: onSetAdmin,
                    child: Text(branch.hasAdmin ? 'تغيير الأمين' : 'تعيين أمين'),
                  ),
                ),
                if (onDisable != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(onPressed: onDisable, child: const Text('تعطيل')),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
