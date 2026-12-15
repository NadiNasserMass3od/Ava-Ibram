
import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../offline.dart';
import '../ui.dart';

class VisitScreen extends StatefulWidget {
  const VisitScreen({
    super.key,
    required this.session,
    required this.campaignId,
    required this.place,
  });

  final Session session;
  final String campaignId;
  final PlaceDetail place;

  @override
  State<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends State<VisitScreen> {
  late final Set<String> _present = widget.place.people.map((p) => p.id).toSet();
  final _noteCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  /// بيتولد مرة واحدة وقت فتح الشاشة، فالزيارة الواحدة ليها نفس الرقم
  /// حتى لو الإرسال اتكرر أو اترفعت من الطابور بعدين — فمش بتتسجل مرتين
  late final String _clientId = newLocalId('v');

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.postOrQueue(
        '/api/visits',
        {
          'campaign_id': widget.campaignId,
          'place_id': widget.place.id,
          'client_id': _clientId,
          'notes': _noteCtrl.text.trim(),
          'present_person_ids': _present.toList(),
        },
        label: 'افتقاد ${widget.place.address}',
      );
      if (!mounted) return;
      final queued = res['queued'] == true;
      showInfo(context, queued ? 'اتسجلت وهتترفع لوحدها أول ما النت يرجع' : 'اتسجلت الزيارة');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'حصلت مشكلة، جرّب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.place.people;
    final allSelected = _present.length == people.length;
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل زيارة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.place.address, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: Text('مين كان موجود؟', style: TextStyle(fontWeight: FontWeight.bold))),
              TextButton(
                onPressed: () => setState(() {
                  if (allSelected) {
                    _present.clear();
                  } else {
                    _present.addAll(people.map((p) => p.id));
                  }
                }),
                child: Text(allSelected ? 'شيل الكل' : 'الكل موجود'),
              ),
            ],
          ),
          ...people.map((person) => CheckboxListTile(
                value: _present.contains(person.id),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _present.add(person.id);
                  } else {
                    _present.remove(person.id);
                  }
                }),
                title: Text(person.name),
                subtitle: (person.phone == null || person.phone!.isEmpty) ? null : Text(person.phone!),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              )),
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'ملاحظة (اختياري)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: context.dangerColor)),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            child: _busy
                ? const SizedBox(width: 24, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('احفظ الزيارة'),
          ),
        ],
      ),
    );
  }
}
