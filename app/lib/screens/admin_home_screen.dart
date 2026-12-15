import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_assign_screen.dart';
import 'admin_attendance_screen.dart';
import 'admin_campaigns_screen.dart';
import 'admin_places_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_servants_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';

/// لوحة أمين الفرع. الأقسام في شرايط بتلتف على أكتر من سطر،
/// عشان كل قسم يبان كامل على أي مقاس تليفون من غير قص ولا سكرول أفقي.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  static const _sections = <String>[
    'الخدام',
    'الافتقادات',
    'مسؤول كل مكان',
    'الأماكن',
    'الزيارات',
    'الحضور',
    'التقرير',
  ];

  int _index = 0;
  Map<String, dynamic> _totals = const {};

  @override
  void initState() {
    super.initState();
    _loadTotals();
  }

  /// أرقام الفرع في الهيدر — لو الخدمة رجّعت خطأ، الهيدر بيفضل من غير أرقام
  Future<void> _loadTotals() async {
    try {
      final res = await widget.session.api.get('/api/admin/report');
      final totals = (res['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
      if (mounted) setState(() => _totals = totals);
    } catch (_) {
      // مفيش أرقام، الشاشة شغالة عادي
    }
  }

  Widget _body() {
    switch (_index) {
      case 0:
        return AdminServantsScreen(session: widget.session);
      case 1:
        return AdminCampaignsScreen(session: widget.session);
      case 2:
        return AdminAssignScreen(session: widget.session);
      case 3:
        return AdminPlacesScreen(session: widget.session);
      case 4:
        return AdminReportsScreen(session: widget.session);
      case 5:
        return AdminAttendanceScreen(session: widget.session);
      default:
        return ReportScreen(session: widget.session, embedded: true);
    }
  }

  /// صف شرايط بعرض متساوي — ٤ فوق و٣ تحت، عشان مفيش سطر فيه قسم لوحده
  Widget _chipRow(int from, int to) {
    return Row(
      children: [
        for (var i = from; i < to; i++) ...[
          if (i > from) const SizedBox(width: AppSpace.s),
          Expanded(
            child: ChoiceChip(
              label: SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_sections[i], maxLines: 1),
                ),
              ),
              selected: _index == i,
              onSelected: (_) => setState(() => _index = i),
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: AppFontSize.caption,
                fontWeight: _index == i ? FontWeight.bold : FontWeight.normal,
                color: _index == i ? context.scheme.onPrimary : context.scheme.onSurface,
              ),
              selectedColor: context.scheme.primary,
              backgroundColor: context.scheme.surface,
              side: BorderSide(color: context.hairline),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s, vertical: AppSpace.xs),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user!;
    final branch = user.branchName.isEmpty ? 'الخدمة' : user.branchName;
    return Scaffold(
      appBar: AppBar(
        title: Text('إدارة $branch'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ProfileScreen(session: widget.session)),
            ),
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'بياناتي',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: BrandHeader(
              title: 'أهلاً ${user.name}',
              subtitle: '$branch — أمين الفرع',
              margin: EdgeInsets.zero,
              stats: _totals.isEmpty
                  ? const []
                  : [
                      HeaderStat('أماكن', '${_totals['places'] ?? 0}'),
                      HeaderStat('خدام', '${_totals['servants'] ?? 0}'),
                      HeaderStat('مخدومين', '${_totals['people'] ?? 0}'),
                    ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              children: [
                _chipRow(0, 4),
                const SizedBox(height: AppSpace.s),
                _chipRow(4, _sections.length),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _body()),
        ],
      ),
    );
  }
}
