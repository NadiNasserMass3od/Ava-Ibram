import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';

const Color kBrand = Color(0xFF1F5F5B);

String formatDate(String iso) {
  if (iso.isEmpty) return '';
  final parts = iso.split('-');
  if (parts.length != 3) return iso;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}

String formatDateTime(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  final d = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  final t = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  return '$d - $t';
}

void showError(BuildContext context, Object error) {
  final text = error is ApiException ? error.message : 'حصلت مشكلة: $error';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

void showInfo(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error;
    final text = e is ApiException ? e.message : 'حصلت مشكلة، جرّب تاني';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 40),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('جرّب تاني')),
          ],
        ),
      ),
    );
  }
}

/// كلمة السر المؤقتة بتظهر مرة واحدة بس، ومعاها زرار نسخ
Future<void> showTempPassword(
  BuildContext context, {
  required String password,
  required String accountLabel,
}) async {
  if (password.isEmpty) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('كلمة السر المؤقتة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('الحساب: $accountLabel'),
          const SizedBox(height: 8),
          SelectableText(
            password,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2),
          ),
          const SizedBox(height: 12),
          Text(
            'دي بتظهر مرة واحدة بس. ابعتها للخادم، وأول دخول هيفرض عليه يغيرها.',
            style: TextStyle(fontSize: 12, color: context.mutedText),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: password));
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('انسخ'),
        ),
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('تمام')),
      ],
    ),
  );
}

/// ألوان بتتغيّر مع الثيم، عشان الفاتح والغامق يشتغلوا من غير ألوان مكتوبة بالنص
extension AppThemeColors on BuildContext {
  ColorScheme get scheme => Theme.of(this).colorScheme;
  Color get mutedText => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get faintText => Theme.of(this).colorScheme.outline;
  Color get hairline => Theme.of(this).colorScheme.outlineVariant;
  Color get brandColor => Theme.of(this).colorScheme.primary;
}
