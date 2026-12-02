import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'widgets.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_new.text.length < 6) {
      showSnack(context, tr('New password must be at least 6 characters'), error: true);
      return;
    }
    if (_new.text != _confirm.text) {
      showSnack(context, tr('Passwords do not match'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.post('/app/password', {'current_password': _current.text, 'new_password': _new.text});
      if (!mounted) return;
      showSnack(context, tr('Password changed'));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Change password'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(controller: _current, obscureText: true, decoration: InputDecoration(labelText: tr('Current password'))),
        const SizedBox(height: 12),
        TextField(controller: _new, obscureText: true, decoration: InputDecoration(labelText: tr('New password'))),
        const SizedBox(height: 12),
        TextField(controller: _confirm, obscureText: true, decoration: InputDecoration(labelText: tr('Confirm new password'))),
        const SizedBox(height: 24),
        ElevatedButton(onPressed: _busy ? null : _save, child: Text(_busy ? tr('Saving…') : tr('Update password'))),
      ]),
    );
  }
}
