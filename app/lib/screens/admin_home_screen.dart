import 'package:flutter/material.dart';

import '../session.dart';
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
        return ReportScreen(session: widget.session);
    }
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
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _sections.length; i++)
                  ChoiceChip(
                    label: Text(_sections[i]),
                    selected: _index == i,
                    onSelected: (_) => setState(() => _index = i),
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: _index == i ? FontWeight.bold : FontWeight.normal,
                      color: _index == i ? context.scheme.onPrimary : context.scheme.onSurface,
                    ),
                    selectedColor: context.scheme.primary,
                    backgroundColor: context.scheme.surface,
                    side: BorderSide(color: context.hairline),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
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
