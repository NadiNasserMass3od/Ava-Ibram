import 'package:flutter/material.dart';

import '../ui.dart';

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

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// أسماء الأيام من الأحد لـ السبت، بحروف واحدة زي التقويم المطبوع
const _weekdays = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

/// بيفتح تقويم عربي RTL بأرقام لاتيني، وبيبدأ بالسنة الأول علشان الاختيار يبقى سريع.
Future<void> pickBirthDate(
  BuildContext context,
  String current,
  ValueChanged<String> onChanged,
) async {
  final parsed = DateTime.tryParse(current.split('T').first);
  final picked = await showDialog<DateTime>(
    context: context,
    builder: (_) => _BirthDatePicker(initial: parsed, today: DateTime.now()),
  );
  if (picked == null) return;
  final iso = '${picked.year.toString().padLeft(4, '0')}-'
      '${picked.month.toString().padLeft(2, '0')}-'
      '${picked.day.toString().padLeft(2, '0')}';
  onChanged(iso);
}

class _BirthDatePicker extends StatefulWidget {
  const _BirthDatePicker({required this.initial, required this.today});
  final DateTime? initial;
  final DateTime today;

  @override
  State<_BirthDatePicker> createState() => _BirthDatePickerState();
}

class _BirthDatePickerState extends State<_BirthDatePicker> {
  late int _year;
  late int _month;
  late int _day;

  @override
  void initState() {
    super.initState();
    final start = widget.initial ?? DateTime(widget.today.year - 20, widget.today.month, widget.today.day);
    _year = start.year;
    _month = start.month;
    _day = start.day;
  }

  int get _daysInMonth => DateTime(_year, _month + 1, 0).day;

  /// الأحد = 0
  int get _firstWeekday => DateTime(_year, _month, 1).weekday % 7;

  bool _isFuture(int day) {
    final d = DateTime(_year, _month, day);
    final t = DateTime(widget.today.year, widget.today.month, widget.today.day);
    return d.isAfter(t);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = context.brandColor;
    final years = [for (var y = widget.today.year; y >= 1900; y--) y];
    if (_day > _daysInMonth) _day = _daysInMonth;

    final cells = <Widget>[];
    for (var i = 0; i < _firstWeekday; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var d = 1; d <= _daysInMonth; d++) {
      final selected = d == _day;
      final disabled = _isFuture(d);
      cells.add(
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: disabled ? null : () => setState(() => _day = d),
          child: Container(
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? brand : Colors.transparent,
            ),
            child: Text(
              '$d',
              style: TextStyle(
                fontSize: 14,
                color: selected
                    ? Colors.white
                    : disabled
                        ? theme.disabledColor
                        : theme.colorScheme.onSurface,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      );
    }

    return AlertDialog(
      title: const Text('اختار تاريخ الميلاد'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _year,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'السنة', isDense: true),
                    items: [
                      for (final y in years)
                        DropdownMenuItem(value: y, child: Text('$y')),
                    ],
                    onChanged: (v) => setState(() => _year = v ?? _year),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _month,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الشهر', isDense: true),
                    items: [
                      for (var m = 1; m <= 12; m++)
                        DropdownMenuItem(value: m, child: Text(_months[m - 1])),
                    ],
                    onChanged: (v) => setState(() => _month = v ?? _month),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final w in _weekdays)
                  Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: TextStyle(fontSize: 12, color: context.mutedText, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
              children: cells,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(DateTime(_year, _month, _day)),
          child: const Text('تم'),
        ),
      ],
    );
  }
}
