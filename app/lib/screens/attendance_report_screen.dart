import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// تقرير يوم حضور: عدّاد وأسماء الحاضرين والغايبين والمعتذرين،
/// ورسالة جاهزة للجروب مع نسخ ومشاركة.
class AttendanceReportScreen extends StatefulWidget {
  const AttendanceReportScreen({super.key, required this.session, required this.day});

  final Session session;
  final String day;

  @override
  State<AttendanceReportScreen> createState() => _AttendanceReportScreenState();
}

class _AttendanceReportScreenState extends State<AttendanceReportScreen> {
  List<Map<String, dynamic>> _rows = const [];
  String _section = 'boys';
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.get('/api/admin/attendance?day=${widget.day}');
      final list = ((res['rows'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
      if (!mounted) return;
      setState(() {
        _rows = list;
        // لو مفيش أولاد مسجلين، افتح على البنات
        _section = list.any((r) => '${r['section'] ?? 'boys'}' == 'boys') ? 'boys' : 'girls';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  String get _sectionLabel => _section == 'girls' ? 'بنات' : 'أولاد';

  int _countOf(String sec) => _rows.where((r) => '${r['section'] ?? 'boys'}' == sec).length;

  /// صفوف القسم المختار بس — كل قسم ليه رسالته لوحده
  List<Map<String, dynamic>> get _sectionRows => [
        for (final r in _rows)
          if ('${r['section'] ?? 'boys'}' == _section) r,
      ];

  List<String> _names(String status) => [
        for (final r in _sectionRows)
          if ('${r['status'] ?? 'not_set'}' == status) '${r['name'] ?? ''}'.trim(),
      ].where((n) => n.isNotEmpty).toList();

  /// الرسالة اللي بتنزل الجروب: عربي مصري بسيط، من غير أرقام تليفونات
  String get _message {
    final absent = _names('absent');
    final excused = _names('excused');
    final present = _names('present');
    final buffer = StringBuffer()
      ..writeln('ياريت نفتقد أخواتنا اللي غابوا أو اعتذروا عن الحضور النهاردة')
      ..writeln('يوم ${formatDate(widget.day)} — قسم $_sectionLabel');
    if (absent.isEmpty && excused.isEmpty) {
      buffer.write('\nكلنا حاضرين النهاردة 🤍 (${present.length})');
      return buffer.toString().trim();
    }
    if (absent.isNotEmpty) buffer.write('\nغابوا (${absent.length}): ${absent.join('، ')}');
    if (excused.isNotEmpty) buffer.write('\nاعتذروا (${excused.length}): ${excused.join('، ')}');
    buffer.write('\n\nحضروا: ${present.length}');
    return buffer.toString().trim();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _message));
    if (mounted) showInfo(context, 'الرسالة اتنسخت');
  }

  Future<void> _share() async {
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(_message)}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showInfo(context, 'مقدرتش أفتح واتساب، استخدم «نسخ»');
  }

  Widget _group(BuildContext context, String title, List<String> names, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
              ),
              StatusTag(label: '${names.length}', color: color),
            ],
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            names.isEmpty ? 'مفيش حد' : names.join('، '),
            style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText, height: 1.6),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final absent = _names('absent');
    final excused = _names('excused');
    final present = _names('present');
    return Scaffold(
      appBar: AppBar(title: dateTitle('تقرير', widget.day)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(AppSpace.m),
                  children: [
                    if (_countOf('boys') > 0 && _countOf('girls') > 0) ...[
                      Row(
                        children: [
                          for (final opt in const [['boys', 'أولاد'], ['girls', 'بنات']])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                              child: ChoiceChip(
                                label: Text(opt[1]),
                                selected: _section == opt[0],
                                onSelected: (_) => setState(() => _section = opt[0]),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.m),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.m),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(child: _count(context, 'حاضر', present.length, context.okColor)),
                                Expanded(child: _count(context, 'غايب', absent.length, context.dangerColor)),
                                Expanded(child: _count(context, 'اعتذر', excused.length, context.warnColor)),
                              ],
                            ),
                            _group(context, 'الحاضرين', present, context.okColor),
                            _group(context, 'الغايبين', absent, context.dangerColor),
                            _group(context, 'المعتذرين', excused, context.warnColor),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.m),
                    Card(
                      color: context.brandColor.withValues(alpha: 0.06),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.m),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'رسالة جروب $_sectionLabel',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            SelectableText(
                              _message,
                              style: const TextStyle(fontSize: AppFontSize.body, height: 1.7),
                            ),
                            const SizedBox(height: AppSpace.m),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _copy,
                                    icon: const Icon(Icons.copy_all_outlined, size: 18),
                                    label: const Text('نسخ'),
                                  ),
                                ),
                                const SizedBox(width: AppSpace.s),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _share,
                                    icon: const Icon(Icons.share_outlined, size: 18),
                                    label: const Text('مشاركة'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              'التطبيق مش بيبعت لوحده — إنت اللي تختار الجروب وتبعتها.',
                              style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _count(BuildContext context, String label, int value, Color color) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$value', style: AppText.numberSmall.copyWith(color: color)),
        ),
        Text(label, style: TextStyle(fontSize: AppFontSize.micro, color: context.mutedText)),
      ],
    );
  }
}
