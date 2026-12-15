import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';

/// إضافة مسؤول للفرع. كلمة السر المؤقتة بتظهر مرة واحدة بس.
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
  final _phoneCtrl = TextEditingController();
  String _section = 'boys';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _nameCtrl.text.trim();
    final username = _userCtrl.text.trim();
    if (name.isEmpty || username.isEmpty) {
      setState(() => _error = 'الاسم واسم الدخول مطلوبين');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.post('/api/owner/branches/${widget.branch.id}/admins', {
        'name': name,
        'username': username,
        'phone': _phoneCtrl.text.trim(),
        'section': _section,
      });
      if (!mounted) return;
      final admin = (res['admin'] as Map?)?.cast<String, dynamic>() ?? const {};
      await showTempPassword(
        context,
        password: '${res['temp_password'] ?? ''}',
        accountLabel: '${admin['name']} (${admin['username']})',
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'حصلت مشكلة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مسؤول جديد')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.branch.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.title)),
          const SizedBox(height: 12),
          const Text('القسم', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final opt in const [['boys', 'أولاد'], ['girls', 'بنات']]) ...[
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.field),
                    onTap: _busy ? null : () => setState(() => _section = opt[0]),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _section == opt[0] ? context.scheme.primary : context.scheme.surface,
                        borderRadius: BorderRadius.circular(AppRadius.field),
                        border: Border.all(
                          color: _section == opt[0] ? context.scheme.primary : context.hairline,
                          width: _section == opt[0] ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        opt[1],
                        style: TextStyle(
                          fontWeight: _section == opt[0] ? FontWeight.bold : FontWeight.normal,
                          color: _section == opt[0] ? Colors.white : context.scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'الفرع ممكن يكون ليه أكتر من مسؤول، وكل واحد بيدخل بحسابه.',
              style: TextStyle(fontSize: AppFontSize.caption, color: context.mutedText),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'اسم المسؤول', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _userCtrl,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'اسم الدخول',
              helperText: 'حروف إنجليزي وأرقام، من غير مسافات',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'التليفون (اختياري)', border: OutlineInputBorder()),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.dangerColor)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            child: _busy
                ? const SizedBox(width: 24, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('أضف المسؤول'),
          ),
        ],
      ),
    );
  }
}
