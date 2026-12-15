import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'person_detail_screen.dart';
import 'place_history_screen.dart';
import 'visit_screen.dart';

class PlaceScreen extends StatefulWidget {
  const PlaceScreen({
    super.key,
    required this.session,
    this.campaignId,
    required this.placeId,
  });

  final Session session;
  final String? campaignId;
  final String placeId;

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  PlaceDetail? _place;
  List<Map<String, dynamic>> _history = const [];
  bool _loading = true;
  bool _savingLocation = false;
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
      final cid = widget.campaignId;
      final res = await widget.session.api
          .get(cid == null ? '/api/places/${widget.placeId}' : '/api/places/${widget.placeId}?campaign_id=$cid');
      if (!mounted) return;
      setState(() {
        _place = PlaceDetail.fromJson(res);
        _loading = false;
      });
      await _loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _saveLocation() async {
    if (_savingLocation) return;
    setState(() => _savingLocation = true);
    Position? position;
    try {
      position = await _currentPosition();
      await _sendLocation(position, confirm: false);
      if (!mounted) return;
      showInfo(context, 'الموقع اتحفظ بدقة ${position.accuracy.toStringAsFixed(0)} متر');
      await _load();
      await _loadHistory();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'location_exists' && e.body != null) {
        final ok = await _confirmReplace(e.body!);
        if (ok == true) {
          try {
            await _sendLocation(position!, confirm: true);
            if (!mounted) return;
            showInfo(context, 'الموقع اتغيّر، والقديم محفوظ في السجل');
            await _load();
            await _loadHistory();
          } catch (e2) {
            if (mounted) showError(context, e2);
          }
        }
      } else {
        showError(context, e);
      }
    } catch (_) {
      if (mounted) showInfo(context, 'مقدرتش أقرأ الموقع، جرّب تاني');
    } finally {
      if (mounted) setState(() => _savingLocation = false);
    }
  }

  Future<void> _sendLocation(Position position, {required bool confirm}) async {
    await widget.session.api.post('/api/places/${widget.placeId}/location', {
      'campaign_id': widget.campaignId,
      'lat': position.latitude,
      'lon': position.longitude,
      'accuracy_m': position.accuracy,
      if (confirm) 'confirm': true,
    });
  }

  /// قبل ما نستبدل موقع محفوظ، بنوري القديم والجديد والدقة ونسأل
  Future<bool?> _confirmReplace(Map<String, dynamic> body) {
    final current = (body['current'] as Map?)?.cast<String, dynamic>() ?? const {};
    final next = (body['next'] as Map?)?.cast<String, dynamic>() ?? const {};
    String fmt(dynamic lat, dynamic lon, dynamic acc) {
      final la = lat is num ? lat.toStringAsFixed(6) : '$lat';
      final lo = lon is num ? lon.toStringAsFixed(6) : '$lon';
      final a = acc is num ? ' · دقة ${acc.toStringAsFixed(0)} م' : '';
      return '$la, $lo$a';
    }

    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('المكان عليه موقع محفوظ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('الموقع القديم:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
            Text(fmt(current['lat'], current['lon'], current['accuracy_m']),
                style: TextStyle(fontSize: AppFontSize.caption, color: ctx.mutedText)),
            const SizedBox(height: 12),
            const Text('الموقع الجديد:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
            Text(fmt(next['lat'], next['lon'], next['accuracy_m']),
                style: TextStyle(fontSize: AppFontSize.caption, color: ctx.mutedText)),
            const SizedBox(height: 12),
            Text(
              'لو أكدت، الجديد هو اللي هيتحفظ، والقديم هيفضل في سجل المكان وتقدر ترجع له.',
              style: TextStyle(fontSize: AppFontSize.caption, color: ctx.mutedText),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('سيب القديم')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('استبدله')),
        ],
      ),
    );
  }

  Future<void> _loadHistory() async {
    try {
      final res = await widget.session.api.get('/api/places/${widget.placeId}/location/history');
      if (!mounted) return;
      setState(() {
        _history = ((res['history'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
      });
    } catch (_) {
      // السجل مش أساسي، لو فشل بنكمّل
    }
  }

  Future<void> _restoreLocation() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رجوع للموقع القديم'),
        content: const Text('هنرجّع آخر موقع كان محفوظ قبل التغيير الأخير.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('رجّع')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.post('/api/places/${widget.placeId}/location/restore', {});
      if (!mounted) return;
      showInfo(context, 'رجعنا للموقع القديم');
      await _load();
      await _loadHistory();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// سجل تغييرات الموقع في شاشة لوحدها
  Future<void> _openHistory() async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PlaceHistoryScreen(
        session: widget.session,
        placeId: widget.placeId,
        placeLabel: _place?.address,
      ),
    ));
    if (changed == true && mounted) {
      await _load();
      await _loadHistory();
    }
  }

  Future<void> _editDetails() async {
    final p = _place;
    if (p == null) return;
    final buildingCtrl = TextEditingController(text: p.buildingNo ?? '');
    final floorCtrl = TextEditingController(text: p.floor ?? '');
    final aptCtrl = TextEditingController(text: p.apartmentNo ?? '');
    final notesCtrl = TextEditingController(text: p.notes ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تفاصيل المكان'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _gapField(buildingCtrl, 'رقم العمارة'),
              _gapField(floorCtrl, 'الدور'),
              _gapField(aptCtrl, 'رقم الشقة'),
              _gapField(notesCtrl, 'ملاحظة'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('احفظ')),
        ],
      ),
    );
    if (saved != true || !mounted) {
      buildingCtrl.dispose();
      floorCtrl.dispose();
      aptCtrl.dispose();
      notesCtrl.dispose();
      return;
    }
    try {
      await widget.session.api.post('/api/places/${widget.placeId}/details', {
        'building_no': buildingCtrl.text.trim(),
        'floor': floorCtrl.text.trim(),
        'apartment_no': aptCtrl.text.trim(),
        'notes': notesCtrl.text.trim(),
      });
      if (!mounted) return;
      showInfo(context, 'اتحفظت تفاصيل المكان');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      buildingCtrl.dispose();
      floorCtrl.dispose();
      aptCtrl.dispose();
      notesCtrl.dispose();
    }
  }

  Widget _gapField(TextEditingController c, String label, {TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Future<void> _addPerson() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final collegeCtrl = TextEditingController();
    final yearCtrl = TextEditingController();
    final townCtrl = TextEditingController();
    final countryCtrl = TextEditingController();
    final confessionCtrl = TextEditingController();
    final birthCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة مخدوم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _gapField(nameCtrl, 'الاسم'),
              _gapField(phoneCtrl, 'التليفون (اختياري)', keyboard: TextInputType.phone),
              _gapField(collegeCtrl, 'الكلية (اختياري)'),
              _gapField(yearCtrl, 'السنة الدراسية (اختياري)'),
              _gapField(townCtrl, 'البلد (اختياري)'),
              _gapField(countryCtrl, 'الدولة (اختياري)'),
              _gapField(confessionCtrl, 'أب الاعتراف (اختياري)'),
              StatefulBuilder(
                builder: (ctx2, setLocal) => BirthDateField(
                  value: birthCtrl.text,
                  gap: AppSpace.s,
                  onChanged: (iso) => setLocal(() => birthCtrl.text = iso),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('أضف')),
        ],
      ),
    );
    void disposeAll() {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      collegeCtrl.dispose();
      yearCtrl.dispose();
      townCtrl.dispose();
      countryCtrl.dispose();
      confessionCtrl.dispose();
      birthCtrl.dispose();
    }

    if (saved != true || !mounted) {
      disposeAll();
      return;
    }
    try {
      final body = <String, dynamic>{
        'name': nameCtrl.text.trim(),
        'phone': phoneCtrl.text.trim(),
        'college': collegeCtrl.text.trim(),
        'study_year': yearCtrl.text.trim(),
      };
      if (townCtrl.text.trim().isNotEmpty) body['town'] = townCtrl.text.trim();
      if (countryCtrl.text.trim().isNotEmpty) body['country'] = countryCtrl.text.trim();
      if (confessionCtrl.text.trim().isNotEmpty) {
        body['father_of_confession'] = confessionCtrl.text.trim();
      }
      if (birthCtrl.text.trim().isNotEmpty) body['birth_date'] = birthCtrl.text.trim();
      await widget.session.api.post('/api/places/${widget.placeId}/people', body);
      if (!mounted) return;
      showInfo(context, 'اتضاف المخدوم');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      disposeAll();
    }
  }

  Future<Position> _currentPosition() async {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) throw ApiException(0, 'location_off');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw ApiException(0, 'location_denied');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 25)),
    );
  }

  /// الخريطة بتتفتح بالإحداثيات بس، من غير اسم المكان ولا أرقام المخدومين
  Future<void> _openMap() async {
    final p = _place;
    if (p == null || !p.hasLocation) return;
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${p.lat},${p.lon}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showInfo(context, 'مقدرتش أفتح الخريطة');
  }

  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final ok = await launchUrl(Uri.parse('tel:$phone'));
    if (!ok && mounted) showInfo(context, 'مقدرتش أفتح الاتصال');
  }

  Future<void> _openVisit() async {
    final p = _place;
    if (p == null) return;
    final cid = widget.campaignId;
    if (cid == null) {
      showInfo(context, 'اختار افتقاد مفتوح الأول عشان تسجّل زيارة');
      return;
    }
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => VisitScreen(session: widget.session, campaignId: cid, place: p),
    ));
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _place;
    final canVisit = p != null && p.isAssigned && p.campaignOpen;
    return Scaffold(
      appBar: AppBar(title: const Text('المكان')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(onRefresh: _load, child: _buildBody(p!)),
      bottomNavigationBar: canVisit
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _openVisit,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('سجّل زيارة'),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildBody(PlaceDetail p) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.address, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  [
                    if (p.buildingNo != null && p.buildingNo!.isNotEmpty) 'عمارة ${p.buildingNo}',
                    if (p.floor != null && p.floor!.isNotEmpty) 'دور ${p.floor}',
                    if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                  ].join(' — '),
                  style: TextStyle(color: context.mutedText, fontSize: AppFontSize.body),
                ),
                if (p.notes != null && p.notes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('ملاحظة: ${p.notes}', style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(p.hasLocation ? Icons.place : Icons.place_outlined,
                        size: 18, color: p.hasLocation ? context.brandColor : context.faintText),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p.hasLocation
                            ? 'الموقع محفوظ${p.accuracyM != null ? ' (دقة ${p.accuracyM!.toStringAsFixed(0)} م)' : ''}'
                            : 'الموقع لسه ماتحفظش',
                        style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _savingLocation ? null : _saveLocation,
                      icon: _savingLocation
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location, size: 18),
                      label: const Text('احفظ موقع المكان'),
                    ),
                    OutlinedButton.icon(
                      onPressed: p.hasLocation ? _openMap : null,
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('افتح الخريطة'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _editDetails,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('تفاصيل المكان'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openHistory,
                      icon: const Icon(Icons.history, size: 18),
                      label: const Text('السجل'),
                    ),
                    if (_history.isNotEmpty && _history.first['prev_lat'] != null)
                      OutlinedButton.icon(
                        onPressed: _restoreLocation,
                        icon: const Icon(Icons.undo, size: 18),
                        label: const Text('رجّع الموقع القديم'),
                      ),
                  ],
                ),
                if (!p.campaignOpen) ...[
                  const SizedBox(height: 12),
                  Text(
                    p.campaignName.isEmpty
                        ? 'مفيش افتقاد مفتوح دلوقتي، فمش هينفع تسجّل زيارة. بيانات المكان بتتعدل عادي.'
                        : p.campaignEnded
                            ? 'الافتقاد خلص تاريخه، التسجيل مقفول. كلّم أمين الفرع لو محتاج يمددها.'
                            : 'الافتقاد اتقفل، التسجيل مقفول.',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.warnColor),
                  ),
                ],
                if (p.companions != null && p.companions!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('معاك على المكان: ${p.companions}', style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText)),
                ],
                if (!p.isAssigned) ...[
                  const SizedBox(height: 12),
                  Text(
                    p.servantName == null ? 'المكان ده مش مسند لحد.' : 'المسؤول عن المكان: ${p.servantName}.',
                    style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (p.lastVisit != null)
          Card(
            color: context.brandColor.withValues(alpha: 0.06),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'آخر زيارة: ${formatDateTime(p.lastVisit!.visitedAt)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body),
                  ),
                  if (p.lastVisit!.present.isNotEmpty)
                    Text(
                      'كان موجود: ${p.lastVisit!.present.join('، ')}',
                      style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                    ),
                  if (p.lastVisit!.notes != null && p.lastVisit!.notes!.isNotEmpty)
                    Text(
                      'ملاحظة: ${p.lastVisit!.notes}',
                      style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text('المخدومين', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
            ),
            if (widget.session.user?.role == 'servant')
              TextButton.icon(
                onPressed: _addPerson,
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('إضافة مخدوم'),
              )
            else
              Text('${p.people.length}', style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText)),
          ],
        ),
        const SizedBox(height: 8),
        ...p.people.map((person) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                // الصف كله بيتدوس — بيفتح تفاصيل المخدوم
                onTap: () async {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => PersonDetailScreen(session: widget.session, personId: person.id),
                    ),
                  );
                  if (changed == true) _load();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    children: [
                      Icon(Icons.chevron_left, size: 20, color: context.faintText),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(person.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            if (person.phone != null && person.phone!.isNotEmpty)
                              Text(
                                person.phone!,
                                style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.call_outlined, size: 20),
                        onPressed: (person.phone == null || person.phone!.isEmpty) ? null : () => _call(person.phone),
                      ),
                    ],
                  ),
                ),
              ),
            )),
        const SizedBox(height: 24),
      ],
    );
  }
}
