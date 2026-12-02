import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/birth_fields.dart';
import '../../widgets/common.dart';
import '../common/change_password_screen.dart';
import 'packages_screen.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final a = session.account;
    final birthDate = a['birth_date'] != null ? DateTime.tryParse(a['birth_date']) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: RefreshIndicator(
        onRefresh: session.refreshMe,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            child: Row(children: [
              Avatar(name: session.name, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(session.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  Text(a['phone'] ?? '', style: const TextStyle(color: AppColors.muted)),
                  if ((a['email'] ?? '').toString().isNotEmpty) Text(a['email'], style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Birth details', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              _row(Icons.person_outline, 'Gender', a['gender']),
              _row(Icons.cake_outlined, 'Date of birth', birthDate == null ? null : DateFormat('d MMM yyyy').format(birthDate)),
              _row(Icons.schedule, 'Time of birth', a['birth_time']),
              _row(Icons.place_outlined, 'Place of birth', a['birth_place']),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.workspace_premium, color: AppColors.gold),
                title: const Text('Packages'),
                subtitle: Text(session.config.freeMode ? 'All consultations are free right now' : 'View plans'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PackagesScreen())),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Change password'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
              ),
              if (session.config.supportPhone.isNotEmpty) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: const Text('Support'),
                  subtitle: Text(session.config.supportPhone),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text('Log out', style: TextStyle(color: AppColors.danger)),
                onTap: () => _confirmLogout(context),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  static Widget _row(IconData icon, String label, dynamic value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const Spacer(),
          Text((value ?? '').toString().isEmpty ? 'Not added' : value.toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

Future<void> _confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Log out?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log out')),
      ],
    ),
  );
  if (ok == true && context.mounted) await context.read<Session>().logout();
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final BirthDetails _birth;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final a = context.read<Session>().account;
    _name = TextEditingController(text: a['name'] ?? '');
    _email = TextEditingController(text: a['email'] ?? '');
    _birth = BirthDetails.fromAccount(a);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _birth.place.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final res = await Api.post('/app/me', {'name': _name.text.trim(), 'email': _email.text.trim(), ..._birth.toJson()});
      if (!mounted) return;
      context.read<Session>().updateAccount(Map<String, dynamic>.from(res));
      showSnack(context, 'Profile updated');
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
      appBar: AppBar(title: const Text('Edit profile')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
        ),
        const SizedBox(height: 20),
        BirthFields(details: _birth),
        const SizedBox(height: 26),
        ElevatedButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
      ]),
    );
  }
}
