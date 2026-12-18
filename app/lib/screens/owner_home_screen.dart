import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets/offline_bar.dart';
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

  /// حذف فرع نهائي: تحذير بالأرقام + كلمة سر المالك، والباك إند بيتحقق منها
  Future<void> _deleteBranch(BranchSummary branch) async {
    Map<String, dynamic>? preview;
    try {
      final res = await widget.session.api.get('/api/owner/branches/${branch.id}/delete-preview');
      preview = (res['preview'] as Map?)?.cast<String, dynamic>();
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (!mounted) return;
    final passCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final danger = Theme.of(ctx).colorScheme.error;
          return AlertDialog(
            icon: Icon(Icons.warning_amber_rounded, color: danger, size: 32),
            title: const Text('حذف الفرع نهائي'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '«${branch.name}» هيتحذف نهائي ومش هيرجع. اللي هيتمسح معاه:',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  for (final row in [
                    ['أماكن', preview?['places']],
                    ['مخدومين', preview?['people']],
                    ['زيارات', preview?['visits']],
                    ['سجلات حضور', preview?['attendance']],
                    ['افتقادات', preview?['campaigns']],
                    ['حسابات خدام وأمناء', preview?['accounts']],
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(child: Text('${row[0]}', style: const TextStyle(fontSize: AppFontSize.caption))),
                          Text('${row[1] ?? 0}', style: TextStyle(fontWeight: FontWeight.bold, color: danger)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'حسابك كمالك مش هيتمسح. اكتب كلمة السر بتاعتك عشان تأكد.',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'كلمة السر'),
                    onChanged: (_) => setLocal(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: danger),
                onPressed: passCtrl.text.isEmpty ? null : () => Navigator.of(ctx).pop(true),
                child: const Text('احذف نهائي'),
              ),
            ],
          );
        },
      ),
    );
    final password = passCtrl.text;
    passCtrl.dispose();
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.delete('/api/owner/branches/${branch.id}', {'password': password});
      if (!mounted) return;
      showInfo(context, 'الفرع اتحذف نهائي');
      _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// ريست الخدمة: تحذير أحمر + عدد كل حاجة + كلمة سر المالك
  Future<void> _reset() async {
    Map<String, dynamic> preview;
    try {
      final res = await widget.session.api.get('/api/owner/reset-preview');
      preview = (res['preview'] as Map?)?.cast<String, dynamic>() ?? const {};
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (!mounted) return;
    final people = preview['people'] ?? 0;
    final placeServants = preview['place_servants'] ?? 0;
    final campaigns = preview['campaigns'] ?? 0;
    final visits = preview['visits'] ?? 0;

    final passCtrl = TextEditingController();
    String? err;
    var busy = false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> submit() async {
            if (busy) return;
            if (passCtrl.text.isEmpty) {
              setLocal(() => err = 'اكتب كلمة سر المالك');
              return;
            }
            setLocal(() {
              busy = true;
              err = null;
            });
            try {
              await widget.session.api.post('/api/owner/reset', {'password': passCtrl.text});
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

          final danger = Theme.of(ctx).colorScheme.error;
          return AlertDialog(
            title: const Text('ريست الخدمة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: danger.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: danger.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'تحذير: ده مش هيرجع تاني.\nهيتمسح:',
                      style: TextStyle(color: danger, fontWeight: FontWeight.bold, height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$people مخدوم\n'
                    '$placeServants مسؤول مكان\n'
                    '$campaigns افتقاد\n'
                    '$visits زيارة',
                    style: const TextStyle(height: 1.8),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'هيفضل زي ما هو: الفروع، أمناء الفروع والخدام، والأماكن نفسها.',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText, height: 1.6),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'كلمة سر المالك'),
                  ),
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(err!, style: TextStyle(color: danger, fontSize: AppFontSize.body)),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: danger),
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 16, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('امسح'),
              ),
            ],
          );
        },
      ),
    );

    passCtrl.dispose();
    if (ok == true && mounted) {
      showInfo(context, 'الخدمة اترجعت من الأول');
      _load();
    }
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
      body: Column(
        children: [
          OfflineBar(api: widget.session.api, outbox: widget.session.outbox),
          Expanded(
            child: RefreshIndicator(
        onRefresh: () {
          widget.session.api.invalidateReads();
          return _load();
        },
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      BrandHeader(
                        title: 'أهلاً ${widget.session.user!.name}',
                        subtitle: 'لوحة المالك',
                        stats: [
                          HeaderStat('فروع', '${_overview.branches}'),
                          HeaderStat('أماكن', '${_overview.places}'),
                        ],
                      ),
                      Text('الفروع', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      if (_branches.isEmpty)
                        Card(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(Icons.account_tree_outlined, size: 36, color: context.faintText),
                                SizedBox(height: 8),
                                Text('مفيش فروع لسه', style: TextStyle(fontWeight: FontWeight.bold)),
                                SizedBox(height: 4),
                                Text(
                                  'ابدأ بزرار «فرع جديد»، وبعدها عيّن مسؤول للفرع.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: AppFontSize.body, color: context.mutedText),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._branches.map((b) => _BranchCard(
                              branch: b,
                              onAdmins: () => _openAdmins(b),
                              onDelete: () => _deleteBranch(b),
                            )),
                      const SizedBox(height: 12),
                      Card(
                        child: ListTile(
                          leading: Icon(Icons.restart_alt, color: context.dangerColor),
                          title: const Text('ريست', style: TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: const Text(
                            'يمسح المخدومين والمسؤولين عن الأماكن والافتقادات والزيارات. الفروع والخدام والأماكن بتفضل.',
                            style: TextStyle(height: 1.5),
                          ),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: _reset,
                        ),
                      ),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch, required this.onAdmins, required this.onDelete});
  final BranchSummary branch;
  final VoidCallback onAdmins;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.church_outlined, color: context.brandColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(branch.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
                ),
              ],
            ),
            if (branch.responsibleName != null && branch.responsibleName!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'المسؤول عن الفرع: ${branch.responsibleName}',
                  style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                ),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: (branch.adminsCount == 0 ? context.warnColor : context.brandColor).withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(AppRadius.field),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.people_outline,
                    size: AppIconSize.inline,
                    color: branch.adminsCount == 0 ? context.warnColor : context.brandColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      branch.adminsCount == 0
                          ? 'مفيش مسؤول على الفرع'
                          : 'المسؤولين (${branch.adminsCount}): ${branch.adminNames ?? ''}',
                      style: const TextStyle(fontSize: AppFontSize.caption),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _MiniStat(label: 'أماكن', value: branch.places),
                _MiniStat(label: 'خدام', value: branch.servants),
                _MiniStat(label: 'مخدومين', value: branch.people),
                _MiniStat(label: 'زيارات', value: branch.visits),
              ],
            ),
            if (branch.sections.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              const Text('تفاصيل الأقسام', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.caption)),
              const SizedBox(height: 6),
              for (final sec in branch.sections)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Icon(
                        sec.section == 'girls' ? Icons.female_outlined : Icons.male_outlined,
                        size: AppIconSize.inline,
                        color: context.brandColor,
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 46,
                        child: Text(sec.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.caption)),
                      ),
                      Expanded(
                        child: Text(
                          'أماكن ${sec.places} · مخدومين ${sec.people} · خدام ${sec.servants}'
                          ' · مسؤولين ${sec.admins} · زيارات ${sec.visits} · افتقادات ${sec.campaigns}',
                          style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onAdmins,
              icon: const Icon(Icons.manage_accounts_outlined, size: 18),
              label: const Text('إدارة المسؤولين'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onDelete,
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              icon: const Icon(Icons.delete_forever_outlined, size: 18),
              label: const Text('حذف الفرع'),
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
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('$value', maxLines: 1, style: AppText.numberSmall.copyWith(color: context.goldInkColor)),
          ),
          Text(label, style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText)),
        ],
      ),
    );
  }
}
