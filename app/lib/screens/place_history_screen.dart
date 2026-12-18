import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// سجل تغييرات موقع المكان في شاشة لوحدها.
/// كل سجل ليه «معاينة» (تشوف المكان على الخريطة من غير ما تغيّر حاجة)
/// و«إرجاع» (ترجّع المكان للموقع اللي في السجل ده).
class PlaceHistoryScreen extends StatefulWidget {
  const PlaceHistoryScreen({
    super.key,
    required this.session,
    required this.placeId,
    this.placeLabel,
  });

  final Session session;
  final String placeId;
  final String? placeLabel;

  @override
  State<PlaceHistoryScreen> createState() => _PlaceHistoryScreenState();
}

class _PlaceHistoryScreenState extends State<PlaceHistoryScreen> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  Object? _error;
  String? _busyId;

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
      final res = await widget.session.api.get('/api/places/${widget.placeId}/location/history');
      if (!mounted) return;
      setState(() {
        _rows = ((res['history'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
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

  Future<void> _preview(Map<String, dynamic> row) async {
    final lat = _num(row['lat']);
    final lon = _num(row['lon']);
    if (lat == null || lon == null) {
      showInfo(context, 'السجل ده مافيهوش إحداثيات');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlaceLocationPreviewScreen(
        lat: lat,
        lon: lon,
        accuracy: _num(row['accuracy_m']),
        when: formatDateTime(row['changed_at'] as String?),
        who: '${row['changed_by_name'] ?? 'حد'}',
        placeLabel: widget.placeLabel,
      ),
    ));
  }

  Future<void> _restore(Map<String, dynamic> row) async {
    final when = formatDateTime(row['changed_at'] as String?);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إرجاع المكان للسجل ده'),
        content: Text('هنرجّع المكان للموقع اللي اتسجل $when. تقدر ترجّعه تاني بعد كده لو حبيت.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('إرجاع')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busyId = '${row['id']}');
    try {
      await widget.session.api.post('/api/places/${widget.placeId}/location/restore', {'history_id': '${row['id']}'});
      if (!mounted) return;
      setState(() => _busyId = null);
      showInfo(context, 'رجعنا المكان للموقع اللي في السجل');
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyId = null);
      showError(context, e);
    }
  }

  static double? _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(true);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('سجل تغييرات الموقع')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: () {
                      widget.session.api.invalidateReads();
                      return _load();
                    },
                    child: _rows.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(AppSpace.xl),
                            children: [
                              const SizedBox(height: 80),
                              Icon(Icons.history, size: AppIconSize.hero, color: context.faintText),
                              const SizedBox(height: AppSpace.m),
                              Text(
                                'مفيش سجلات لسه.\nأول ما موقع المكان يتغيّر هيظهر هنا.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: context.mutedText),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(AppSpace.m),
                            itemCount: _rows.length,
                            itemBuilder: (context, i) {
                              final row = _rows[i];
                              final restored = row['restored'] == true;
                              final lat = _num(row['lat']);
                              final lon = _num(row['lon']);
                              final acc = _num(row['accuracy_m']);
                              final when = formatDateTime(row['changed_at'] as String?);
                              final who = '${row['changed_by_name'] ?? 'حد'}';
                              final busy = _busyId == '${row['id']}';
                              return Card(
                                margin: const EdgeInsets.only(bottom: AppSpace.s),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpace.m),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          StatusTag(
                                            label: restored ? 'رجوع' : 'تغيير',
                                            color: restored ? context.goldInkColor : context.brandColor,
                                          ),
                                          const SizedBox(width: AppSpace.s),
                                          Expanded(
                                            child: Text(
                                              when,
                                              style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpace.xs),
                                      Text(
                                        'غيّره: $who'
                                        '${acc != null ? ' · دقة ${acc.toStringAsFixed(0)} م' : ''}',
                                        style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                                      ),
                                      if (lat != null && lon != null) ...[
                                        const SizedBox(height: AppSpace.xxs),
                                        Text(
                                          ltr('$lat, $lon'),
                                          style: TextStyle(fontSize: AppFontSize.micro, color: context.faintText),
                                        ),
                                      ],
                                      const SizedBox(height: AppSpace.s),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: (lat == null || lon == null) ? null : () => _preview(row),
                                              icon: const Icon(Icons.visibility_outlined, size: 18),
                                              label: const Text('معاينة'),
                                            ),
                                          ),
                                          const SizedBox(width: AppSpace.s),
                                          Expanded(
                                            child: FilledButton.icon(
                                              onPressed: (busy || lat == null) ? null : () => _restore(row),
                                              icon: busy
                                                  ? const SizedBox(
                                                      width: 16,
                                                      height: 16,
                                                      child: CircularProgressIndicator(strokeWidth: 2),
                                                    )
                                                  : const Icon(Icons.undo, size: 18),
                                              label: const Text('إرجاع'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
      ),
    );
  }
}

/// معاينة موقع سجل معيّن: بتوريك الإحداثيات وتفتح الخريطة، ومش بتغيّر أي حاجة.
class PlaceLocationPreviewScreen extends StatelessWidget {
  const PlaceLocationPreviewScreen({
    super.key,
    required this.lat,
    required this.lon,
    required this.when,
    required this.who,
    this.accuracy,
    this.placeLabel,
  });

  final double lat;
  final double lon;
  final double? accuracy;
  final String when;
  final String who;
  final String? placeLabel;

  Future<void> _openMap(BuildContext context) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lon');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showInfo(context, 'مقدرتش أفتح الخريطة');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('معاينة الموقع')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.m),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    placeLabel == null || placeLabel!.isEmpty ? 'مكان' : placeLabel!,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title),
                  ),
                  const SizedBox(height: AppSpace.s),
                  Text(
                    'الموقع اللي اتسجل: $when',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                  ),
                  Text(
                    'سجّله: $who',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                  ),
                  if (accuracy != null)
                    Text(
                      'دقة ${accuracy!.toStringAsFixed(0)} م',
                      style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                    ),
                  const SizedBox(height: AppSpace.s),
                  Text(
                    ltr('$lat, $lon'),
                    style: TextStyle(fontSize: AppFontSize.body, color: context.brandColor),
                  ),
                  const SizedBox(height: AppSpace.m),
                  FilledButton.icon(
                    onPressed: () => _openMap(context),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('افتح على الخريطة'),
                  ),
                  const SizedBox(height: AppSpace.s),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('رجوع للسجل'),
                  ),
                  const SizedBox(height: AppSpace.m),
                  Text(
                    'دي معاينة بس — مكان المكان ماتغيّرش.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.goldInkColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
