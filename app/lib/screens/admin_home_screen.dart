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

  /// الأمين بيبقى مقفول على قسمه من الباك إند، فالفلتر بيظهر لأمين الخدمة والمالك
  bool get _canPickSection {
    final role = widget.session.user?.role;
    return role == 'owner' || role == 'service_admin';
  }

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

  /// فلتر أولاد/بنات — بيغيّر البيانات اللي كل تبويب بيجيبها
  Widget _sectionRow() {
    const options = <String?>[null, 'boys', 'girls'];
    const labels = <String, String>{'': 'الكل', 'boys': 'أولاد', 'girls': 'بنات'};
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          Icon(Icons.call_split, size: AppIconSize.inline, color: context.mutedText),
          const SizedBox(width: 6),
          Text('القسم', style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText)),
          const SizedBox(width: 8),
          for (final opt in options) ...[
            ChoiceChip(
              label: Text(labels[opt ?? ''] ?? 'الكل'),
              selected: _section == opt,
              showCheckmark: false,
              onSelected: (_) => setState(() => _section = opt),
              labelStyle: TextStyle(
                fontSize: AppFontSize.caption,
                fontWeight: _section == opt ? FontWeight.bold : FontWeight.normal,
                color: _section == opt ? context.scheme.onPrimary : context.scheme.onSurface,
              ),
              selectedColor: context.scheme.primary,
              backgroundColor: context.scheme.surface,
              side: BorderSide(color: context.hairline),
            ),
            const SizedBox(width: 8),
          ],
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
          if (_canPickSection) _sectionRow(),
          const Divider(height: 1),
          Expanded(child: _body()),
        ],
      ),
    );
  }
}
