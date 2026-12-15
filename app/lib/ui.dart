import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'theme.dart';
export 'design/search_filter.dart';
export 'utils/date_field.dart';
export 'utils/date_format.dart';

/// نفس لون الخدمة، بيتغيّر مع الثيم
const Color kBrand = AppPalette.brand;

void showError(BuildContext context, Object error) {
  final text = error is ApiException ? error.message : 'حصلت مشكلة: $error';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

void showInfo(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// تحميل: شكل واحد في كل الشاشات
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6)),
            if (message != null) ...[
              const SizedBox(height: AppSpace.m),
              Text(message!, style: AppText.caption.copyWith(color: context.mutedText)),
            ],
          ],
        ),
      ),
    );
  }
}

/// خطأ: شكل واحد في كل الشاشات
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
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: AppIconSize.hero, color: context.faintText),
            const SizedBox(height: AppSpace.m),
            Text(text, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: AppSpace.l),
            FilledButton(onPressed: onRetry, child: const Text('جرّب تاني')),
          ],
        ),
      ),
    );
  }
}

/// فاضي: شكل واحد في كل الشاشات
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: context.softBrand, shape: BoxShape.circle),
              child: Icon(icon, size: AppIconSize.hero, color: context.brandColor),
            ),
            const SizedBox(height: AppSpace.m),
            Text(title, textAlign: TextAlign.center, style: AppText.title),
            if (hint != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text(hint!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: context.mutedText)),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpace.l),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// كارت واحد الشكل في كل الشاشات
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.l),
    this.margin = const EdgeInsets.only(bottom: AppSpace.s),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      margin: margin,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.card), child: content),
    );
  }
}

/// عنوان قسم
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s, top: AppSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text(text, style: AppText.title)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// أماكن قسم واحد (أولاد أو بنات) في شاشات التقرير:
/// كل مكان تحت قسمه، عشان نفس اسم المكان ميتلخبطش بين الأولاد والبنات.
class SectionPlacesCard extends StatelessWidget {
  const SectionPlacesCard({super.key, required this.label, required this.girls, required this.places});

  final String label;
  final bool girls;
  final List<Map<String, dynamic>> places;

  int _n(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

  String _place(dynamic p) {
    final m = (p as Map).cast<String, dynamic>();
    final flat = '${m['address'] ?? ''}';
    final apt = (m['apartment_no'] as String?) ?? '';
    return apt.isEmpty ? flat : '$flat — شقة $apt';
  }

  @override
  Widget build(BuildContext context) {
    final tint = girls ? context.goldInkColor : context.brandColor;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: tint.withValues(alpha: 0.15),
                  child: Icon(girls ? Icons.female_outlined : Icons.male_outlined, size: 16, color: tint),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
                ),
                Text('${places.length} مكان', style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText)),
              ],
            ),
            const SizedBox(height: 6),
            if (places.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('مفيش أماكن في القسم ده.', style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText)),
              )
            else
              for (var i = 0; i < places.length; i++) ...[
                if (i > 0) Divider(height: 1, color: context.hairline),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(_place(places[i]), style: const TextStyle(fontSize: AppFontSize.caption))),
                      const SizedBox(width: 8),
                      Text('${_n(places[i]['people'])}', style: const TextStyle(fontSize: AppFontSize.caption, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

/// رقم كبير مع ليبل — نفس الشكل في كل الشاشات
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.icon, this.compact = false});

  final String label;
  final String value;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpace.s,
        vertical: compact ? AppSpace.s : AppSpace.m,
      ),
      decoration: BoxDecoration(
        color: context.softBrand,
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSize.inline, color: context.brandColor),
            const SizedBox(height: AppSpace.xxs),
          ],
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: compact
                ? AppText.numberSmall.copyWith(color: context.goldInkColor)
                : AppText.number.copyWith(color: context.goldInkColor),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppText.micro.copyWith(color: context.mutedText),
          ),
        ],
      ),
    );
  }
}

