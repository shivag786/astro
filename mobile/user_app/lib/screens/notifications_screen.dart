import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../state.dart';
import '../widgets/page.dart';

final _kindIcon = {
  'wallet': (Icons.account_balance_wallet_outlined, AppColors.green),
  'order': (Icons.shopping_bag_outlined, AppColors.orange),
  'appointment': (Icons.event_available_outlined, AppColors.violet),
  'offer': (Icons.local_offer_outlined, AppColors.danger),
  'call': (Icons.call_outlined, AppColors.info),
};

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/notifications');
      if (mounted) setState(() => _items = asMapList(r['items']));
      await Api.post('/app/notifications/read');
      AppState.instance.refresh();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_items == null) {
        setState(() => _error = e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AstroPage(
      title: 'Notifications',
      subtitle: 'Consultation reminders, wallet updates and offers.',
      actions: const [],
      onRefresh: _load,
      content: [
        const SizedBox(height: 12),
        if (items == null)
          LoadingOrError(error: _error, onRetry: _retry)
        else if (items.isEmpty)
          const EmptyView(icon: Icons.notifications_none, title: 'No notifications yet')
        else
          for (final (i, n) in items.indexed)
            FadeSlideIn(
                index: i,
                child: AstroCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  color: n['is_read'] == true ? Colors.white : AppColors.cream,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(
                      backgroundColor: (_kindIcon[n['kind']]?.$2 ?? AppColors.orange).withAlpha(26),
                      child: Icon(_kindIcon[n['kind']]?.$1 ?? Icons.notifications_none, color: _kindIcon[n['kind']]?.$2 ?? AppColors.orange),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        if ((n['body'] ?? '').toString().isNotEmpty) Text(n['body'].toString(), style: const TextStyle(fontSize: 12.5, height: 1.4)),
                        const SizedBox(height: 3),
                        Text(timeAgo(asDate(n['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                      ]),
                    ),
                  ]),
                )),
      ],
    );
  }
}
