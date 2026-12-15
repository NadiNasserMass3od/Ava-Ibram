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
    // كل الحقول بتظهر دايمًا — الفاضي بيتكتب جنبه «—» عشان يبان إنه موجود
    String v(String? s) => (s == null || s.trim().isEmpty) ? '—' : s.trim();
    final lines = <List<String>>[
      ['الاسم', v(row.name)],
      ['هو مين', row.roleLabel],
      ['القسم', v(row.sectionLabel)],
      ['اليوزر', v(row.username)],
      ['الموبايل', v(row.phone)],
      ['سنة كام', v(row.studyYear)],
      ['الكلية/المدرسة', v(row.college)],
      ['من بلد', v(row.country)],
      ['أب الاعتراف', v(row.fatherOfConfession)],
      ['تاريخ الميلاد', row.birthDate == null || row.birthDate!.isEmpty ? '—' : formatDate(row.birthDate!)],
      ['الحالة', row.active ? 'شغّال' : 'متعطّل'],
      ['كلمة السر', row.mustChange ? 'لسه مغيّرش كلمة السر المؤقتة' : 'متغيّرة'],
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
