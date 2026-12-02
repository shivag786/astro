import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../common/change_password_screen.dart';

class AstroProfileScreen extends StatelessWidget {
  const AstroProfileScreen({super.key});

  List<String> _list(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : [];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final a = session.account;

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: RefreshIndicator(
        onRefresh: session.refreshMe,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            child: Column(children: [
              Avatar(photo: a['photo'], name: session.name, size: 90),
              const SizedBox(height: 12),
              Text(session.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(a['email'] ?? '', style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: _list(a['skills']).map((s) => Tag(s)).toList()),
              const SizedBox(height: 8),
              Text(_list(a['languages']).join(' • '), style: const TextStyle(color: AppColors.muted)),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.edit_note),
                title: const Text('Edit phone & short intro'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _editIntro(context, a),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Change password'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.admin_panel_settings_outlined),
                title: Text('Profile photo, expertise & rates'),
                subtitle: Text('Managed by the admin. Contact admin to update.'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text('Log out', style: TextStyle(color: AppColors.danger)),
                subtitle: const Text('You will go offline'),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Log out?'),
                      content: const Text('You will stop receiving calls and chats.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log out')),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) await context.read<Session>().logout();
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _editIntro(BuildContext context, Map<String, dynamic> a) async {
    final phone = TextEditingController(text: a['phone'] ?? '');
    final intro = TextEditingController(text: a['short_bio'] ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit details'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          const SizedBox(height: 12),
          TextField(controller: intro, maxLength: 255, maxLines: 3, decoration: const InputDecoration(labelText: 'Short intro')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              try {
                final r = await Api.post('/app/me', {'phone': phone.text.trim(), 'short_bio': intro.text.trim()});
                if (c.mounted) {
                  c.read<Session>().updateAccount(Map<String, dynamic>.from(r));
                  Navigator.pop(c, true);
                }
              } on ApiException catch (e) {
                if (c.mounted) showSnack(c, e.message, error: true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    phone.dispose();
    intro.dispose();
    if (saved == true && context.mounted) showSnack(context, 'Saved');
  }
}
