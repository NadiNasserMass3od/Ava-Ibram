import 'package:flutter/material.dart';

import '../session.dart';
import 'admin_assign_screen.dart';
import 'admin_attendance_screen.dart';
import 'admin_campaigns_screen.dart';
import 'admin_places_screen.dart';
import 'admin_reports_screen.dart';
import 'report_screen.dart';
import 'admin_servants_screen.dart';
import 'profile_screen.dart';

/// لوحة أمين الفرع: الخدام والحسابات، الافتقادات، الإسناد، الأماكن والمخدومين
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    final user = session.user!;
    final branch = user.branchName.isEmpty ? 'الخدمة' : user.branchName;
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        appBar: AppBar(
          title: Text('إدارة $branch'),
          actions: [
            IconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfileScreen(session: session)),
              ),
              icon: const Icon(Icons.account_circle_outlined),
              tooltip: 'بياناتي',
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'الخدام'),
              Tab(text: 'الافتقادات'),
              Tab(text: 'الإسناد'),
              Tab(text: 'الأماكن والمخدومين'),
              Tab(text: 'سجل الزيارات'),
              Tab(text: 'الحضور'),
              Tab(text: 'التقرير'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            AdminServantsScreen(session: session),
            AdminCampaignsScreen(session: session),
            AdminAssignScreen(session: session),
            AdminPlacesScreen(session: session),
            AdminReportsScreen(session: session),
            AdminAttendanceScreen(session: session),
            ReportScreen(session: session),
          ],
        ),
      ),
    );
  }
}
