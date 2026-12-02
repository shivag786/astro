import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets.dart';
import 'availability_screen.dart';
import 'calendar_screen.dart';
import 'community_screen.dart';
import 'earnings_screens.dart';
import 'incoming_call_screen.dart';
import 'live_host_screen.dart';
import 'profile_screen.dart';
import 'reviews_screen.dart';
import 'shell.dart';

/// Pandit home: online switch, today's numbers, quick actions and live consultation requests.
class DashboardScreen extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final void Function(int tab) openTab;

  const DashboardScreen({super.key, required this.onRefresh, required this.openTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> _earn = {};
  Map<String, dynamic> _summary = {};
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Api.get('/app/pandit/earnings'), Api.get('/app/pandit/summary')]);
      if (mounted) {
        setState(() {
          _earn = asMap(r[0]);
          _summary = asMap(r[1]);
        });
      }
    } catch (_) {}
  }

  Future<void> _setOnline(bool v) async {
    setState(() => _switching = true);
    try {
      final r = asMap(await Api.post('/app/astro/status', {'online': v}));
      if (!mounted) return;
      context.read<Session>().updateAccount(r);
      await widget.onRefresh();
      if (mounted) showSnack(context, v ? tr('You are online. Users can chat and call you now.') : tr('You are offline.'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final status = context.watch<PanditStatus>();
    final a = session.account;
    final liveId = _summary['live_session_id'];

    Widget stat(IconData icon, String value, String label, Color color, VoidCallback? onTap) => Expanded(
          child: AstroCard(
            onTap: onTap,
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 16, backgroundColor: color.withAlpha(26), child: Icon(icon, color: color, size: 18)),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ),
        );

    return RefreshIndicator(
      onRefresh: () async {
        await widget.onRefresh();
        await _load();
        await session.refreshMe();
      },
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        AstroHeader(
          showBack: false,
          actions: [HeaderIcon(icon: Icons.notifications_none, badge: status.notifications, onTap: () => push(context, const NotificationsSupportScreen()))],
          bottomPadding: 16,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(children: [
              Row(children: [
                Avatar(photo: a['photo']?.toString(), name: session.name, size: 54, online: status.online),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Namaste 🙏'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    Row(children: [
                      Flexible(child: Text(session.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(size: 20, color: Colors.white))),
                      if (a['verified'] == true) ...[const SizedBox(width: 4), const VerifiedTick(size: 17)],
                    ]),
                    Text(a['designation']?.toString() ?? 'Astrologer', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Icon(Icons.circle, size: 12, color: status.onlineSwitch ? AppColors.online : Colors.grey),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(status.onlineSwitch ? 'You are Online' : 'You are Offline'),
                          style: TextStyle(fontWeight: FontWeight.w800, color: status.onlineSwitch ? AppColors.online : AppColors.ink)),
                      Text(tr(status.onlineSwitch ? 'You are available to receive consultation requests' : 'Go online to receive chats and calls'),
                          style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                    ]),
                  ),
                  _switching
                      ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                      : Switch(value: status.onlineSwitch, onChanged: _setOnline),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(children: [
            stat(Icons.currency_rupee, money2(asDouble(_earn['today'])), "Today's Earnings", AppColors.green, () => push(context, const EarningsScreen())),
            const SizedBox(width: 10),
            stat(Icons.forum_outlined, '${asInt(_earn['today_count'])}', 'Today\'s Consultations', AppColors.violet, () => widget.openTab(PanditTabs.requests)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(children: [
            stat(Icons.star_rounded, asDouble(a['rating']) > 0 ? '${a['rating']}' : tr('New'), tr('{n} reviews', {'n': a['rating_count'] ?? 0}), AppColors.gold,
                () => push(context, const ReviewsScreen())),
            const SizedBox(width: 10),
            stat(Icons.mark_chat_unread_outlined, '${status.unread}', 'Unread messages', AppColors.orange, () => widget.openTab(PanditTabs.requests)),
          ]),
        ),
        const AstroSection('Quick Actions'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: .9,
            children: [
              for (final (icon, label, color, onTap) in [
                (Icons.chat_bubble_outline, 'Chats', AppColors.orange, () => widget.openTab(PanditTabs.requests)),
                (Icons.event_note, 'Appointments', AppColors.violet, () => widget.openTab(PanditTabs.calendar)),
                (Icons.account_balance_wallet_outlined, 'Earnings', AppColors.green, () => widget.openTab(PanditTabs.earnings)),
                (Icons.schedule, 'Availability', AppColors.info, () => push(context, const AvailabilityScreen())),
                (Icons.star_border_rounded, 'Reviews', AppColors.gold, () => push(context, const ReviewsScreen())),
                (
                  Icons.live_tv,
                  liveId != null ? 'Live now' : 'Go Live',
                  AppColors.danger,
                  () async {
                    await push(context, const GoLiveScreen());
                    _load();
                  }
                ),
                (Icons.groups_outlined, 'My Community', AppColors.goldDeep, () => push(context, const MyCommunityScreen())),
                (Icons.calendar_month_outlined, 'Calendar', AppColors.blue, () => push(context, const CalendarScreen())),
              ])
                Padding(padding: const EdgeInsets.all(4), child: FeatureTile(icon: icon, label: label, color: color, onTap: onTap)),
            ],
          ),
        ),
        const AstroSection('Recent Requests'),
        const RequestsList(compact: true),
        if (!status.visible && a['approval_status'] == 'approved')
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: NoteBox(kind: 'note', icon: Icons.visibility_off, text: 'Your profile is hidden by the admin. Users cannot see you right now.'),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: NoteBox(text: 'Keep this app open while you are online. Incoming calls ring here automatically and new messages appear instantly.'),
        ),
      ]),
    );
  }
}

