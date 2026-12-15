import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../ui.dart';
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
    try {
      final position = await _currentPosition();
      await widget.session.api.post('/api/places/${widget.placeId}/location', {
        'campaign_id': widget.campaignId,
        'lat': position.latitude,
        'lon': position.longitude,
        'accuracy_m': position.accuracy,
      });
      if (!mounted) return;
      showInfo(context, 'الموقع اتحفظ بدقة ${position.accuracy.toStringAsFixed(0)} متر');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } catch (_) {
      if (mounted) showInfo(context, 'مقدرتش أقرأ الموقع، جرّب تاني');
    } finally {
      if (mounted) setState(() => _savingLocation = false);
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

  /// الخريطة بتتفتح بالإحداثيات بس، من غير اسم المكان ولا أرقام الأفراد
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
      showInfo(context, 'اختار لفة مفتوحة الأول عشان تسجّل زيارة');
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
                const SizedBox(height: 6),
                Text(
                  [
                    if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                    if (p.floor != null && p.floor!.isNotEmpty) 'دور ${p.floor}',
                  ].join(' — '),
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
                if (p.notes != null && p.notes!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('ملاحظة: ${p.notes}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(p.hasLocation ? Icons.place : Icons.place_outlined,
                        size: 18, color: p.hasLocation ? kBrand : Colors.black38),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        p.hasLocation
                            ? 'الموقع محفوظ${p.accuracyM != null ? ' (دقة ${p.accuracyM!.toStringAsFixed(0)} م)' : ''}'
                            : 'الموقع لسه ماتحفظش',
                        style: const TextStyle(fontSize: 12, color: Colors.black54),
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
                  ],
                ),
                if (!p.campaignOpen) ...[
                  const SizedBox(height: 10),
                  Text(
                    p.campaignName.isEmpty
                        ? 'مفيش لفة مفتوحة دلوقتي، فمش هينفع تسجّل زيارة. بيانات المكان بتتعدل عادي.'
                        : p.campaignEnded
                            ? 'اللفة خلص تاريخها، التسجيل مقفول. كلّم أمين الفرع لو محتاج يمددها.'
                            : 'اللفة اتقفلت، التسجيل مقفول.',
                    style: const TextStyle(fontSize: 12, color: Colors.orange),
                  ),
                ],
                if (p.companions != null && p.companions!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('معاك على المكان: ${p.companions}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
                if (!p.isAssigned) ...[
                  const SizedBox(height: 10),
                  Text(
                    p.servantName == null ? 'المكان ده مش مسند لحد.' : 'المسؤول عن المكان: ${p.servantName}.',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (p.lastVisit != null)
          Card(
            color: kBrand.withValues(alpha: 0.06),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'آخر زيارة: ${formatDateTime(p.lastVisit!.visitedAt)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  if (p.lastVisit!.present.isNotEmpty)
                    Text(
                      'كان موجود: ${p.lastVisit!.present.join('، ')}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  if (p.lastVisit!.notes != null && p.lastVisit!.notes!.isNotEmpty)
                    Text(
                      'ملاحظة: ${p.lastVisit!.notes}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text('الأفراد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            Text('أفراد ${p.people.length}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ],
        ),
        const SizedBox(height: 8),
        ...p.people.map((person) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(person.name),
                subtitle: (person.phone == null || person.phone!.isEmpty) ? null : Text(person.phone!),
                trailing: IconButton(
                  icon: const Icon(Icons.call_outlined, size: 20),
                  onPressed: (person.phone == null || person.phone!.isEmpty) ? null : () => _call(person.phone),
                ),
              ),
            )),
        const SizedBox(height: 24),
      ],
    );
  }
}
