import 'package:flutter/material.dart';

import '../api.dart';
import '../offline.dart';
import '../theme.dart';
import '../ui.dart';
import '../screens/outbox_screen.dart';

/// شريط رفيع تحت العنوان: بيقول للمستخدم إن فيه حاجات مستنية تترفع،
/// أو إن اللي قدامه بيانات محفوظة لأن مفيش نت.
class OfflineBar extends StatelessWidget {
  const OfflineBar({super.key, required this.api, required this.outbox});

  final Api api;
  final Outbox? outbox;

  static String _clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }

  static String _when(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'النهاردة ${_clock(at)}';
    if (diff == 1) return 'امبارح ${_clock(at)}';
    if (diff < 7) return 'من $diff أيام ${_clock(at)}';
    return '${at.day}/${at.month}/${at.year} ${_clock(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final box = outbox;
    if (box == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Listenable.merge([box, api.syncTick]),
      builder: (context, _) {
        final pending = box.pendingCount;
        final rejected = box.rejectedCount;
        final offline = api.servedFromCache;
        final prefetching = api.prefetching.value;

        if (pending == 0 && rejected == 0 && !offline && !prefetching) {
          return const SizedBox.shrink();
        }

        late final String text;
        late final IconData icon;
        late final Color tint;
        if (prefetching && pending == 0 && rejected == 0) {
          text = 'بينزّل بيانات الخدمة مرة واحدة…';
          icon = Icons.cloud_download_outlined;
          tint = context.mutedText;
        } else if (rejected > 0) {
          text = 'فيه $rejected حاجة السيرفر رفضها — محتاجة مراجعة';
          icon = Icons.error_outline;
          tint = context.dangerColor;
        } else if (pending > 0) {
          text = box.flushing
              ? 'بترفع $pending حاجة مستنية…'
              : 'فيه $pending حاجة مستنية تترفع — هتترفع لوحدها أول ما النت يرجع';
          icon = box.flushing ? Icons.sync : Icons.cloud_upload_outlined;
          tint = context.warnColor;
        } else {
          final at = api.cacheAt;
          text = at == null ? 'مفيش نت — بتشوف بيانات محفوظة' : 'مفيش نت — بيانات محفوظة (${_when(at)})';
          icon = Icons.cloud_off_outlined;
          tint = context.mutedText;
        }

        return Material(
          color: tint.withValues(alpha: 0.10),
          child: InkWell(
            onTap: (pending > 0 || rejected > 0)
                ? () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => OutboxScreen(outbox: box)),
                    )
                : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: tint),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(fontSize: AppFontSize.caption, color: tint, height: 1.4),
                    ),
                  ),
                  if (box.flushing)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: tint),
                    )
                  else if (pending > 0 || rejected > 0)
                    Icon(Icons.chevron_left, size: AppFontSize.caption, color: tint),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
