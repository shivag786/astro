import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../actions.dart';
import '../state.dart';
import '../widgets/seva_widgets.dart';
import '../widgets/youtube_view.dart';

class LiveListScreen extends StatefulWidget {
  const LiveListScreen({super.key});

  @override
  State<LiveListScreen> createState() => _LiveListScreenState();
}

class _LiveListScreenState extends State<LiveListScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/live'));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Live Darshan & Satsang'))),
      body: AsyncBody(
        loading: _items == null,
        error: _items == null ? _error : null,
        onRetry: _load,
        builder: () => RefreshIndicator(
          onRefresh: _load,
          child: _items!.isEmpty
              ? ListView(children: [
                  SizedBox(height: 420, child: EmptyView(icon: Icons.live_tv, title: tr('Nothing live right now'), subtitle: tr('Check back during aarti time 🙏')))
                ])
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items!.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => LiveCard(item: _items![i], height: 200),
                ),
        ),
      ),
    );
  }
}

/// Big thumbnail card with LIVE badge.
class LiveCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final double? width;
  final double height;

  const LiveCard({super.key, required this.item, this.width, this.height = 160});

  @override
  Widget build(BuildContext context) {
    final host = asMap(item['host']);
    return GestureDetector(
      onTap: () => openLive(context, item),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(fit: StackFit.expand, children: [
          NetImage(item['thumbnail']?.toString(), radius: 18),
          Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: AppColors.darkFade)),
          Positioned(left: 10, top: 10, child: LiveBadge(viewers: item['viewers'] == null ? null : asInt(item['viewers']))),
          const Center(child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 46)),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Row(children: [
              Avatar(photo: host['photo']?.toString(), name: host['name']?.toString() ?? '', size: 30),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(item['title']?.toString() ?? '',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  Text(host['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Compact row card (used inside temple / pandit pages).
class LiveCardInline extends StatelessWidget {
  final Map<String, dynamic> item;

  const LiveCardInline({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(10),
      child: InkWell(
        onTap: () => openLive(context, item),
        child: Row(children: [
          Stack(children: [
            NetImage(item['thumbnail']?.toString(), width: 96, height: 64, radius: 10),
            const Positioned(left: 4, top: 4, child: LiveBadge()),
          ]),
          const SizedBox(width: 12),
          Expanded(child: Text(item['title']?.toString() ?? '', maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w700))),
          const Icon(Icons.play_circle_fill, color: AppColors.live, size: 34),
        ]),
      ),
    );
  }
}

/// Watches a live darshan (YouTube) or live satsang (YouTube or in-app Agora broadcast).
class LiveScreen extends StatefulWidget {
  final Map<String, dynamic> item;

  const LiveScreen({super.key, required this.item});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  Map<String, dynamic>? _s;
  String? _error;
  int _viewers = 0;
  int _likes = 0;
  bool _ended = false;
  bool _showDonors = false;
  bool _allowPop = false;
  final _gifts = GiftOverlayController();
  final _reactions = ReactionController();

  bool get _isTemple => widget.item['kind'] == 'temple';
  bool get _canGift => _s?['can_gift'] == true && !_ended;
  List<String> get _reactionList => _isTemple ? const [] : asStrings(_s?['reactions']);

  @override
  void dispose() {
    _gifts.dispose();
    _reactions.dispose();
    super.dispose();
  }

  Future<void> _sendGift() async {
    if (!await requireLogin(context) || !mounted) return;
    final s = _s!;
    final host = asMap(s['host']);
    final g = await showGiftPicker(context, toName: host['name']?.toString() ?? tr('the host'), send: (g) async {
      final r = asMap(await Api.post('/app/live/${s['id']}/gift', {'gift_id': g.id}));
      final bal = asDouble(r['balance']);
      AppState.instance.setWallet(bal);
      return bal;
    });
    if (g != null && mounted) _gifts.play(g, tr('You'));
  }

  void _onStats(LiveStats st) {
    if (!mounted) return;
    if (st.viewers != _viewers || st.likes != _likes) {
      setState(() {
        _viewers = st.viewers;
        _likes = st.likes;
      });
    }
  }

  void _onGift(LiveComment c) => _gifts.play(GiftItem.fromJson({...c.gift, 'id': 0}), c.name);

  Widget get _giftButton => Pressable(
        child: Material(
          shape: const CircleBorder(),
          color: Colors.transparent,
          child: Ink(
            decoration:
                BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient, boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(110), blurRadius: 12)]),
            child: IconButton(onPressed: _sendGift, tooltip: tr('Send a gift'), icon: const Icon(Icons.card_giftcard, color: Colors.white)),
          ),
        ),
      );

  Widget _likesPill({bool dark = true}) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: _likes <= 0
            ? const SizedBox.shrink()
            : Container(
                key: ValueKey(_likes),
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: dark ? Colors.black.withAlpha(110) : AppColors.soft, borderRadius: BorderRadius.circular(6)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.favorite, size: 12, color: AppColors.danger),
                  const SizedBox(width: 3),
                  Text(compactCount(_likes), style: TextStyle(color: dark ? Colors.white : AppColors.ink, fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ),
      );

  @override
  void initState() {
    super.initState();
    if (_isTemple) {
      _s = widget.item;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/live/${widget.item['id']}'));
      if (mounted) {
        setState(() {
          _s = r;
          _viewers = asInt(r['viewers']);
          _likes = asInt(r['likes']);
          _ended = r['status'] == 'ended';
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _donate() async {
    if (!await requireLogin(context) || !mounted) return;
    final s = _s!;
    final amount = await showDialog<int>(context: context, builder: (_) => const _QuickDonateDialog());
    if (amount == null || !mounted) return;
    try {
      final body = <String, dynamic>{'amount': amount, 'payment_method': AppState.instance.wallet >= amount ? 'wallet' : 'online'};
      if (_isTemple) {
        body['temple_id'] = s['id'];
      } else {
        body['live_session_id'] = s['id'];
      }
      final r = asMap(await Api.post('/app/donations', body));
      if (!mounted) return;
      final status = await finishPayment(context, r);
      if (mounted && (status == 'wallet' || status == 'success')) showSnack(context, tr('Thank you for your seva 🙏 Your receipt is in My donations.'));
      if (!_isTemple) _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  /// Leaving an astrologer's live asks first (AstroTalk style): other live sessions, Leave / Follow & Leave.
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _allowPop || _isTemple || _ended || asMap(_s?['host'])['type'] != 'astrologer',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave();
        },
        child: _content(context),
      );

  /// One-to-one call with the live astrologer (same checks and billing as any audio call).
  Future<void> _privateCall(int astrologerId) async {
    if (!await requireLogin(context) || !mounted) return;
    try {
      final a = Astrologer.fromJson(asMap(await Api.get('/app/astrologers/$astrologerId')));
      if (mounted) startCall(context, a);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _confirmLeave() async {
    final s = _s;
    if (s == null) return;
    final host = asMap(s['host']);
    final r = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LeaveLiveSheet(sessionId: asInt(s['id']), hostId: asInt(host['id'])),
    );
    if (r == null || !mounted) return; // stayed
    if (r['action'] == 'open') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LiveScreen(item: asMap(r['item']))));
      return;
    }
    if (r['action'] == 'follow') {
      try {
        await Api.post('/app/follow', {'type': 'astrologer', 'id': asInt(host['id'])});
        if (mounted) showSnack(context, tr('You are now following {name}', {'name': host['name'] ?? ''}));
      } on ApiException catch (e) {
        if (mounted) showSnack(context, e.message, error: true);
      }
    }
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Widget _content(BuildContext context) {
    final s = _s;
    if (s == null) {
      return Scaffold(appBar: AppBar(), body: AsyncBody(loading: _error == null, error: _error, onRetry: _load, builder: () => const SizedBox()));
    }
    if (s['source'] == 'agora' && !_ended) return _agoraView(s);

    final youtubeId = s['youtube_id']?.toString();
    final host = asMap(s['host']);
    final donors = asMapList(s['top_donors']);
    return Scaffold(
      appBar: AppBar(title: Text(s['title']?.toString() ?? tr('Live'), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Stack(children: [
        Column(children: [
          if (youtubeId != null && !_ended)
            YoutubeView(videoId: youtubeId)
          else
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(gradient: AppColors.sunsetGradient),
                alignment: Alignment.center,
                child: Text(_ended ? tr('This live session has ended 🙏') : tr('Stream not available'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Avatar(photo: host['photo']?.toString(), name: host['name']?.toString() ?? '', size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['title']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(host['name']?.toString() ?? '', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ]),
              ),
              if (!_isTemple && !_ended) LiveBadge(viewers: _viewers),
              if (!_isTemple && !_ended) _likesPill(dark: false),
            ]),
          ),
          if (_isTemple)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text(s['description']?.toString() ?? tr('Live Darshan'), style: const TextStyle(color: AppColors.muted)),
                  const Spacer(),
                  ElevatedButton.icon(onPressed: _donate, icon: const Icon(Icons.volunteer_activism), label: Text(tr('Offer Donation'))),
                ]),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                ChoiceChip(label: Text(tr('Live Chat')), selected: !_showDonors, onSelected: (_) => setState(() => _showDonors = false)),
                const SizedBox(width: 8),
                ChoiceChip(
                    label: Text(tr('Top Donors')),
                    selected: _showDonors,
                    onSelected: (_) {
                      setState(() => _showDonors = true);
                      _load();
                    }),
              ]),
            ),
            Expanded(
              child: _showDonors
                  ? (donors.isEmpty
                      ? EmptyView(icon: Icons.volunteer_activism, title: tr('Be the first to offer seva 🙏'))
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: donors
                              .asMap()
                              .entries
                              .map((e) => ListTile(
                                    leading: CircleAvatar(
                                        backgroundColor: AppColors.soft,
                                        child: Text('${e.key + 1}', style: TextStyle(color: AppColors.saffronDark, fontWeight: FontWeight.w800))),
                                    title: Text(e.value['name']?.toString() ?? ''),
                                    trailing: Text(formatMoney(asDouble(e.value['amount'])), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.green)),
                                  ))
                              .toList(),
                        ))
                  : LiveChatPanel(
                      sessionId: asInt(s['id']),
                      reactions: _reactionList,
                      onReaction: _reactions.add,
                      onGift: _onGift,
                      onStats: _onStats,
                      leadingAction: _canGift ? _giftButton : null,
                      onEnded: () {
                        if (mounted) setState(() => _ended = true);
                      },
                      trailingAction: _ended
                          ? null
                          : Material(
                              color: AppColors.green,
                              shape: const CircleBorder(),
                              child: IconButton(onPressed: _donate, icon: const Icon(Icons.currency_rupee, color: Colors.white), tooltip: tr('Donate')),
                            ),
                    ),
            ),
          ],
        ]),
        Positioned(right: 4, bottom: 70, height: 280, child: FloatingReactions(controller: _reactions)),
        Positioned.fill(child: GiftOverlay(controller: _gifts)),
      ]),
    );
  }

  Widget _agoraView(Map<String, dynamic> s) {
    final host = asMap(s['host']);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: _AgoraAudience(session: s)),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top + 6, 12, 20),
            decoration:
                const BoxDecoration(gradient: LinearGradient(colors: [Colors.black54, Colors.transparent], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
            child: Row(children: [
              IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
              Avatar(photo: host['photo']?.toString(), name: host['name']?.toString() ?? '', size: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['title']?.toString() ?? '',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  Text(host['name']?.toString() ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
              LiveBadge(viewers: _viewers),
              _likesPill(),
            ]),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: MediaQuery.of(context).size.height * .45,
          child: Container(
            decoration:
                const BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Colors.black87], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
            child: LiveChatPanel(
              sessionId: asInt(s['id']),
              overlay: true,
              reactions: _reactionList,
              onReaction: _reactions.add,
              onGift: _onGift,
              onStats: _onStats,
              leadingAction: _canGift ? _giftButton : null,
              onEnded: () {
                if (mounted) setState(() => _ended = true);
              },
              trailingAction: Material(
                color: AppColors.green,
                shape: const CircleBorder(),
                child: IconButton(onPressed: _donate, icon: const Icon(Icons.currency_rupee, color: Colors.white), tooltip: tr('Donate')),
              ),
            ),
          ),
        ),
        if (asMap(s['host'])['type'] == 'astrologer' && !_ended)
          Positioned(
            left: 12,
            bottom: MediaQuery.of(context).size.height * .45 + 6,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: const StadiumBorder(),
              ),
              onPressed: () => _privateCall(asInt(asMap(s['host'])['id'])),
              icon: const Icon(Icons.call, size: 17),
              label: Text(tr('Private Call'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        Positioned(right: 4, bottom: MediaQuery.of(context).size.height * .45 - 20, height: 260, child: FloatingReactions(controller: _reactions)),
        Positioned.fill(child: GiftOverlay(controller: _gifts)),
      ]),
    );
  }
}

