import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../ui.dart';

/// بيانات الخادم: هو مين، سنة كام، من بلد إيه، والبيانات اللي هو كاتبها بنفسه
class ServantDetailScreen extends StatelessWidget {
  const ServantDetailScreen({super.key, required this.row});
  final ServantRow row;

  @override
  Widget build(BuildContext context) {
    final lines = <List<String>>[
      ['الاسم', row.name],
      ['الدور', row.roleLabel],
      if (row.sectionLabel.isNotEmpty) ['القسم', row.sectionLabel],
      ['اليوزر', row.username],
      if ((row.phone ?? '').isNotEmpty) ['الموبايل', row.phone!],
      if ((row.studyYear ?? '').isNotEmpty) ['سنة', row.studyYear!],
      if ((row.college ?? '').isNotEmpty) ['الكلية/المدرسة', row.college!],
      if ((row.country ?? '').isNotEmpty) ['البلد', row.country!],
      if ((row.fatherOfConfession ?? '').isNotEmpty) ['أب الاعتراف', row.fatherOfConfession!],
      if ((row.birthDate ?? '').isNotEmpty) ['تاريخ الميلاد', formatDate(row.birthDate!)],
      ['الحالة', row.active ? 'شغّال' : 'متعطّل'],
      if (row.mustChange) ['كلمة السر', 'لسه مغيّرش كلمة السر المؤقتة'],
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('بيانات الخادم')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < lines.length; i++) ...[
                    if (i > 0) const Divider(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(
                            lines[i][0],
                            style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            lines[i][1],
                            style: const TextStyle(fontWeight: FontWeight.bold, height: 1.6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.m),
          Card(
            child: ListTile(
              leading: Icon(Icons.home_work_outlined, color: context.brandColor),
              title: const Text('الأماكن المسندة'),
              trailing: Text(
                '${row.assignments}',
                style: AppText.numberSmall.copyWith(color: context.brandColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
