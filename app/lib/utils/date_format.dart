import 'package:flutter/material.dart';

import '../theme.dart';

/// كل تاريخ في التطبيق بيتنسّق من هنا وبس.
/// الصيغة: yyyy/MM/dd — السنة على الشمال، وبعدها الشهر، وبعدها اليوم.
/// (يعني 2026/12/15)
String formatDate(String iso) {
  if (iso.isEmpty) return '';
  final parts = iso.split('-');
  if (parts.length != 3) return ltr(iso);
  return ltr('${parts[0]}/${parts[1]}/${parts[2]}');
}

/// تاريخ ووقت: 2026/12/15 - 19:30
String formatDateTime(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return ltr(iso);
  final d = '${dt.year.toString().padLeft(4, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}';
  final t = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  return ltr('$d - $t');
}

/// عزل اتجاه: بيخلّي الأرقام والتواريخ تتقرأ من الشمال لليمين جوّه الجملة العربية.
/// LRI (U+2066) قبل النص و PDI (U+2069) بعده.
String ltr(String text) {
  if (text.isEmpty) return text;
  return '\u2066$text\u2069';
}

/// التاريخ من غير علامات عزل — للاستخدام جوّه Directionality(ltr).
String plainDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return iso;
  return '${parts[0]}/${parts[1]}/${parts[2]}';
}

/// تاريخ بيتعرض لوحده في اتجاه LTR صريح، فمفيش أي احتمال إنه يتقلب.
Widget ltrDate(String iso, {TextStyle? style}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Text(plainDate(iso), style: style),
  );
}

/// عنوان شريط علوي فيه تاريخ: الكلمة عربية، والتاريخ جوّه اتجاه LTR صريح.
Widget dateTitle(String label, String iso) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label),
      const SizedBox(width: 8),
      ltrDate(
        iso,
        style: const TextStyle(fontSize: AppFontSize.title, fontWeight: FontWeight.w600, letterSpacing: 0.3),
      ),
    ],
  );
}

/// بياخد تاريخ مكتوب سنة/شهر/يوم (أو سنة-شهر-يوم) ويرجّعه ISO yyyy-MM-dd.
/// بيرجّع null لو مش صالح.
String? isoFromPlainDate(String text) {
  final clean = text.trim().replaceAll('/', '-');
  final parts = clean.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (y < 1900 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime(y, m, d);
  if (dt.month != m || dt.day != d) return null;
  return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
}