/// Live list of ringing calls and chats waiting for a reply (dashboard + Requests tab).
class RequestsList extends StatefulWidget {
  final bool compact;
  final String filter; // all | call | chat

  const RequestsList({super.key, this.compact = false, this.filter = 'all'});

  @override
  State<RequestsList> createState() => _RequestsListState();
}

class _RequestsListState extends State<RequestsList> {
  Map<String, dynamic>? _d;

  @override
  void initState() {
    super.initState();
    _load();
    context.read<PanditStatus>().addListener(_load);
  }

  @override
  void dispose() {
    try {
      context.read<PanditStatus>().removeListener(_load);
    } catch (_) {}
    super.dispose();
  }

  String? _error;

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/pandit/requests'));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted && _d == null) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return LoadingOrError(error: _error, onRetry: _retry);
    final calls = widget.filter == 'chat' ? <Map<String, dynamic>>[] : asMapList(d['calls']);
    final chats = widget.filter == 'call' ? <Map<String, dynamic>>[] : asMapList(d['chats']);
    if (calls.isEmpty && chats.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(
            child: Row(children: [
          const Icon(Icons.inbox_outlined, color: AppColors.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(tr('No pending requests right now.'), style: const TextStyle(color: AppColors.muted))),
        ])),
      );
    }
    return Column(children: [
      for (final c in calls)
        AstroCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(children: [
            Avatar(name: asMap(c['user'])['name']?.toString() ?? 'U', size: 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(asMap(c['user'])['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(tr(c['type'] == 'audio' ? 'Audio Call Request' : 'Video Call Request'), style: TextStyle(color: AppColors.orange, fontSize: 12)),
              ]),
            ),
            SizedBox(
              height: 34,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.online, minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 12)),
                onPressed: () => push(context, IncomingCallScreen(call: c)),
                child: Text(tr('Answer'), style: const TextStyle(fontSize: 12.5)),
              ),
            ),
          ]),
        ),
      for (final c in chats.take(widget.compact ? 3 : 100))
        AstroCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          onTap: () async {
            await push(context, ChatScreen(conversationId: asInt(c['conversation_id']), peer: asMap(c['user'])));
            _load();
          },
          child: Row(children: [
            Avatar(name: asMap(c['user'])['name']?.toString() ?? 'U', size: 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(asMap(c['user'])['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(timeAgo(asDate(c['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                ]),
                Text(messagePreview(c['last_message'].toString()),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(width: 6),
            const StatusPill('pending', label: 'Reply'),
          ]),
        ),
    ]);
  }
}
