import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/rating_dialog.dart';
import '../call/outgoing_call_screen.dart';
import '../user/packages_screen.dart';

/// Real-time chat between a user and an astrologer.
/// New messages arrive through quick polling (`after_id`) so both sides see them without refreshing.
class ChatScreen extends StatefulWidget {
  final int conversationId;
  final Map<String, dynamic> peer;

  const ChatScreen({super.key, required this.conversationId, required this.peer});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final List<ChatMessage> _messages = [];
  Timer? _timer;
  bool _loading = true;
  bool _polling = false;
  bool _sending = false;
  bool _peerTyping = false;
  bool _peerOnline = false;
  bool _peerBusy = false;
  int _peerLastRead = 0;
  Map<String, dynamic>? _session;
  DateTime _lastTypingSent = DateTime(2000);
  int _tempId = -1;

  late final Session _me = context.read<Session>();
  String get _myRole => _me.role ?? 'user';
  int get _lastId => _messages.where((m) => m.id > 0).fold(0, (p, m) => m.id > p ? m.id : p);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _peerOnline = widget.peer['online'] == true;
    _fetch(initial: true);
    _timer = Timer.periodic(Duration(milliseconds: _me.config.chatPollMs), (_) => _fetch());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _fetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool initial = false}) async {
    if (_polling) return;
    _polling = true;
    try {
      final r = await Api.get('/app/conversations/${widget.conversationId}/messages',
          query: initial ? null : {'after_id': _lastId});
      if (!mounted) return;
      final incoming = (r['messages'] as List).map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e))).toList();
      setState(() {
        final known = _messages.map((m) => m.id).toSet();
        for (final m in incoming) {
          if (!known.contains(m.id)) _messages.add(m);
        }
        _messages.sort((a, b) {
          if (a.id < 0 && b.id > 0) return 1; // pending messages stay at the end
          if (b.id < 0 && a.id > 0) return -1;
          return a.id.abs().compareTo(b.id.abs());
        });
        _peerTyping = r['peer_typing'] == true;
        _peerOnline = r['peer_online'] == true;
        _peerBusy = r['peer_busy'] == true;
        _peerLastRead = (r['peer_last_read_id'] ?? 0) as int;
        _session = r['session'] == null ? null : Map<String, dynamic>.from(r['session']);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (initial && mounted) {
        setState(() => _loading = false);
        showSnack(context, e.message, error: true);
      }
    } finally {
      _polling = false;
    }
  }

  void _onTyping(String _) {
    final now = DateTime.now();
    if (now.difference(_lastTypingSent).inSeconds >= 3) {
      _lastTypingSent = now;
      Api.post('/app/conversations/${widget.conversationId}/typing').catchError((_) => null);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final temp = ChatMessage(id: _tempId--, sender: _myRole, body: text, createdAt: DateTime.now(), pending: true);
    setState(() {
      _messages.add(temp);
      _sending = true;
    });
    _input.clear();

    try {
      final r = await Api.post('/app/conversations/${widget.conversationId}/messages', {'body': text});
      if (!mounted) return;
      final saved = ChatMessage.fromJson(Map<String, dynamic>.from(r['message']));
      setState(() {
        _messages.removeWhere((m) => m.id == temp.id);
        if (!_messages.any((m) => m.id == saved.id)) _messages.add(saved);
        if (r['session'] != null) _session = Map<String, dynamic>.from(r['session']);
      });
      if (r['session_started'] == true) _fetch(); // pick up the "chat started" note
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _messages.removeWhere((m) => m.id == temp.id));
      _input.text = text;
      if (e.paymentRequired) {
        _showPaymentSheet(e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showPaymentSheet(String message) {
    showModalBottomSheet(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.workspace_premium, color: AppColors.gold, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(c);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PackagesScreen()));
            },
            child: const Text('View packages'),
          ),
        ]),
      ),
    );
  }

  Future<void> _endChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('End this chat?'),
        content: const Text('You can start a new chat anytime.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('End chat')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await Api.post('/app/conversations/${widget.conversationId}/end');
      await _fetch();
      if (mounted && _myRole == 'user' && r['consultation_id'] != null) {
        await showRatingDialog(context, r['consultation_id'] as int, widget.peer['name'] ?? '');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _videoCall() {
    if (!_peerOnline) {
      showSnack(context, '${widget.peer['name']} is offline right now', error: true);
      return;
    }
    if (_peerBusy) {
      showSnack(context, '${widget.peer['name']} is on another call', error: true);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OutgoingCallScreen(astrologerId: widget.peer['id'] as int, name: widget.peer['name'] ?? '', photo: widget.peer['photo']),
      ),
    );
  }

  void _showUserDetails() {
    final p = widget.peer;
    showModalBottomSheet(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _detail(Icons.person_outline, 'Gender', p['gender']),
          _detail(Icons.cake_outlined, 'Date of birth',
              p['birth_date'] == null ? null : DateFormat('d MMM yyyy').format(DateTime.parse(p['birth_date']))),
          _detail(Icons.schedule, 'Time of birth', p['birth_time']),
          _detail(Icons.place_outlined, 'Place of birth', p['birth_place']),
        ]),
      ),
    );
  }

  Widget _detail(IconData icon, String label, dynamic v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const Spacer(),
          Text((v ?? '').toString().isEmpty ? '—' : v.toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final name = widget.peer['name']?.toString() ?? '';
    final status = _peerTyping ? 'typing…' : (_peerBusy ? 'on a call' : (_peerOnline ? 'online' : 'offline'));

    return Scaffold(
      backgroundColor: const Color(0xFFF3F0FA),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          Avatar(photo: widget.peer['photo'], name: name, size: 40, online: _peerOnline),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(status,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _peerTyping || _peerOnline ? AppColors.online : AppColors.muted)),
            ]),
          ),
        ]),
        actions: [
          if (_myRole == 'user') IconButton(onPressed: _videoCall, icon: const Icon(Icons.videocam_outlined), tooltip: 'Video call'),
          if (_myRole == 'astrologer') IconButton(onPressed: _showUserDetails, icon: const Icon(Icons.badge_outlined), tooltip: 'Birth details'),
        ],
      ),
      body: Column(children: [
        if (_session != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            color: AppColors.soft,
            child: Row(children: [
              const Icon(Icons.bolt, color: AppColors.primary, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _session!['billing_mode'] == 'free' ? 'Free consultation in progress' : 'Consultation in progress',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryDark, fontSize: 13),
                ),
              ),
              TextButton(onPressed: _endChat, child: const Text('End chat', style: TextStyle(color: AppColors.danger))),
            ]),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? EmptyView(
                      icon: Icons.forum_outlined,
                      title: 'Say hello 👋',
                      subtitle: _myRole == 'user'
                          ? 'Share your question and birth details. $name will reply here.'
                          : 'No messages yet.',
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      itemCount: _messages.length + (_peerTyping ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (_peerTyping && i == 0) return const _TypingBubble();
                        final m = _messages[_messages.length - 1 - (i - (_peerTyping ? 1 : 0))];
                        return _Bubble(message: m, mine: m.sender == _myRole, read: m.id > 0 && m.id <= _peerLastRead);
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            color: Colors.white,
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  onChanged: _onTyping,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Type a message…',
                    fillColor: const Color(0xFFF3F0FA),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                child: IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine;
  final bool read;

  const _Bubble({required this.message, required this.mine, required this.read});

  @override
  Widget build(BuildContext context) {
    if (message.sender == 'system') {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xFFE4DEF5), borderRadius: BorderRadius.circular(20)),
          child: Text('${message.body} • ${DateFormat('h:mm a').format(message.createdAt)}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
        ),
      );
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(13, 9, 11, 6),
        decoration: BoxDecoration(
          color: mine ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
          boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 4, offset: const Offset(0, 1))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          SelectableText(message.body, style: TextStyle(color: mine ? Colors.white : AppColors.ink, fontSize: 15, height: 1.35)),
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(DateFormat('h:mm a').format(message.createdAt),
                style: TextStyle(fontSize: 10.5, color: mine ? Colors.white70 : AppColors.muted)),
            if (mine) ...[
              const SizedBox(width: 4),
              Icon(
                message.pending ? Icons.schedule : (read ? Icons.done_all : Icons.done),
                size: 14,
                color: read ? const Color(0xFF7DD3FC) : Colors.white70,
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final t = ((_c.value * 3) - i).clamp(0.0, 1.0);
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: AppColors.muted.withAlpha((80 + 175 * (1 - (t - .5).abs() * 2)).clamp(80, 255).toInt()),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