/// Plays the pandit's broadcast (audience role).
class _AgoraAudience extends StatefulWidget {
  final Map<String, dynamic> session;

  const _AgoraAudience({required this.session});

  @override
  State<_AgoraAudience> createState() => _AgoraAudienceState();
}

class _AgoraAudienceState extends State<_AgoraAudience> {
  RtcEngine? _engine;
  int? _hostUid;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final a = asMap(widget.session['agora']);
    if ((a['app_id'] ?? '').toString().isEmpty) {
      setState(() => _error = 'Live streaming is not configured.');
      return;
    }
    try {
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(RtcEngineContext(appId: a['app_id'].toString(), channelProfile: ChannelProfileType.channelProfileLiveBroadcasting));
      engine.registerEventHandler(RtcEngineEventHandler(
        onUserJoined: (RtcConnection c, int uid, int elapsed) {
          if (mounted) setState(() => _hostUid = uid);
        },
        onUserOffline: (RtcConnection c, int uid, UserOfflineReasonType reason) {
          if (mounted && uid == _hostUid) setState(() => _hostUid = null);
        },
      ));
      await engine.enableVideo();
      await engine.joinChannel(
        token: (a['token'] ?? '').toString(),
        channelId: a['channel'].toString(),
        uid: asInt(a['uid']),
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleAudience,
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
          audienceLatencyLevel: AudienceLatencyLevelType.audienceLatencyLevelLowLatency,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not join live: $e');
    }
  }

