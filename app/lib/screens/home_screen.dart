import 'package:flutter/material.dart';

import '../models.dart';
import '../reminder.dart';
import '../session.dart';
import '../ui.dart';
import 'admin_home_screen.dart';
import 'places_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.session});
  final Session session;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Campaign> _campaigns = const [];
  Map<String, dynamic> _totals = const {};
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
      final res = await widget.session.api.get('/api/home');
      final list = (res['campaigns'] as List?) ?? const [];
      Map<String, dynamic> totals = const {};
      if (widget.session.user?.isAdmin == true) {
        try {
          final report = await widget.session.api.get('/api/admin/report');
          totals = (report['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
        } catch (_) {
          totals = const {};
        }
      }
      if (!mounted) return;
      setState(() {
        _campaigns = list.map((e) => Campaign.fromJson((e as Map).cast<String, dynamic>())).toList();
        _totals = totals;
        _loading = false;
      });
      _refreshReminder(_campaigns);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// التذكير اليومي بيتظبط بالعدد اللي التطبيق عرفه دلوقتي، وبيتلغي لو خلصت الأماكن
  Future<void> _refreshReminder(List<Campaign> campaigns) async {
    if (!ReminderService.supported) return;
    final settings = await ReminderStore.load();
    if (!settings.enabled) return;
    if (campaigns.isEmpty) {
      await ReminderService.schedule(settings: settings, placesLeft: 0, campaignName: '');
      return;
    }
    final campaign = campaigns.first;
    await ReminderService.schedule(
      settings: settings,
      placesLeft: campaign.placesLeft,
      campaignName: campaign.name,
    );
  }

  void _openProfile() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileScreen(session: widget.session)));
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('خدمة أنبا إبرام'),
        actions: [
          if (widget.session.user!.isAdmin)
            IconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AdminHomeScreen(session: widget.session)),
              ),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              tooltip: 'إدارة الفرع',
            ),
          IconButton(
            onPressed: _openProfile,
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'بياناتي',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'أهلاً ${user.name}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        user.isAdmin ? '${user.roleLabel} — ${user.branchName}' : '${user.roleLabel} — ${user.branchName}',
                        style: TextStyle(color: context.mutedText, fontSize: 13),
                      ),
                      if (user.isAdmin && _totals.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                            child: Row(
                              children: [
                                _Stat(label: 'أماكن', value: '${_totals['places'] ?? 0}'),
                                _Stat(label: 'خدام', value: '${_totals['servants'] ?? 0}'),
                                _Stat(label: 'مخدومين', value: '${_totals['people'] ?? 0}'),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: const Icon(Icons.home_work_outlined, color: kBrand),
                          title: Text(
                            user.isAdmin ? 'كل أماكن الفرع' : 'أماكني',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: const Text(
                            'الأماكن المسندة ليك طول السنة، وتقدر تسجّل زيارتك منها',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => PlacesScreen(session: widget.session, isAdmin: user.isAdmin),
                            ));
                            _load();
                          },
                        ),
                      ),
                      if (_campaigns.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                Icon(Icons.inbox_outlined, size: 36, color: context.faintText),
                                const SizedBox(height: 8),
                                const Text('مفيش افتقاد مفتوح دلوقتي', style: TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(
                                  user.isAdmin
                                      ? 'افتح افتقاد من شاشة الإدارة ووزّع الأماكن على الخدام.'
                                      : 'لما أمين الفرع يفتح افتقاد ويسندلك أماكن، هتلاقيها هنا.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: context.mutedText, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._campaigns.map((c) => _CampaignCard(
                              campaign: c,
                              isAdmin: user.isAdmin,
                              onOpen: () async {
                                await Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => PlacesScreen(
                                    session: widget.session,
                                    campaign: c,
                                    isAdmin: user.isAdmin,
                                  ),
                                ));
                                _load();
                              },
                            )),
                    ],
                  ),
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.campaign, required this.isAdmin, required this.onOpen});

  final Campaign campaign;
  final bool isAdmin;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.campaign_outlined, color: kBrand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(c.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ),
                Chip(
                  label: Text(c.ended ? 'خلص تاريخها' : 'مفتوحة', style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: (c.ended ? Colors.orange : kBrand).withValues(alpha: 0.12),
                  side: BorderSide.none,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'من ${formatDate(c.startsOn)} لـ ${formatDate(c.endsOn)}',
              style: TextStyle(color: context.mutedText, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _Stat(label: isAdmin ? 'أماكن مسندة' : 'أماكني', value: '${c.placesTotal}'),
                _Stat(label: 'اتزارت', value: '${c.placesDone}'),
                _Stat(label: 'فاضل', value: '${c.placesLeft}'),
                if (isAdmin) _Stat(label: 'خدام', value: '${c.servantsCount}'),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (c.percent / 100).clamp(0.0, 1.0),
                minHeight: 10,
                backgroundColor: context.hairline,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'اتزار ${c.placesDone} من ${c.placesTotal} (${c.percent}٪)',
              style: TextStyle(fontSize: 12, color: context.mutedText),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onOpen,
              child: Text(isAdmin ? 'كل أماكن الفرع' : 'أماكني'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Text(label, style: TextStyle(fontSize: 11, color: context.mutedText)),
        ],
      ),
    );
  }
}
