import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../session.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.session, this.forced = false});
  final Session session;
  final bool forced;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_newCtrl.text != _confirmCtrl.text) {
      setState(() => _error = 'كلمة السر الجديدة والتأكيد مش زي بعض');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.post('/api/password', {
        'current_password': _currentCtrl.text,
        'new_password': _newCtrl.text,
      });
      await widget.session.applyAuthResponse(res);
      if (!widget.forced && mounted) Navigator.of(context).pop();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('تغيير كلمة السر'),
        automaticallyImplyLeading: !widget.forced,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.forced)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text('الحساب ده بكلمة سر مؤقتة. غيّرها الأول قبل ما تكمل.'),
                    ),
                  TextField(
                    controller: _currentCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'كلمة السر الحالية',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'كلمة السر الجديدة',
                      helperText: '٨ حروف على الأقل',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: true,
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'تأكيد كلمة السر',
                      border: OutlineInputBorder(),
                    ),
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
                        : const Text('حفظ'),
                  ),
                  if (widget.forced) ...[
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _busy ? null : () => widget.session.signOut(),
                      child: const Text('خروج'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
