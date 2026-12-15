import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_home_screen.dart';

/// تفاصيل فرع واحد في التقرير: إجمالي الفرع فوق، وتحته قسم أولاد وقسم بنات
/// بالأرقام، والفرع بيجمع الاتنين.
class BranchReportScreen extends StatelessWidget {
  const BranchReportScreen({super.key, required this.session, required this.branch});
  final Session session;
  final Map<String, dynamic> branch;

  int _n(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

  List<Map<String, dynamic>> get _sections => ((branch['sections_detail'] as List?) ?? const [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();

  @override
  Widget build(BuildContext context) {
    final places = ((branch['places_detail'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('${branch['branch_name'] ?? ''}'),
        actions: [
          IconButton(
            tooltip: 'إدارة الفرع',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AdminHomeScreen(
                  session: session,
                  branchId: '${branch['branch_id'] ?? ''}',
                  branchName: '${branch['branch_name'] ?? ''}',
                ),
              ),
            ),
            icon: const Icon(Icons.admin_panel_settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          _TotalCard(
            title: 'إجمالي الفرع',
            stats: [
              ['أماكن', _n(branch['places'])],
              ['مخدومين', _n(branch['people'])],
              ['خدام', _n(branch['servants'])],
              ['مسؤولين', _n(branch['admins'])],
            ],
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text('الأقسام', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
          ),
          if (_sections.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'مفيش بيانات أقسام على الفرع ده.',
                  style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                ),
              ),
            )
          else
            for (final sec in _sections) ...[
              _SectionCard(
                label: (sec['section'] ?? 'boys') == 'girls' ? 'بنات' : 'أولاد',
                girls: (sec['section'] ?? 'boys') == 'girls',
                stats: [
                  ['أماكن', _n(sec['places'])],
                  ['مخدومين', _n(sec['people'])],
                  ['خدام', _n(sec['servants'])],
                  ['افتقادات', _n(sec['campaigns'])],
                ],
              ),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text('المخدومين في كل مكان', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
          ),
          if (places.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'مفيش أماكن على الفرع.',
                  style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < places.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: context.hairline),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                [
                                  '${places[i]['address'] ?? ''}',
                                  if ((places[i]['apartment_no'] as String?)?.isNotEmpty == true)
                                    'شقة ${places[i]['apartment_no']}',
                                ].join(' — '),
                                style: const TextStyle(fontSize: AppFontSize.caption),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${_n(places[i]['people'])}',
                              style: const TextStyle(fontSize: AppFontSize.caption, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.title, required this.stats});
  final String title;
  final List<List<dynamic>> stats;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.summarize_outlined, size: AppIconSize.inline, color: context.brandColor),
                const SizedBox(width: 6),
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final s in stats)
                  Expanded(
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${s[1]}',
                            maxLines: 1,
                            style: AppText.numberSmall.copyWith(color: context.goldInkColor),
                          ),
                        ),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          '${s[0]}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.label, required this.girls, required this.stats});
  final String label;
  final bool girls;
  final List<List<dynamic>> stats;

  @override
  Widget build(BuildContext context) {
    final tint = girls ? context.goldInkColor : context.brandColor;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: tint.withValues(alpha: 0.15),
                  child: Icon(girls ? Icons.female_outlined : Icons.male_outlined, size: 16, color: tint),
                ),
                const SizedBox(width: 8),
                Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final s in stats)
                  Expanded(
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${s[1]}',
                            maxLines: 1,
                            style: AppText.numberSmall.copyWith(color: context.goldInkColor),
                          ),
                        ),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          '${s[0]}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
