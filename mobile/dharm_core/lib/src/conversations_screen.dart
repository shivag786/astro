import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'api.dart';
import 'i18n.dart';
import 'lifecycle.dart';
import 'motion.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';
import 'chat_screen.dart';

/// Chat list for both users and astrologers. Refreshes every few seconds while visible.
class ConversationsScreen extends StatefulWidget {
  final bool active;
  final bool showAppBar;
  final void Function(BuildContext context, Map<String, dynamic> peer)? onVideoCall;
  final void Function(BuildContext context)? onPaymentRequired;

  const ConversationsScreen({super.key, this.active = true, this.showAppBar = true, this.onVideoCall, this.onPaymentRequired});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  List<Conversation>? _items;
  PollTimer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = PollTimer(const Duration(seconds: 4), () {
      if (widget.active && (ModalRoute.of(context)?.isCurrent ?? true)) _load();
    });
  }

  @override
  void didUpdateWidget(covariant ConversationsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  @override
  void dispose() {
    _timer?.dispose();
    super.dispose();
  }

  String? _error;

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/conversations');
      final list = (r['items'] as List).map((e) => Conversation.fromJson(Map<String, dynamic>.from(e))).toList();
      if (mounted) setState(() => _items = list);
    } on ApiException catch (e) {
      if (mounted && _items == null) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = context.read<Session>().role == 'user';
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: Text(tr('Chats'))) : null,
      body: _items == null
          ? LoadingOrError(error: _error, onRetry: _retry)
          : RefreshIndicator(
              onRefresh: _load,
              child: _items!.isEmpty
                  ? ListView(children: [
                      SizedBox(
                        height: 420,
                        child: EmptyView(
                          icon: Icons.chat_bubble_outline,
                          title: tr('No chats yet'),
                          subtitle: isUser ? 'Start a chat with a pandit or astrologer.' : 'User chats will appear here.',
                        ),
                      ),
                    ])
                  : ListView.separated(
                      itemCount: _items!.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, indent: 84),
                      itemBuilder: (_, i) {
                        final c = _items![i];
                        final preview = c.lastSender == 'system'
                            ? c.lastMessage ?? ''
                            : '${(c.lastSender == 'user') == isUser ? '${tr('You')}: ' : ''}${messagePreview(c.lastMessage)}';
                        return ListTile(
                          tileColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          leading: Avatar(photo: c.peerPhoto, name: c.peerName, size: 54, online: c.peerOnline),
                          title: Row(children: [
                            Expanded(
                              child: Text(c.peerName,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: c.unread > 0 ? FontWeight.w800 : FontWeight.w600)),
                            ),
                            Text(shortTime(c.lastAt), style: TextStyle(fontSize: 12, color: c.unread > 0 ? AppColors.primary : AppColors.muted)),
                          ]),
                          subtitle: Row(children: [
                            if (c.hasActiveChat) ...[
                              const Icon(Icons.bolt, size: 15, color: AppColors.online),
                              const SizedBox(width: 2),
                            ],
                            Expanded(
                              child: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.unread > 0 ? AppColors.ink : AppColors.muted)),
                            ),
                            if (c.unread > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
                                child: Text('${c.unread}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                              ),
                          ]),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ChatScreen(conversationId: c.id, peer: c.peer, onVideoCall: widget.onVideoCall, onPaymentRequired: widget.onPaymentRequired)),
                            );
                            _load();
                          },
                        );
                      },
                    ),
            ),
    );
  }
}
