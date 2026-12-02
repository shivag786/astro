import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'astro_shell.dart';

class AstroDashboardScreen extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final VoidCallback openChats;

  const AstroDashboardScreen({super.key, required this.onRefresh, required this.openChats});

  @override
  State<AstroDashboardScreen> createState() => _AstroDashboardScreenState();
}

class _AstroDashboardScreenState extends State<AstroDashboardScreen> {
  bool _switching = false;

  Future<void> _setOnline(bool value) async {
    setState(() => _switching = true);
    try {
      final r = await Api.post('/app/astro/status', {'online': value});
      if (!mounted) return;
      context.read<Session>().updateAccount(Map<String, dynamic>.from(r));
      await widget.onRefresh();
      if (mounted) showSnack(context, value ? 'You are online. Users can now call you.' : 'You are offline.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Widget _stat(IconData icon, String value, String label, Color color, {VoidCallback? onTap}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink)),
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final status = context.watch<AstroStatus>();
    final a = session.account;
    final online = status.onlineSwitch;

    return RefreshIndicator(
      onRefresh: () async {
        await widget.onRefresh();
        await session.refreshMe();
      },
      child: ListView(padding: EdgeInsets.zero, children: [
        Container(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 28),
          decoration: const BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Avatar(photo: a['photo'], name: session.name, size: 58, online: status.online),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Welcome back', style: TextStyle(color: Colors.white70)),
                  Text(session.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                ]),
              ),
            ]),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                Icon(Icons.circle, size: 14, color: online ? AppColors.online : Colors.grey),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(online ? 'You are ONLINE' : 'You are OFFLINE',
                        style: TextStyle(fontWeight: FontWeight.w800, color: online ? AppColors.online : AppColors.ink)),
                    Text(online ? 'Users can chat & video call you' : 'Go online to receive video calls',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ]),
                ),
                _switching
                    ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                    : Switch(value: online, activeTrackColor: AppColors.online, onChanged: _setOnline),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            if (!status.visible)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(14)),
                child: const Row(children: [
                  Icon(Icons.visibility_off, color: Colors.orange),
                  SizedBox(width: 10),
                  Expanded(child: Text('Your profile is hidden by the admin. Users cannot see you right now.')),
                ]),
              ),
            Row(children: [
              _stat(Icons.mark_chat_unread_outlined, '${status.unread}', 'Unread messages', AppColors.primary, onTap: widget.openChats),
              const SizedBox(width: 12),
              _stat(Icons.bolt, '${status.activeChats}', 'Active chats', AppColors.online, onTap: widget.openChats),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _stat(Icons.star_rounded, (a['rating'] ?? 0) == 0 ? 'New' : '${a['rating']}', '${a['rating_count'] ?? 0} reviews', AppColors.gold),
              const SizedBox(width: 12),
              _stat(Icons.people_alt_outlined, '${a['total_consultations'] ?? 0}', 'Consultations', Colors.blue),
            ]),
            const SizedBox(height: 16),
            const SectionCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, color: AppColors.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Keep this app open while you are online. Incoming video calls ring here automatically, '
                    'and new chat messages appear instantly in the Chats tab.',
                    style: TextStyle(color: AppColors.muted, height: 1.45),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