/// تاج حالة (مفتوحة / خلصت / حاضر / غايب)
class StatusTag extends StatelessWidget {
  const StatusTag({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.micro.copyWith(color: color),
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
          Text('الحساب: $accountLabel', style: AppText.body),
          const SizedBox(height: AppSpace.s),
          SelectableText(
            password,
            style: AppText.number.copyWith(letterSpacing: 2),
          ),
          const SizedBox(height: AppSpace.m),
          Text(
            'دي بتظهر مرة واحدة بس. ابعتها للخادم، وأول دخول هيفرض عليه يغيرها.',
            style: AppText.caption.copyWith(color: context.mutedText),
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
  Color get dangerColor => Theme.of(this).colorScheme.error;
  Color get warnColor => Theme.of(this).brightness == Brightness.dark ? AppPalette.warningDark : AppPalette.warning;
  Color get okColor => Theme.of(this).brightness == Brightness.dark ? AppPalette.successDark : AppPalette.success;
  Color get goldInkColor => Theme.of(this).brightness == Brightness.dark ? AppPalette.gold : AppPalette.goldInk;
  Color get softBrand => Theme.of(this).colorScheme.primary.withValues(alpha: 0.10);
  Color get softSurface => Theme.of(this).colorScheme.surface;
}


/// شعار الخدمة: الصورة المعتمدة جوّه التطبيق.
/// لو الصورة لسه بتحمّل أو مش بترسم، بتظهر علامة مرسومة بدالها (مش هتفضل ظاهرة لو الصورة اشتغلت).
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 84, this.onDark = true});

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: kBrandGradient,
        border: Border.all(color: AppPalette.gold, width: size > 60 ? 3 : 2),
      ),
      child: Icon(
        Icons.church_outlined,
        size: size * 0.46,
        color: onDark ? Colors.white : AppPalette.brand,
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          mark,
          ClipOval(
            child: Image.asset(
              'assets/icon.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

/// رقم في الهيدر: ذهبي كبير فوق الأخضر الغامق
class HeaderStat {
  const HeaderStat(this.label, this.value);
  final String label;
  final String value;
}

/// الهيدر الأخضر الغامق المتدرّج: عنوان الشاشة وأرقامها
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.stats = const [],
    this.leading,
    this.margin = const EdgeInsets.only(bottom: AppSpace.l),
  });

  final String title;
  final String? subtitle;
  final List<HeaderStat> stats;
  final Widget? leading;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: [
          BoxShadow(color: AppPalette.brand.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: AppSpace.m)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlexArabic',
                        fontSize: AppFontSize.title,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'PlexArabic',
                          fontSize: AppFontSize.caption,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: AppSpace.l),
            Row(
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: AppSpace.m),
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  Expanded(child: _HeaderStatTile(stat: stats[i])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// كارت متدرّج بأرقام ذهبية وصفوف متساوية — نفس لغة هيدر الشاشة،
/// بس لصفوف أرقام تحت بعض (٣ + ٢ مثلًا) من غير ما يبان مبعثر.
class BrandStatsCard extends StatelessWidget {
  const BrandStatsCard({
    super.key,
    required this.title,
    required this.rows,
    this.margin = const EdgeInsets.only(bottom: AppSpace.l),
  });

  final String title;
  final List<List<HeaderStat>> rows;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: [
          BoxShadow(color: AppPalette.brand.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'PlexArabic',
              fontSize: AppFontSize.title,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.3,
            ),
          ),
          for (var r = 0; r < rows.length; r++) ...[
            SizedBox(height: r == 0 ? AppSpace.m : AppSpace.l),
            Row(
              children: [
                for (var i = 0; i < rows[r].length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: AppSpace.m),
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  Expanded(child: _HeaderStatTile(stat: rows[r][i])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderStatTile extends StatelessWidget {
  const _HeaderStatTile({required this.stat});

  final HeaderStat stat;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            stat.value,
            maxLines: 1,
            style: AppText.number.copyWith(color: AppPalette.gold),
          ),
        ),
        const SizedBox(height: AppSpace.xxs),
        // اللافتة بتصغر بدل ما تتقطع لو الأرقام كتير في صف واحد
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            stat.label,
            maxLines: 1,
            style: AppText.micro.copyWith(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ),
      ],
    );
  }
}
