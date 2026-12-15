import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../ui.dart';

/// الإسناد: اختار الحملة، وبعدين وزّع الأماكن على الخدام
class AdminAssignScreen extends StatefulWidget {
  const AdminAssignScreen({super.key, required this.session});
  final Session session;

  @override
  State<AdminAssignScreen> createState() => _AdminAssignScreenState();
}

class _AdminAssignScreenState extends State<AdminAssignScreen> {
  List<AdminCampaign> _campaigns = const [];
  List<PlaceSummary> _places = const [];
  List<ServantRow> _servants = const [];
  AdminCampaign? _selected;
  bool _loading = true;
  bool _loadingPlaces = false;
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
      final campRes = await widget.session.api.get('/api/admin/campaigns');
      final servRes = await widget.session.api.get('/api/admin/servants');
      final camps = ((campRes['campaigns'] as List?) ?? const [])
          .map((e) => AdminCampaign.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      final servants = ((servRes['servants'] as List?) ?? const [])
          .map((e) => ServantRow.fromJson((e as Map).cast<String, dynamic>()))
          .where((s) => s.active)
          .toList();
      if (!mounted) return;
      setState(() {
        _campaigns = camps;
        _servants = servants;
        _loading = false;
        _selected = camps.where((c) => !c.closed).isNotEmpty
            ? camps.firstWhere((c) => !c.closed)
            : (camps.isNotEmpty ? camps.first : null);
      });
      if (_selected != null) await _loadPlaces(_selected!);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadPlaces(AdminCampaign c) async {
    setState(() => _loadingPlaces = true);
    try {
      final res = await widget.session.api.get('/api/campaigns/${c.id}/places');
      final list = (res['places'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _places = list.map((e) => PlaceSummary.fromJson((e as Map).cast<String, dynamic>())).toList();
        _loadingPlaces = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingPlaces = false);
      showError(context, e);
    }
  }

  Future<void> _assign(PlaceSummary place) async {
    final campaign = _selected;
    if (campaign == null) return;
    if (_servants.isEmpty) {
      showInfo(context, 'مفيش خدام على الفرع. اعمل خدام الأول من تبويب الخدام.');
      return;
    }
    final servant = await showModalBottomSheet<ServantRow>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'تسند «${place.address}» لمين؟',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final s in _servants)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(s.name),
                subtitle: Text(s.roleLabel, style: const TextStyle(fontSize: 12)),
                trailing: place.servantName != null && place.servantName!.contains(s.name)
                    ? const Icon(Icons.check, color: kBrand)
                    : null,
                onTap: () => Navigator.of(ctx).pop(s),
              ),
          ],
        ),
      ),
    );
    if (servant == null || !mounted) return;
    try {
      await widget.session.api.post('/api/assignments', {
        'campaign_id': campaign.id,
        'place_id': place.id,
        'servant_id': servant.id,
      });
      if (!mounted) return;
      showInfo(context, 'اتسند المكان لـ${servant.name}');
      await _loadPlaces(campaign);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorView(error: _error!, onRetry: _load);
    if (_campaigns.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'افتح حملة الأول من تبويب الحملات، وبعدها وزّع الأماكن هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: DropdownButtonFormField<String>(
            initialValue: _selected?.id,
            decoration: const InputDecoration(
              labelText: 'الحملة',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (final c in _campaigns)
                DropdownMenuItem(value: c.id, child: Text(c.closed ? '${c.name} (مقفولة)' : c.name)),
            ],
            onChanged: (v) {
              AdminCampaign? c;
              for (final e in _campaigns) {
                if (e.id == v) c = e;
              }
              if (c == null) return;
              setState(() {
                _selected = c;
                _places = const [];
              });
              _loadPlaces(c);
            },
          ),
        ),
        Expanded(
          child: _loadingPlaces
              ? const Center(child: CircularProgressIndicator())
              : _places.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'مفيش أماكن على الفرع لسه.\nضيفها من تبويب الأماكن والنفر.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async {
                        if (_selected != null) await _loadPlaces(_selected!);
                      },
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _places.length,
                        itemBuilder: (context, i) {
                          final p = _places[i];
                          final assigned = p.servantName != null && p.servantName!.isNotEmpty;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                assigned ? Icons.check_circle_outline : Icons.radio_button_unchecked,
                                color: assigned ? kBrand : Colors.black38,
                              ),
                              title: Text(p.address, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                [
                                  if (p.floor != null && p.floor!.isNotEmpty) 'دور ${p.floor}',
                                  if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                                  assigned ? 'مسند لـ ${p.servantName}' : 'مش مسند لحد',
                                  'نفر ${p.peopleCount}',
                                  if (p.done) 'اتفتقد',
                                ].join(' · '),
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: const Icon(Icons.person_add_alt_1, size: 20),
                              onTap: () => _assign(p),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
