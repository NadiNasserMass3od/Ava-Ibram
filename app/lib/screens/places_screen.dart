import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../ui.dart';
import 'place_screen.dart';

class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key, required this.session, this.campaign, required this.isAdmin});

  final Session session;
  final Campaign? campaign;
  final bool isAdmin;

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  List<PlaceSummary> _places = const [];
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
      final id = widget.campaign?.id;
      final res = await widget.session.api.get(id == null ? '/api/places' : '/api/places?campaign_id=$id');
      final list = (res['places'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _places = list.map((e) => PlaceSummary.fromJson((e as Map).cast<String, dynamic>())).toList();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.campaign?.name ?? 'أماكني')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : _places.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: const [
                          SizedBox(height: 80),
                          Icon(Icons.location_off_outlined, size: 40, color: Colors.black38),
                          SizedBox(height: 12),
                          Text(
                            'مفيش أماكن مسندة ليك لسه',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.black54),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _places.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final p = _places[i];
                          return Card(
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: p.done ? kBrand : Colors.black12,
                                child: Icon(
                                  p.done ? Icons.check : Icons.home_outlined,
                                  color: p.done ? Colors.white : Colors.black45,
                                  size: 20,
                                ),
                              ),
                              title: Text(p.address),
                              subtitle: Text(
                                [
                                  if (p.apartmentNo != null && p.apartmentNo!.isNotEmpty) 'شقة ${p.apartmentNo}',
                                  if (p.floor != null && p.floor!.isNotEmpty) 'دور ${p.floor}',
                                  'أفراد ${p.peopleCount}',
                                  if (widget.isAdmin && p.servantName != null) 'المسؤول: ${p.servantName}',
                                ].join(' — '),
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                p.done ? 'اتفتقد' : 'لسه',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.done ? kBrand : Colors.orange.shade800,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onTap: () async {
                                await Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => PlaceScreen(
                                    session: widget.session,
                                    campaignId: widget.campaign?.id,
                                    placeId: p.id,
                                  ),
                                ));
                                _load();
                              },
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
