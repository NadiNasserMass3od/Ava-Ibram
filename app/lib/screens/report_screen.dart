import 'package:flutter/material.dart';

import '../session.dart';
import 'branch_report_screen.dart';
import '../theme.dart';
import '../ui.dart';

/// تقرير الفرع: الأماكن، عدد المخدومين في كل مكان، إجمالي الناس، الخدام، والمسؤولين.
/// المالك بيشوف كل فرع لوحده + إجمالي الخدمة.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.session, this.owner = false, this.embedded = false});
  final Session session;
  final bool owner;

  /// جوّه تبويب: مفيش سهم رجوع جانب العنوان، الشريط فوق بس هو اللي بيرجع
  final bool embedded;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  List<Map<String, dynamic>> _branches = const [];
  Map<String, dynamic> _totals = const {};
  // القسم اللي الأمين مقفول عليه (فاضي للمالك)
  String? _section;
  bool _loading = true;
  Object? _error;
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
      final res = await widget.session.api.get(widget.owner ? '/api/owner/report' : '/api/admin/report');
      if (!mounted) return;
      setState(() {
        _branches = ((res['branches'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        _totals = (res['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
        _section = res['section'] is String ? res['section'] as String : null;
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

  int _n(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: Text(widget.owner ? 'تقرير الخدمة' : _section == null ? 'تقرير الفرع' : 'تقرير قسم ${_sectionName(_section!)}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: () {
                    widget.session.api.invalidateReads();
                    return _load();
                  },
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      SearchFilterBar(
                        controller: _searchCtrl,
                        hint: 'دوّر باسم المكان أو الفرع',
                        onChanged: (v) => setState(() => _q = v),
                      ),
                      if (widget.owner)
                        BrandStatsCard(
                          title: 'إجمالي الخدمة',
                          // صف واحد بخمس أرقام — أنضف من صفين ٣ و٢
                          rows: [
                            [
                              HeaderStat('فروع', '${_n(_totals['branches'])}'),
                              HeaderStat('أماكن', '${_n(_totals['places'])}'),
                              HeaderStat('مخدومين', '${_n(_totals['people'])}'),
                              HeaderStat('خدام', '${_n(_totals['servants'])}'),
                              HeaderStat('مسؤولين', '${_n(_totals['admins'])}'),
                            ],
                          ],
                        ),
                      const SizedBox(height: 8),
                      for (final b in _branches)
                        _BranchReport(
                          branch: b,
                          n: _n,
                          query: _q,
                          onlySection: widget.owner ? null : _section,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BranchReportScreen(session: widget.session, branch: b),
                            ),
                          ),
                        ),
                      if (_branches.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'مفيش فروع لسه.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.mutedText),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _BranchReport extends StatelessWidget {
  const _BranchReport({required this.branch, required this.n, this.query = '', this.onTap, this.onlySection});
  final Map<String, dynamic> branch;
  final int Function(dynamic) n;
  final String query;
  final VoidCallback? onTap;

  /// أمين الفرع بيشوف قسمه بس — المالك بيشوف القسمين
  final String? onlySection;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final all = ((branch['places_detail'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    final places = all.where((p) {
      if (q.isEmpty) return true;
      return '${p['address'] ?? ''}'.toLowerCase().contains(q) ||
          '${branch['branch_name'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.church_outlined, color: context.brandColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${branch['branch_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title),
                  ),
                ),
                Icon(Icons.chevron_left, size: AppIconSize.inline, color: context.mutedText),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _Stat(label: 'أماكن', value: n(branch['places'])),
                _Stat(label: 'مخدومين', value: n(branch['people'])),
                _Stat(label: 'خدام', value: n(branch['servants'])),
                _Stat(label: 'مسؤولين', value: n(branch['admins'])),
              ],
            ),
            const Divider(height: 22),
            const Text('المخدومين في كل مكان', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
            const SizedBox(height: 8),
            // الأماكن متقسمة أولاد وبنات: نفس اسم المكان ممكن يتكرر في القسمين.
            // أمين الفرع بيشوف قسمه بس، والمالك بيشوف القسمين.
            for (final g in const [
              ['boys', 'أولاد', false],
              ['girls', 'بنات', true],
            ])
              if (onlySection == null || onlySection == g[0])
                SectionPlacesCard(
                  label: g[1] as String,
                  girls: g[2] as bool,
                  places: places.where((p) => (p['section'] ?? 'boys') == g[0]).toList(),
                ),
          ],
        ),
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
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('$value', maxLines: 1, style: AppText.numberSmall.copyWith(color: context.goldInkColor)),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText),
          ),
        ],
      ),
    );
  }
}

/// اسم القسم بالعربي (أولاد/بنات)
String _sectionName(String s) => s == 'girls' ? 'البنات' : 'الأولاد';
