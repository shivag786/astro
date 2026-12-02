import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'api.dart';
import 'astro_ui.dart';
import 'gifts.dart';
import 'safety.dart';
import 'i18n.dart';
import 'lifecycle.dart';
import 'motion.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';
import 'rating_dialog.dart';
import 'report_sheet.dart';

/// Real-time chat between a user and an astrologer.
/// New messages arrive through quick polling (`after_id`) so both sides see them without refreshing.
class ChatScreen extends StatefulWidget {
  final int conversationId;
  final Map<String, dynamic> peer;

  /// User app: opens the outgoing video / audio call screen.
  final void Function(BuildContext context, Map<String, dynamic> peer)? onVideoCall;
  final void Function(BuildContext context, Map<String, dynamic> peer)? onAudioCall;

  /// User app: opens "Top Up Wallet" when the balance is too low.
  final void Function(BuildContext context)? onPaymentRequired;

  /// User app: opens the astrologer profile.
  final void Function(BuildContext context, Map<String, dynamic> peer)? onOpenProfile;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.peer,
    this.onVideoCall,
    this.onAudioCall,
    this.onPaymentRequired,
    this.onOpenProfile,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final List<ChatMessage> _messages = [];
  PollTimer? _timer;
  PollTimer? _clock;
  bool _loading = true;
  bool _polling = false;
  bool _sending = false;
  bool _peerTyping = false;
  bool _peerOnline = false;
  bool _peerBusy = false;
  bool _showTools = false;
  int _peerLastRead = 0;
  Map<String, dynamic>? _session;
  DateTime _serverOffsetBase = DateTime.now();
  Duration _serverOffset = Duration.zero;
  DateTime _lastTypingSent = DateTime(2000);
  int _tempId = -1;
  final _gifts = GiftOverlayController();

  late final Session _me = context.read<Session>();
  String get _myRole => _me.role;
  bool get _isUser => _myRole == 'user';
  int get _lastId => _messages.where((m) => m.id > 0).fold(0, (p, m) => m.id > p ? m.id : p);

  static const _quick = [
    ['Remedies', Icons.spa_outlined, 'Please suggest remedies for my problem.'],
    ['Predictions', Icons.auto_graph, 'What do my stars predict for the coming months?'],
    ['Lucky Numbers', Icons.diamond_outlined, 'What are my lucky numbers and colours?'],
    ['Puja', Icons.local_fire_department_outlined, 'Which puja should I do for better results?'],
  ];

