import 'package:flutter/material.dart';

import 'date_format.dart';

/// حقل تاريخ الميلاد: مش كتابة، بيفتح تقويم.
/// بيعرض التاريخ بصيغة yyyy/MM/dd من دالة التاريخ الموحدة،
/// ويرجّع القيمة بصيغة ISO (yyyy-MM-dd) للـAPI.
class BirthDateField extends StatelessWidget {
  const BirthDateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'تاريخ الميلاد',
    this.gap = 0,
  });

  /// القيمة الحالية بصيغة ISO، أو فاضية.
  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final shown = value.isEmpty ? '' : plainDate(value.split('T').first);
    return Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => pickBirthDate(context, value, onChanged),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.calendar_month_outlined, size: 20),
          ),
          isEmpty: shown.isEmpty,
          child: shown.isEmpty
              ? null
              : Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(shown),
                  ),
                ),
        ),
      ),
    );
  }
}

/// بيفتح التقويم بالعربي، وبيبدأ من قايمة السنين علشان الاختيار يبقى سريع.
Future<void> pickBirthDate(
  BuildContext context,
  String current,
  ValueChanged<String> onChanged,
) async {
  final now = DateTime.now();
  final parsed = DateTime.tryParse(current.split('T').first);
  final initial = parsed ?? DateTime(now.year - 20, now.month, now.day);
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    initialDatePickerMode: DatePickerMode.year,
    firstDate: DateTime(1900),
    lastDate: now,
    helpText: 'اختار تاريخ الميلاد',
    cancelText: 'إلغاء',
    confirmText: 'تم',
    fieldLabelText: 'التاريخ',
    errorFormatText: 'اكتب التاريخ صح',
    errorInvalidText: 'التاريخ ده مش موجود',
  );
  if (picked == null) return;
  final iso = '${picked.year.toString().padLeft(4, '0')}-'
      '${picked.month.toString().padLeft(2, '0')}-'
      '${picked.day.toString().padLeft(2, '0')}';
  onChanged(iso);
}
