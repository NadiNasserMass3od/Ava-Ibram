import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';

class SetAdminScreen extends StatefulWidget {
  const SetAdminScreen({super.key, required this.session, required this.branch});
  final Session session;
  final BranchSummary branch;

  @override
  State<SetAdminScreen> createState() => _SetAdminScreenState();
}

class _SetAdminScreenState extends State<SetAdminScreen> {
  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _nameCtrl.text.trim();
    final username = _userCtrl.text.trim();
    if (name.isEmpty || username.isEmpty) {
      setState(() => _error = 'الاسم واليوزر مطلوبين');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.post('/api/owner/branches/${widget.branch.id}/admin', {
        'name': name,
        'username': username,
        if (_passCtrl.text.trim().length >= 8) 'password': _passCtrl.text.trim(),
      });
      if (!mounted) return;
      await _showTempPassword(res);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'حصلت مشكلة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showTempPassword(Map<String, dynamic> res) async {
    final password = '${res['temp_password'] ?? ''}';
    final admin = (res['admin'] as Map?)?.cast<String, dynamic>() ?? const {};
    final previous = (res['previous_admin'] as Map?)?.cast<String, dynamic>();
    if (password.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('كلمة السر المؤقتة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الحساب: ${admin['name']} (${admin['username']})'),
            const SizedBox(height: 8),
            SelectableText(
              password,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2),
            ),
            const SizedBox(height: 12),
            const Text(
              'دي بتظهر مرة واحدة بس. ابعتها للأمين، وأول دخول هيفرض عليه يغيرها.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            if (previous != null && previous['name'] != null) ...[
              const SizedBox(height: 8),
              Text(
                'الأمين القديم (${previous['name']}) اتعطّل، وبيانات الفرع زي ما هي.',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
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

  @override
  Widget build(BuildContext context) {
    final branch = widget.branch;
    return Scaffold(
      appBar: AppBar(title: Text(branch.hasAdmin ? 'تغيير أمين الفرع' : 'تعيين أمين الفرع')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(branch.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          if (branch.hasAdmin)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'الأمين الحالي: ${branch.adminName} (${branch.adminUsername}) — هيتعطّل لما تحفظ الجديد.',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'اسم الأمين',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _userCtrl,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'اليوزر',
              helperText: 'حروف إنجليزي وأرقام، من غير مسافات',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passCtrl,
            decoration: const InputDecoration(
              labelText: 'كلمة سر مؤقتة (اختياري)',
              helperText: 'لو سيبتها فاضية، البرنامج هيعمل واحدة ويعرضهالك مرة واحدة',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('احفظ'),
          ),
        ],
      ),
    );
  }
}
