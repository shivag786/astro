import 'package:flutter/material.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Blocking: asks to confirm, then blocks [type] ('user' / 'astrologer') #[id].
/// Returns true when blocked. Blocked people disappear from the feed and live chat and cannot message or call.
Future<bool> confirmBlock(BuildContext context, {required String type, required int id, required String name}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.block, color: AppColors.danger, size: 34),
      title: Text(tr('Block {name}?', {'name': name})),
      content: Text(
          tr('You will no longer see their posts, comments or live messages, and you cannot message or call each other. You can unblock them any time from Blocked accounts.'),
          style: const TextStyle(color: AppColors.muted, height: 1.45)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Block'), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  try {
    final r = asMap(await Api.post('/app/blocks', {'target_type': type, 'target_id': id}));
    if (context.mounted) showSnack(context, tr(r['message']?.toString() ?? 'Blocked'));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
    return false;
  }
}

/// One option in a "…" menu (report, block, delete…).
class SafetyAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const SafetyAction(this.icon, this.label, this.onTap, {this.danger = false});
}

/// Bottom sheet with actions for a post, comment or message.
Future<void> showActionSheet(BuildContext context, List<SafetyAction> actions, {String? title}) {
  return showModalBottomSheet(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (title != null)
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 6), child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(size: 17))),
        for (final a in actions)
          ListTile(
            leading: Icon(a.icon, color: a.danger ? AppColors.danger : AppColors.ink),
            title: Text(tr(a.label), style: TextStyle(color: a.danger ? AppColors.danger : AppColors.ink, fontWeight: FontWeight.w600)),
            onTap: () {
              Navigator.pop(c);
              a.onTap();
            },
          ),
        const SizedBox(height: 6),
      ]),
    ),
  );
}

/// Profile / Settings → Blocked accounts.
class BlockedAccountsScreen extends StatefulWidget {
  const BlockedAccountsScreen({super.key});

  @override
  State<BlockedAccountsScreen> createState() => _BlockedAccountsScreenState();
}

class _BlockedAccountsScreenState extends State<BlockedAccountsScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/blocks'));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _unblock(Map<String, dynamic> p) async {
    try {
      await Api.post('/app/blocks/remove', {'target_type': p['type'], 'target_id': p['id']});
      if (!mounted) return;
      setState(() => _items!.remove(p));
      showSnack(context, tr('{name} unblocked', {'name': p['name']?.toString() ?? ''}));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const AstroHeader(
            title: 'Blocked', titleAccent: 'accounts', subtitle: 'People you blocked cannot message or call you, and you won\'t see their posts.', compact: true),
        Expanded(
          child: AsyncBody(
            loading: _items == null,
            error: _items == null ? _error : null,
            onRetry: () {
              setState(() => _error = null);
              _load();
            },
            builder: () => _items!.isEmpty
                ? const EmptyView(
                    icon: Icons.verified_user_outlined, title: 'Nobody is blocked', subtitle: 'Block someone from their post, comment, live message or chat menu.')
                : ListView(padding: const EdgeInsets.all(16), children: [
                    for (final (i, p) in _items!.indexed)
                      FadeSlideIn(
                        index: i,
                        child: AstroCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Row(children: [
                            Avatar(photo: p['photo']?.toString(), name: p['name']?.toString() ?? '', size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(tr(p['type'] == 'astrologer' ? 'Astrologer' : 'User'), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                              ]),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
                              onPressed: () => _unblock(p),
                              child: Text(tr('Unblock')),
                            ),
                          ]),
                        ),
                      ),
                  ]),
          ),
        ),
      ]),
    );
  }
}
