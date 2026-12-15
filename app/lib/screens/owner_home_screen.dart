import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../ui.dart';
import 'branch_admins_screen.dart';
import 'create_branch_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';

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

  Future<void> _openAdmins(BranchSummary branch) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BranchAdminsScreen(session: widget.session, branch: branch)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة المالك'),
        actions: [
          IconButton(
            tooltip: 'تقرير الخدمة',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ReportScreen(session: widget.session, owner: true)),
            ),
            icon: const Icon(Icons.insights_outlined),
          ),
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
                              _Stat(label: 'مسؤولين', value: _overview.admins),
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
                                  'ابدأ بزرار «فرع جديد»، وبعدها عيّن مسؤول للفرع.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Colors.black54),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._branches.map((b) => _BranchCard(branch: b, onAdmins: () => _openAdmins(b))),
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
  const _BranchCard({required this.branch, required this.onAdmins});
  final BranchSummary branch;
  final VoidCallback onAdmins;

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
                child: Text(
                  'المسؤول عن الفرع: ${branch.responsibleName}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: kBrand.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.people_outline, size: 18, color: kBrand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      branch.adminsCount == 0
                          ? 'مفيش مسؤول على الفرع'
                          : 'المسؤولين (${branch.adminsCount}): ${branch.adminNames ?? ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _MiniStat(label: 'أماكن', value: branch.places),
                _MiniStat(label: 'أفراد', value: branch.people),
                _MiniStat(label: 'خدام', value: branch.servants),
                _MiniStat(label: 'زيارات', value: branch.visits),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onAdmins,
              icon: const Icon(Icons.manage_accounts_outlined, size: 18),
              label: const Text('إدارة المسؤولين'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.black54)),
        ],
      ),
    );
  }
}