  static const _questions = [
    'Will I get a job change this year?',
    'When will I get married?',
    'Is this a good time to invest?',
    'How will my health be this year?',
    'Is my partner compatible with me?',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _peerOnline = widget.peer['online'] == true;
    _fetch(initial: true);
    _timer = PollTimer(Duration(milliseconds: _me.config.chatPollMs), () => _fetch());
    _clock = PollTimer(const Duration(seconds: 1), () {
      if (mounted && _session != null) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _fetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.dispose();
    _clock?.dispose();
    _input.dispose();
    _gifts.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool initial = false}) async {
    if (_polling) return;
    _polling = true;
    try {
      final r = await Api.get('/app/conversations/${widget.conversationId}/messages', query: initial ? null : {'after_id': _lastId});
      if (!mounted) return;
      final incoming = (r['messages'] as List).map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e))).toList();
      final server = asDate(r['server_time']);
      setState(() {
        final known = _messages.map((m) => m.id).toSet();
        for (final m in incoming) {
          if (known.contains(m.id)) continue;
          _messages.add(m);
          if (!initial && m.sender != _myRole && m.body.startsWith('[gift]')) _playGift(m.body, m.sender == 'user' ? (widget.peer['name']?.toString() ?? '') : '');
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
        final wasPaid = _session != null && _session!['billing_mode'] != 'free';
        _session = r['session'] == null ? null : Map<String, dynamic>.from(r['session']);
        // The server closed a paid chat by itself (balance used up / idle): show the user what was charged.
        if (wasPaid && _session == null && _isUser && !_endingByMe) Future.microtask(_billAfterAutoEnd);
        if (server != null) {
          _serverOffsetBase = DateTime.now();
          _serverOffset = server.difference(_serverOffsetBase);
        }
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

  /// Set while the user ends the chat themselves, so the bill is shown once.
  bool _endingByMe = false;

  Future<void> _billAfterAutoEnd() async {
    try {
      final r = asMap(await Api.post('/app/conversations/${widget.conversationId}/end'));
      if (mounted && r['bill'] is Map) await _showBill(asMap(r['bill']));
    } on ApiException {
      // Only a summary: the charge itself is already done on the server.
    }
  }

  void _playGift(String body, String from) {
    try {
      final g = asMap(jsonDecode(body.substring(6)));
      _gifts.play(GiftItem.fromJson({...g, 'id': 0}), from.isEmpty ? (widget.peer['name']?.toString() ?? '') : from);
    } catch (_) {}
  }

  Future<void> _sendGift() async {
    setState(() => _showTools = false);
    final name = widget.peer['name']?.toString() ?? '';
    final g = await showGiftPicker(context, toName: name, send: (g) async {
      final r = asMap(await Api.post('/app/conversations/${widget.conversationId}/gift', {'gift_id': g.id}));
      return asDouble(r['balance']);
    });
    if (g == null || !mounted) return;
    _gifts.play(g, _me.name.isEmpty ? tr('You') : _me.name);
    _fetch();
  }

  Future<void> _sendVideo() async {
    setState(() => _showTools = false);
    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 3));
    if (picked == null || !mounted) return;
    final temp = ChatMessage(id: _tempId--, sender: _myRole, body: tr('Sending video…'), createdAt: DateTime.now(), pending: true);
    setState(() => _messages.add(temp));
    try {
      final r = await Api.upload('/app/conversations/${widget.conversationId}/video', files: {'video': picked.path});
      _applySent(temp, r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _messages.removeWhere((m) => m.id == temp.id));
      _handleSendError(e);
    }
  }

  void _messageActions(ChatMessage m) {
    if (m.id <= 0 || m.sender == 'system') return;
    final mine = m.sender == _myRole;
    final plain = !m.body.startsWith('[');
    showActionSheet(context, [
      if (plain)
        SafetyAction(Icons.copy, 'Copy text', () {
          Clipboard.setData(ClipboardData(text: m.body));
          showSnack(context, tr('Copied'));
        }),
      if (!mine)
        SafetyAction(Icons.flag_outlined, 'Report message', () {
          showReportSheet(context, name: widget.peer['name']?.toString() ?? '', conversationId: widget.conversationId, contentType: 'message', contentId: m.id);
        }),
    ]);
  }

  void _peerMenu() {
    final name = widget.peer['name']?.toString() ?? '';
    showActionSheet(
        context,
        [
          SafetyAction(Icons.flag_outlined, 'Report {name}'.replaceAll('{name}', name),
              () => showReportSheet(context, targetId: asInt(widget.peer['id']), name: name, conversationId: widget.conversationId)),
          SafetyAction(Icons.block, 'Block {name}'.replaceAll('{name}', name), () async {
            if (await confirmBlock(context, type: _isUser ? 'astrologer' : 'user', id: asInt(widget.peer['id']), name: name) && mounted) Navigator.maybePop(context);
          }, danger: true),
        ],
        title: name);
  }

  void _onTyping(String _) {
    final now = DateTime.now();
    if (now.difference(_lastTypingSent).inSeconds >= 3) {
      _lastTypingSent = now;
      Api.post('/app/conversations/${widget.conversationId}/typing').catchError((_) => null);
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    final temp = ChatMessage(id: _tempId--, sender: _myRole, body: text, createdAt: DateTime.now(), pending: true);
    setState(() {
      _messages.add(temp);
      _sending = true;
      _showTools = false;
    });
    if (preset == null) _input.clear();

    try {
      final r = await Api.post('/app/conversations/${widget.conversationId}/messages', {'body': text});
      _applySent(temp, r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _messages.removeWhere((m) => m.id == temp.id));
      if (preset == null) _input.text = text;
      _handleSendError(e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _applySent(ChatMessage temp, dynamic r) {
    if (!mounted) return;
    final saved = ChatMessage.fromJson(Map<String, dynamic>.from(r['message']));
    setState(() {
      _messages.removeWhere((m) => m.id == temp.id);
      if (!_messages.any((m) => m.id == saved.id)) _messages.add(saved);
      if (r['session'] != null) _session = Map<String, dynamic>.from(r['session']);
    });
    if (r['session_started'] == true) _fetch(); // pick up the "chat started" note
  }

  void _handleSendError(ApiException e) {
    if (e.paymentRequired) {
      _showPaymentSheet(e.message);
    } else {
      showSnack(context, e.message, error: true);
    }
  }

  Future<void> _sendImage(ImageSource source) async {
    setState(() => _showTools = false);
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 82);
    if (picked == null || !mounted) return;
    final temp = ChatMessage(id: _tempId--, sender: _myRole, body: tr('Sending photo…'), createdAt: DateTime.now(), pending: true);
    setState(() => _messages.add(temp));
    try {
      final r = await Api.upload('/app/conversations/${widget.conversationId}/image', files: {'image': picked.path});
      _applySent(temp, r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _messages.removeWhere((m) => m.id == temp.id));
      _handleSendError(e);
    }
  }

  /// Shares the user's own birth details, or a family member's (family profiles from the user app).
  Future<void> _shareBirthDetails() async {
    final a = _me.account;
    List<Map<String, dynamic>> family = [];
    try {
      family = asMapList(asMap(await Api.get('/app/kundli'))['items']);
    } catch (_) {}
    if (!mounted) return;
    final me = {'name': a['name'], 'birth_date': a['birth_date'], 'birth_time': a['birth_time'], 'place': a['birth_place'], 'relation_label': tr('Me')};
    Map<String, dynamic>? who = me;
    if (family.isNotEmpty) {
      who = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(tr('Whose birth details?'), style: AppText.display(size: 19))),
            for (final p in [me, ...family])
              ListTile(
                leading:
                    CircleAvatar(backgroundColor: AppColors.soft, child: Text((p['name'] ?? '?').toString().characters.first, style: TextStyle(color: AppColors.orange))),
                title: Text(p['name']?.toString() ?? ''),
                subtitle: Text([p['relation_label'], p['sun_sign']].whereType<Object>().join(' · ')),
                onTap: () => Navigator.pop(c, p),
              ),
          ]),
        ),
      );
      if (who == null || !mounted) return;
    }
    if ((who['birth_date'] ?? '').toString().isEmpty) {
      showSnack(context, tr('Add your birth details in Profile first'), error: true);
      return;
    }
    final date = DateTime.tryParse(who['birth_date'].toString());
    final isMe = identical(who, me);
    _send([
      isMe ? tr('My birth details') : tr('Birth details of my {relation}', {'relation': who['relation_label'].toString().toLowerCase()}),
      '${tr('Name')}: ${who['name'] ?? ''}',
      '${tr('Date of birth')}: ${date == null ? who['birth_date'] : DateFormat('d MMM yyyy').format(date)}',
      '${tr('Time of birth')}: ${who['birth_time'] ?? '—'}',
      '${tr('Place of birth')}: ${who['place'] ?? '—'}',
    ].join('\n'));
  }

  void _showPaymentSheet(String message) {
    showModalBottomSheet(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger.withAlpha(28)),
            child: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.danger, size: 32),
          ),
          const SizedBox(height: 12),
          Text(tr('Low Wallet Balance'), style: AppText.display(size: 22)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 18),
          GradientButton('Add Money Now', onPressed: () {
            Navigator.pop(c);
            widget.onPaymentRequired?.call(context);
          }),
        ]),
      ),
    );
  }

  Future<void> _endChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('End this chat?')),
        content: Text(tr('You can start a new chat anytime.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('End chat'), style: const TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    _endingByMe = true;
    try {
      final r = await Api.post('/app/conversations/${widget.conversationId}/end');
      await _fetch();
      if (mounted && _isUser && r['bill'] is Map) await _showBill(asMap(r['bill']));
      if (mounted && _isUser && r['consultation_id'] != null) {
        await showRatingDialog(context, r['consultation_id'] as int, widget.peer['name'] ?? '');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      _endingByMe = false;
    }
  }

  void _call(bool video) {
    if (!_peerOnline) {
      showSnack(context, tr('{name} is offline right now', {'name': widget.peer['name']}), error: true);
      return;
    }
    if (_peerBusy) {
      showSnack(context, tr('{name} is on another call', {'name': widget.peer['name']}), error: true);
      return;
    }
    (video ? widget.onVideoCall : widget.onAudioCall)?.call(context, widget.peer);
  }

  void _showUserDetails() {
    final p = widget.peer;
    showModalBottomSheet(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name'] ?? '', style: AppText.display(size: 21)),
          const SizedBox(height: 10),
          KeyValueRow(icon: Icons.person_outline, label: 'Gender', value: '${p['gender'] ?? '—'}'),
          KeyValueRow(
              icon: Icons.cake_outlined, label: 'Date of birth', value: p['birth_date'] == null ? '—' : DateFormat('d MMM yyyy').format(DateTime.parse(p['birth_date']))),
          KeyValueRow(icon: Icons.schedule, label: 'Time of birth', value: '${p['birth_time'] ?? '—'}'),
          KeyValueRow(icon: Icons.place_outlined, label: 'Place of birth', value: '${p['birth_place'] ?? '—'}'),
        ]),
      ),
    );
  }

  String get _sessionClock {
    final started = asDate(_session?['started_at']);
    if (started == null) return '00:00';
    final now = DateTime.now().add(_serverOffset);
    final s = now.difference(started).inSeconds.clamp(0, 999999);
    final h = s ~/ 3600;
    final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return h > 0 ? '${h.toString().padLeft(2, '0')}:$m:$ss' : '$m:$ss';
  }

  double get _rate => asDouble(_session?['rate_per_min'] ?? widget.peer['chat_rate']);

  Widget _header() {
    final name = widget.peer['name']?.toString() ?? '';
    final status = _peerTyping ? tr('typing…') : (_peerBusy ? tr('on a call') : (_peerOnline ? tr('Online') : tr('Offline')));
    return AstroHeader(
      bottomPadding: 14,
      actions: [
        HeaderIcon(icon: Icons.more_vert, onTap: _peerMenu),
      ],
      child: Row(children: [
        GestureDetector(
          onTap: _isUser ? () => widget.onOpenProfile?.call(context, widget.peer) : _showUserDetails,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
              child: Avatar(photo: widget.peer['photo'], name: name, size: 58, borderColor: Colors.transparent),
            ),
            Positioned(bottom: -6, left: 4, child: OnlineBadge(online: _peerOnline, busy: _peerBusy)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(size: 20, color: Colors.white))),
              if (_isUser && widget.peer['verified'] == true) ...[const SizedBox(width: 4), const VerifiedTick(size: 17)],
            ]),
            Text(
              _isUser ? (widget.peer['designation'] ?? status).toString() : status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _peerTyping ? AppColors.online : Colors.white70, fontSize: 12.5),
            ),
            if (_isUser && asDouble(widget.peer['rating']) > 0)
              Row(children: [
                Icon(Icons.star_rounded, color: AppColors.gold, size: 16),
                Text(' ${asDouble(widget.peer['rating']).toStringAsFixed(1)} ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                Text('(${asInt(widget.peer['rating_count'])} ${tr('reviews')})', style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
              ]),
          ]),
        ),
        if (_isUser && _rate > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: const Color(0xFFFFF4E8), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text('${money2(_rate)}/min', style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
              Text(tr('Chat Consultation'), style: TextStyle(fontSize: 9.5, color: AppColors.orangeDark)),
            ]),
          ),
        if (!_isUser) IconButton(onPressed: _showUserDetails, icon: const Icon(Icons.badge_outlined, color: Colors.white), tooltip: tr('Birth details')),
      ]),
    );
  }

  Widget _actionsRow() {
    if (!_isUser) return const SizedBox.shrink();
    Widget tab(IconData icon, String label, VoidCallback? onTap, {bool active = false}) => Expanded(
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: active ? AppColors.orange : Colors.transparent, width: 2.2))),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: active ? AppColors.orange : AppColors.muted),
                const SizedBox(width: 5),
                Text(tr(label), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: active ? AppColors.orange : AppColors.muted)),
              ]),
            ),
          ),
        );
    return Container(
      color: Colors.white,
      child: Row(children: [
        tab(Icons.chat_bubble_outline, 'Chat', null, active: true),
        if (widget.onAudioCall != null) tab(Icons.call_outlined, 'Audio Call', () => _call(false)),
        if (widget.onVideoCall != null) tab(Icons.videocam_outlined, 'Video Call', () => _call(true)),
        if (widget.onOpenProfile != null) tab(Icons.person_outline, 'Profile', () => widget.onOpenProfile!(context, widget.peer)),
      ]),
    );
  }

  Widget _sessionBar() {
    if (_session == null) {
      if (!_isUser) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: const Color(0xFFFFF7EC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF7E1C4))),
        child: Column(children: [
          Row(children: [
            Icon(Icons.lock_outline, size: 17, color: AppColors.orangeDark),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('Your chat is private and secure. Charges are applicable per minute.'), style: const TextStyle(fontSize: 12, color: AppColors.ink))),
          ]),
          if (_canRecharge && Session.instance?.config.freeMode != true) _rechargeRow(),
        ]),
      );
    }
    final free = _session!['billing_mode'] == 'free';
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(color: const Color(0xFFFFF0F0), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFAD4D4))),
      child: Column(children: [
        Row(children: [
        const Icon(Icons.circle, color: AppColors.online, size: 10),
        const SizedBox(width: 6),
        Expanded(
          child: Text(free ? tr('Free consultation active') : tr('Chat Consultation Active'),
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.green, fontSize: 12.5)),
        ),
        Column(children: [
          Text(_sessionClock, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.danger, fontFeatures: [FontFeature.tabularFigures()])),
          if (!free && _rate > 0) Text('${tr('Charges')}: ${money2(_rate)}/min', style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
        ]),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _endChat,
          icon: const Icon(Icons.call_end, size: 16),
          label: Text(tr('End Chat'), style: const TextStyle(fontSize: 12.5)),
        ),
        ]),
        if (_isUser && !free && _rate > 0) _costRow(),
        // Paid from the wallet: keep "Recharge" one tap away so the chat is not cut off.
        if (_canRecharge && _session!['billing_mode'] == 'wallet') _rechargeRow(),
      ]),
    );
  }

  int get _elapsedSeconds {
    final started = asDate(_session?['started_at']);
    return started == null ? 0 : DateTime.now().add(_serverOffset).difference(started).inSeconds.clamp(0, 999999);
  }

  /// "Spent so far ₹40 · about 3 min left" — the wallet is charged per started minute when the chat ends.
  Widget _costRow() {
    final s = _elapsedSeconds;
    final spent = (s / 60).ceil().clamp(1, 99999) * _rate;
    final limit = _session?['limit_seconds'];
    final left = limit == null ? null : (asInt(limit) - s).clamp(0, 999999);
    final low = left != null && left <= 120;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Icon(low ? Icons.warning_amber_rounded : Icons.receipt_long_outlined, size: 15, color: low ? AppColors.danger : AppColors.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _session!['billing_mode'] == 'wallet'
                ? (left == null
                    ? tr('Spent so far {a}', {'a': money2(spent)})
                    : tr('Spent so far {a} · about {m} min left', {'a': money2(spent), 'm': '${(left / 60).ceil()}'}))
                : (left == null ? '' : tr('About {m} free min left', {'m': '${(left / 60).ceil()}'})),
            style: TextStyle(fontSize: 11.5, color: low ? AppColors.danger : AppColors.muted, fontWeight: low ? FontWeight.w700 : FontWeight.w400),
          ),
        ),
      ]),
    );
  }

  /// Summary after a chat: duration, rate, amount taken from the wallet and the new balance.
  Future<void> _showBill(Map<String, dynamic> b) async {
    if (b['billing_mode'] == 'free' || asInt(b['duration_seconds']) == 0) return;
    final wallet = b['billing_mode'] == 'wallet';
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(b['ended_by']?.toString() == 'balance' ? 'Chat ended – balance used up' : 'Chat summary')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          KeyValueRow(label: 'Duration', value: '${asInt(b['minutes'])} ${tr('min')}'),
          if (wallet) KeyValueRow(label: 'Rate', value: '${money2(asDouble(b['rate_per_min']))}/min'),
          if (wallet) KeyValueRow(label: 'Deducted from wallet', value: '− ${money2(asDouble(b['amount']))}', valueColor: AppColors.danger, bold: true),
          if (!wallet) KeyValueRow(label: 'Paid with', value: tr(b['billing_mode'] == 'trial' ? 'Free trial minutes' : 'Package minutes')),
          KeyValueRow(label: 'Wallet balance', value: money2(asDouble(b['wallet_balance']))),
        ]),
        actions: [
          if (_canRecharge && wallet)
            TextButton(
                onPressed: () {
                  Navigator.pop(c);
                  widget.onPaymentRequired?.call(context);
                },
                child: Text(tr('Recharge'))),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('OK'))),
        ],
      ),
    );
  }

  /// User app only (it passes onPaymentRequired → Top Up Wallet).
  bool get _canRecharge => _isUser && widget.onPaymentRequired != null;

  Widget _rechargeRow() => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          const Icon(Icons.account_balance_wallet_outlined, size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text(tr('Recharge your wallet to keep chatting without a break.'), style: const TextStyle(fontSize: 11.5, color: AppColors.muted))),
          SizedBox(
            height: 30,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 12), shape: const StadiumBorder()),
              onPressed: () => widget.onPaymentRequired?.call(context),
              child: Text(tr('Recharge'), style: const TextStyle(fontSize: 12)),
            ),
          ),
        ]),
      );

  Widget _tools() {
    Widget tool(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
              child: Column(children: [
                Icon(icon, color: color, size: 26),
                const SizedBox(height: 6),
                Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        );
    return Container(
      color: AppColors.bg,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(children: [
        Row(children: [
          if (_isUser) tool(Icons.auto_awesome, 'Share Birth Details', AppColors.blue, _shareBirthDetails),
          tool(Icons.image_outlined, 'Send Image', AppColors.green, () => _sendImage(ImageSource.gallery)),
          tool(Icons.photo_camera_outlined, 'Camera', AppColors.danger, () => _sendImage(ImageSource.camera)),
          if (!_isUser) tool(Icons.videocam_outlined, 'Video', AppColors.violet, _sendVideo),
        ]),
        if (_isUser)
          Row(children: [
            tool(Icons.videocam_outlined, 'Video', AppColors.violet, _sendVideo),
            if (_me.config.giftsEnabled) tool(Icons.card_giftcard, 'Send Gift', AppColors.goldDeep, _sendGift),
            tool(Icons.help_outline, 'Quick Questions', AppColors.orange, _pickQuestion),
          ]),
      ]),
    );
  }

  void _pickQuestion() {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Quick Questions'), style: AppText.display(size: 19)),
          const SizedBox(height: 8),
          for (final q in _questions)
            ListTile(
              leading: Icon(Icons.chat_bubble_outline, color: AppColors.orange),
              title: Text(tr(q)),
              onTap: () {
                Navigator.pop(c);
                _send(tr(q));
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.peer['name']?.toString() ?? '';
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        Column(children: [
          _header(),
          _actionsRow(),
          _sessionBar(),
          Expanded(
            child: _loading
                ? const SkeletonList()
                : _messages.isEmpty
                    ? EmptyView(
                        icon: Icons.forum_outlined,
                        title: tr('Say hello 👋'),
                        subtitle: _isUser ? tr('Share your question and birth details. {name} will reply here.', {'name': name}) : tr('No messages yet.'),
                      )
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        itemCount: _messages.length + (_peerTyping ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (_peerTyping && i == 0) return const _TypingBubble();
                          final idx = _messages.length - 1 - (i - (_peerTyping ? 1 : 0));
                          final m = _messages[idx];
                          final prev = idx > 0 ? _messages[idx - 1] : null;
                          final newDay = prev == null || !DateUtils.isSameDay(prev.createdAt, m.createdAt);
                          return Column(children: [
                            if (newDay) _DayChip(m.createdAt),
                            _Bubble(
                                message: m,
                                mine: m.sender == _myRole,
                                read: m.id > 0 && m.id <= _peerLastRead,
                                peerPhoto: widget.peer['photo']?.toString(),
                                peerName: name,
                                onLongPress: () => _messageActions(m)),
                          ]);
                        },
                      ),
          ),
          if (_isUser)
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                scrollDirection: Axis.horizontal,
                itemCount: _quick.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ActionChip(
                  avatar: Icon(_quick[i][1] as IconData, size: 16, color: AppColors.orange),
                  label: Text(tr(_quick[i][0] as String), style: const TextStyle(fontSize: 12)),
                  onPressed: () => _send(tr(_quick[i][2] as String)),
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 8),
              color: Colors.white,
              child: Row(children: [
                IconButton(
                  onPressed: () => setState(() => _showTools = !_showTools),
                  icon: Icon(_showTools ? Icons.close : Icons.attach_file, color: AppColors.muted),
                ),
                Expanded(
                  child: TextField(
                    controller: _input,
                    onChanged: _onTyping,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: tr('Type your message…'),
                      fillColor: AppColors.bg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(14)),
                  child: IconButton(onPressed: () => _send(), icon: const Icon(Icons.send_rounded, color: Colors.white)),
                ),
              ]),
            ),
          ),
          if (_showTools) _tools(),
        ]),
        Positioned.fill(child: GiftOverlay(controller: _gifts)),
      ]),
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime date;

  const _DayChip(this.date);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final label = DateUtils.isSameDay(date, now)
        ? tr('Today')
        : DateUtils.isSameDay(date, now.subtract(const Duration(days: 1)))
            ? tr('Yesterday')
            : DateFormat('d MMM yyyy').format(date);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFF1EDF7), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine;
  final bool read;
  final String? peerPhoto;
  final String peerName;
  final VoidCallback? onLongPress;

  const _Bubble({required this.message, required this.mine, required this.read, this.peerPhoto, this.peerName = '', this.onLongPress});

  @override
  Widget build(BuildContext context) {
    if (message.sender == 'system') {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(20)),
          child: Text('${message.body} • ${DateFormat('h:mm a').format(message.createdAt)}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
        ),
      );
    }
    final isImage = message.body.startsWith('[image]');
    final isVideo = message.body.startsWith('[video]');
    final isGift = message.body.startsWith('[gift]');
    Map<String, dynamic> gift = const {};
    if (isGift) {
      try {
        gift = asMap(jsonDecode(message.body.substring(6)));
      } catch (_) {}
    }
    final media = isImage || isVideo || isGift;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: media ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(13, 9, 11, 6),
      decoration: BoxDecoration(
        color: mine ? const Color(0xFFFFEEDC) : Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(mine ? 16 : 4),
          bottomRight: Radius.circular(mine ? 4 : 16),
        ),
        border: Border.all(color: mine ? const Color(0xFFF8DDBF) : AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        if (isImage)
          GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(backgroundColor: Colors.transparent, child: InteractiveViewer(child: NetImage(message.body.substring(7), fit: BoxFit.contain))),
            ),
            child: NetImage(message.body.substring(7), width: 220, height: 220, radius: 12, placeholderIcon: Icons.image_outlined),
          )
        else if (isVideo)
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(imageUrl(message.body.substring(7))), mode: LaunchMode.externalApplication),
            child: Container(
              width: 220,
              height: 140,
              decoration: BoxDecoration(gradient: AppColors.nightGradient, borderRadius: BorderRadius.circular(12)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withAlpha(40), shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
                ),
                const SizedBox(height: 8),
                Text(tr('Video · tap to play'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5)),
              ]),
            ),
          )
        else if (isGift)
          GiftMessageCard(gift: gift, mine: mine)
        else
          SelectableText(message.body, style: const TextStyle(color: AppColors.ink, fontSize: 14.5, height: 1.4)),
        const SizedBox(height: 2),
        Padding(
          padding: media ? const EdgeInsets.fromLTRB(0, 2, 6, 2) : EdgeInsets.zero,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(DateFormat('h:mm a').format(message.createdAt), style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
            if (mine) ...[
              const SizedBox(width: 4),
              Icon(message.pending ? Icons.schedule : (read ? Icons.done_all : Icons.done), size: 14, color: read ? AppColors.info : AppColors.muted),
            ],
          ]),
        ),
      ]),
    );
    final pressable = GestureDetector(onLongPress: onLongPress, child: bubble);
    if (mine) return Align(alignment: Alignment.centerRight, child: pressable);
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 4, right: 6), child: Avatar(photo: peerPhoto, name: peerName, size: 32)),
        pressable,
      ]),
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
        margin: const EdgeInsets.only(left: 38, top: 4, bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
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
