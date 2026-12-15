import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// تفاصيل المخدوم: البيانات، المكان، وآخر الزيارات — مع تعديل وحذف.
class PersonDetailScreen extends StatefulWidget {
  const PersonDetailScreen({super.key, required this.session, required this.personId});

  final Session session;
  final String personId;

  @override
  State<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends State<PersonDetailScreen> {
  Map<String, dynamic>? _person;
  List<Map<String, dynamic>> _visits = const [];
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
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
      final res = await widget.session.api.get('/api/people/${widget.personId}');
      if (!mounted) return;
      setState(() {
        _person = ((res['person'] as Map?) ?? const {}).cast<String, dynamic>();
        _visits = ((res['visits'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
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

  String _text(String key) {
    final v = _person?[key];
    if (v == null) return '—';
    final t = '$v'.trim();
    return t.isEmpty ? '—' : t;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تفاصيل المخدوم'),
          actions: [
            IconButton(
              tooltip: 'تعديل',
              onPressed: _busy || _person == null ? null : _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'حذف',
              onPressed: _busy || _person == null ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(error: _error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.all(AppSpace.m),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _text('name'),
                                style: const TextStyle(fontSize: AppFontSize.title, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: AppSpace.m),
                              _row('التليفون', _text('phone')),
                              _row('الكلية', _text('college')),
                              _row('السنة الدراسية', _text('study_year')),
                              _row('البلد', _text('town')),
                              _row('الدولة', _text('country')),
                              _row('أب الاعتراف', _text('father_of_confession')),
                              _row('تاريخ الميلاد', _text('birth_date').split('T').first == '—' ? '—' : formatDate(_text('birth_date').split('T').first)),
                              _row('القرابة', _text('relation')),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.m),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('المكان', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
                              const SizedBox(height: AppSpace.s),
                              Text(
                                _text('place_address'),
                                style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                              ),
                              const SizedBox(height: AppSpace.xxs),
                              Text(
                                'دور ${_text('place_floor')} · شقة ${_text('place_apartment_no')}',
                                style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.m),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('آخر الزيارات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.body)),
                              const SizedBox(height: AppSpace.s),
                              if (_visits.isEmpty)
                                Text('مفيش زيارات مسجلة.', style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText))
                              else
                                ..._visits.map((v) => Padding(
                                      padding: const EdgeInsets.only(bottom: AppSpace.s),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${v['campaign_name'] ?? ''}',
                                              style: const TextStyle(fontSize: AppFontSize.caption),
                                            ),
                                          ),
                                          Text(
                                            formatDate('${v['visited_at'] ?? ''}'.split('T').first),
                                            style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
                                          ),
                                        ],
                                      ),
                                    )),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: AppFontSize.body, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _edit() async {
    final p = _person!;
    final name = TextEditingController(text: '${p['name'] ?? ''}');
    final phone = TextEditingController(text: '${p['phone'] ?? ''}');
    final college = TextEditingController(text: '${p['college'] ?? ''}');
    final year = TextEditingController(text: '${p['study_year'] ?? ''}');
    final town = TextEditingController(text: '${p['town'] ?? ''}');
    final relation = TextEditingController(text: '${p['relation'] ?? ''}');
    final country = TextEditingController(text: '${p['country'] ?? ''}');
    final confession = TextEditingController(text: '${p['father_of_confession'] ?? ''}');
    final birth = TextEditingController(text: '${p['birth_date'] ?? ''}'.split('T').first);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل بيانات المخدوم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(name, 'الاسم'),
              _field(phone, 'التليفون', keyboard: TextInputType.phone),
              _field(college, 'الكلية'),
              _field(year, 'السنة الدراسية'),
              _field(town, 'البلد'),
              _field(country, 'الدولة'),
              _field(confession, 'أب الاعتراف'),
              _field(relation, 'القرابة'),
              StatefulBuilder(
                builder: (ctx2, setLocal) => BirthDateField(
                  value: birth.text,
                  gap: AppSpace.s,
                  onChanged: (iso) => setLocal(() => birth.text = iso),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('حفظ')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    if (name.text.trim().isEmpty) {
      showInfo(context, 'الاسم مينفعش يبقى فاضي');
      return;
    }
    // بنبعت اللي اتغيّر بس
    final before = <String, String>{
      'name': '${p['name'] ?? ''}',
      'phone': '${p['phone'] ?? ''}',
      'college': '${p['college'] ?? ''}',
      'study_year': '${p['study_year'] ?? ''}',
      'town': '${p['town'] ?? ''}',
      'relation': '${p['relation'] ?? ''}',
      'country': '${p['country'] ?? ''}',
      'father_of_confession': '${p['father_of_confession'] ?? ''}',
      'birth_date': '${p['birth_date'] ?? ''}'.split('T').first,
    };
    final after = <String, String>{
      'name': name.text.trim(),
      'phone': phone.text.trim(),
      'college': college.text.trim(),
      'study_year': year.text.trim(),
      'town': town.text.trim(),
      'relation': relation.text.trim(),
      'country': country.text.trim(),
      'father_of_confession': confession.text.trim(),
      'birth_date': birth.text.trim(),
    };
    final body = <String, dynamic>{};
    after.forEach((key, value) {
      if (value != (before[key] ?? '')) body[key] = value;
    });
    if (body.isEmpty) {
      showInfo(context, 'مفيش تعديلات');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.session.api.patch('/api/people/${widget.personId}', body);
      if (!mounted) return;
      _changed = true;
      setState(() => _busy = false);
      showInfo(context, 'اتحفظ');
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المخدوم'),
        content: Text('هيتم حذف «${_text('name')}» من المكان. تاريخ الزيارات القديم هيفضل محفوظ. مش هينفع ترجّعه من هنا.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.session.api.delete('/api/people/${widget.personId}');
      if (!mounted) return;
      showInfo(context, 'اتحذف');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }
}
