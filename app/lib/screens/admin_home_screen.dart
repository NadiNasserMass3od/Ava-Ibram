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
import 'feasts_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';

/// لوحة أمين الفرع. كارت الترحيب اتشال، والأقسام بقت صف واحد
/// أفقي بيتسحب، وكل تبويب فيه بحث وفلتر.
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
    'الأعياد',
  ];

  int _index = 0;

  /// فلتر القسم: null = الكل، 'boys' / 'girls'
  String? _section;



  Widget _body() {
    switch (_index) {
      case 0:
        return AdminServantsScreen(key: ValueKey('s-$_section'), session: widget.session, section: _section);
      case 1:
        return AdminCampaignsScreen(key: ValueKey('c-$_section'), session: widget.session);
      case 2:
        return AdminAssignScreen(key: ValueKey('a-$_section'), session: widget.session, section: _section);
      case 3:
        return AdminPlacesScreen(key: ValueKey('p-$_section'), session: widget.session, section: _section);
      case 4:
        return AdminReportsScreen(key: ValueKey('v-$_section'), session: widget.session);
      case 5:
        return AdminAttendanceScreen(key: ValueKey('h-$_section'), session: widget.session, section: _section);
      case 6:
        return ReportScreen(session: widget.session, embedded: true);
      case 7:
        return FeastsScreen(session: widget.session);
      default:
        return FeastsScreen(session: widget.session);
    }
  }

  /// صف تبويبات أفقي واحد بيتسحب، والظل على الحرف بيقول إن فيه تبويبات تانية
  Widget _tabsRow() {
    return SizedBox(
      height: 46,
      child: Stack(
        children: [
          ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: _sections.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final active = _index == i;
              return ChoiceChip(
                label: Text(_sections[i]),
                selected: active,
                onSelected: (_) => setState(() => _index = i),
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: AppFontSize.caption,
                  fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  color: active ? context.scheme.onPrimary : context.scheme.onSurface,
                ),
                selectedColor: context.scheme.primary,
                backgroundColor: context.scheme.surface,
                side: BorderSide(color: context.hairline),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s, vertical: AppSpace.xs),
              );
            },
          ),
          // تلاشي على الشمال (آخر التبويبات في RTL) — إشارة إن فيه كمان
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                width: 26,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Theme.of(context).scaffoldBackgroundColor,
                      Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(Icons.chevron_left, size: 18, color: context.mutedText),
                ),
              ),
            ),
          ),
        ],
      ),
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
              MaterialPageRoute(builder: (_) => FeastsScreen(session: widget.session)),
            ),
            icon: const Icon(Icons.cake_outlined),
            tooltip: 'الأعياد',
          ),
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
          // كارت الترحيب والأرقام اتشال من الشاشة دي بس
          _tabsRow(),
          // فلتر القسم اتشال: الأمين مقفول على قسمه من السيرفر،
          // والأولاد/بنات كتفصيل للمالك بس
          const Divider(height: 1),
          Expanded(child: _body()),
        ],
      ),
    );
  }
}
