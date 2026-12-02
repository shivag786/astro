import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'chat_screen.dart';

/// Chat list for both users and astrologers. Refreshes every few seconds while visible.
class ConversationsScreen extends StatefulWidget {
  final bool active;

  const ConversationsScreen({super.key, this.active = true});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  List<Conversation>? _items;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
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
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/conversations');
      final list = (r['items'] as List).map((e) => Conversation.fromJson(Map<String, dynamic>.from(e))).toList();
      if (mounted) setState(() => _items = list);
    } catch (_) {
      if (mounted && _items == null) setState(() => _items = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = context.read<Session>().isUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: _items == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items!.isEmpty
                  ? ListView(children: [
                      SizedBox(
                        height: 420,
                        child: EmptyView(
                          icon: Icons.chat_bubble_outline,
                          title: 'No chats yet',
                          subtitle: isUser ? 'Start a free chat with an astrologer from the home tab.' : 'User chats will appear here.',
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
                            : '${(c.lastSender == 'user') == isUser ? 'You: ' : ''}${c.lastMessage ?? ''}';
                        return ListTile(
                          tileColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          leading: Avatar(photo: c.peerPhoto, name: c.peerName, size: 54, online: c.peerOnline),
                          title: Row(children: [
                            Expanded(
                              child: Text(c.peerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontWeight: c.unread > 0 ? FontWeight.w800 : FontWeight.w600)),
                            ),
                            Text(shortTime(c.lastAt), style: TextStyle(fontSize: 12, color: c.unread > 0 ? AppColors.primary : AppColors.muted)),
                          ]),
                          subtitle: Row(children: [
                            if (c.hasActiveChat) ...[
                              const Icon(Icons.bolt, size: 15, color: AppColors.online),
                              const SizedBox(width: 2),
                            ],
                            Expanded(
                              child: Text(preview,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: c.unread > 0 ? AppColors.ink : AppColors.muted)),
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
                              MaterialPageRoute(builder: (_) => ChatScreen(conversationId: c.id, peer: c.peer)),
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