  @override
  void dispose() {
    final e = _engine;
    _engine = null;
    if (e != null) {
      e.leaveChannel().then((_) => e.release()).catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine;
    if (engine != null && _hostUid != null) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: engine,
          canvas: VideoCanvas(uid: _hostUid),
          connection: RtcConnection(channelId: asMap(widget.session['agora'])['channel'].toString()),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(gradient: AppColors.sunsetGradient),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_error == null) const CircularProgressIndicator(color: Colors.white),
        const SizedBox(height: 14),
        Text(_error ?? tr('Connecting to live…'), style: const TextStyle(color: Colors.white)),
      ]),
    );
  }
}

class _QuickDonateDialog extends StatefulWidget {
  const _QuickDonateDialog();

  @override
  State<_QuickDonateDialog> createState() => _QuickDonateDialogState();
}

class _QuickDonateDialogState extends State<_QuickDonateDialog> {
  int? _amount = 101;
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const amounts = [51, 101, 501, 1001];
    return AlertDialog(
      title: Text(tr('Offer Seva 🙏')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: amounts
              .map((a) => ChoiceChip(
                    label: Text('₹$a'),
                    selected: _amount == a && _custom.text.isEmpty,
                    onSelected: (_) => setState(() {
                      _amount = a;
                      _custom.clear();
                    }),
                  ))
              .toList(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _custom,
          keyboardType: TextInputType.number,
          onChanged: (v) => setState(() => _amount = int.tryParse(v)),
          decoration: InputDecoration(prefixText: tr('₹ '), hintText: tr('Custom amount')),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        TextButton(onPressed: (_amount ?? 0) > 0 ? () => Navigator.pop(context, _amount) : null, child: Text(tr('Donate'))),
      ],
    );
  }
}

