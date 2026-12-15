import 'package:flutter/material.dart';

import '../offline.dart';
import '../theme.dart';
import '../ui.dart';

/// الحاجات اللي اتسجلت وانت مفيش نت، واللي السيرفر رفضها
class OutboxScreen extends StatelessWidget {
  const OutboxScreen({super.key, required this.outbox});

  final Outbox outbox;

  static String _when(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${d.day}/${d.month} — $h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('حاجات مستنية تترفع'),
        actions: [
          IconButton(
            tooltip: 'ارفع دلوقتي',
            onPressed: () async {
              await outbox.flush();
              if (!context.mounted) return;
              final left = outbox.pendingCount;
              showInfo(
                context,
                left == 0 ? 'كله اترفع' : 'لسه مفيش نت — $left حاجة مستنية',
              );
            },
            icon: const Icon(Icons.cloud_upload_outlined),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: outbox,
        builder: (context, _) {
          final ops = outbox.all;
          if (ops.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline, size: 40, color: context.okColor),
                    const SizedBox(height: 8),
                    const Text('مفيش حاجة مستنية — كله مرفوع', textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            children: [
              for (final op in ops)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              op.state == OpState.rejected ? Icons.error_outline : Icons.schedule,
                              size: 18,
                              color: op.state == OpState.rejected ? context.dangerColor : context.warnColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                op.label.isEmpty ? 'عملية' : op.label,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            Text(
                              op.state == OpState.rejected ? 'مرفوضة' : 'مستنية',
                              style: TextStyle(
                                fontSize: AppFontSize.micro,
                                color: op.state == OpState.rejected ? context.dangerColor : context.mutedText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _when(op.createdAt),
                          style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                        ),
                        if (op.state == OpState.rejected) ...[
                          const SizedBox(height: 6),
                          Text(
                            op.error ?? 'السيرفر رفض العملية',
                            style: TextStyle(fontSize: AppFontSize.caption, color: context.dangerColor),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => outbox.retry(op.id),
                                child: const Text('جرّب تاني'),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => outbox.remove(op.id),
                                child: Text('امسحها', style: TextStyle(color: context.dangerColor)),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