/// Shown when leaving an astrologer's live: other astrologers live now (tap to switch),
/// "Leave" and "Follow & Leave" (only when not following yet).
/// Pops {action: 'leave'} / {action: 'follow'} / {action: 'open', item}; null = stay.
class LeaveLiveSheet extends StatefulWidget {
  final int sessionId;
  final int hostId;

  const LeaveLiveSheet({super.key, required this.sessionId, required this.hostId});

  @override
  State<LeaveLiveSheet> createState() => _LeaveLiveSheetState();
}

class _LeaveLiveSheetState extends State<LeaveLiveSheet> {
  List<Map<String, dynamic>>? _others;
  bool _following = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/live'));
      final others = asMapList(r['items'])
          .where((x) => asMap(x['host'])['type'] == 'astrologer' && x['kind'] != 'temple' && asInt(x['id']) != widget.sessionId)
          .toList();
      if (mounted) setState(() => _others = others);
    } on ApiException {
      if (mounted) setState(() => _others = const []);
    }
    if (!Session.instance!.loggedIn) return;
    try {
      final a = asMap(await Api.get('/app/astrologers/${widget.hostId}'));
      if (mounted) setState(() => _following = a['is_following'] == true);
    } on ApiException {
      // Unknown: keep offering "Follow & Leave".
    }
  }

  @override
  Widget build(BuildContext context) {
    final others = _others;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Check other live sessions'), style: AppText.display(size: 19)),
          const SizedBox(height: 12),
          if (others == null)
            const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())
          else if (others.isEmpty)
            Padding(padding: const EdgeInsets.all(16), child: Text(tr('No other astrologer is live right now.'), style: const TextStyle(color: AppColors.muted)))
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .4),
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 90, mainAxisSpacing: 10, crossAxisSpacing: 8, childAspectRatio: .72),
                itemCount: others.length,
                itemBuilder: (_, i) {
                  final h = asMap(others[i]['host']);
                  return GestureDetector(
                    onTap: () => Navigator.pop(context, {'action': 'open', 'item': others[i]}),
                    child: Column(children: [
                      Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.danger, width: 2)),
                          child: Avatar(photo: h['photo']?.toString(), name: h['name']?.toString() ?? '', size: 62),
                        ),
                        Positioned(
                          bottom: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(6)),
                            child: Text(tr('LIVE'), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      Text(h['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    ]),
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
                onPressed: () => Navigator.pop(context, {'action': 'leave'}),
                child: Text(tr('Leave')),
              ),
            ),
            if (!_following) ...[
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
                  onPressed: () async {
                    if (!await requireLogin(context) || !context.mounted) return;
                    Navigator.pop(context, {'action': 'follow'});
                  },
                  child: Text(tr('Follow & Leave')),
                ),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}
