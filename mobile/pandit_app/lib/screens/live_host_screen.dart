import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Choose title + community, then broadcast.
class GoLiveScreen extends StatefulWidget {
  const GoLiveScreen({super.key});

  @override
  State<GoLiveScreen> createState() => _GoLiveScreenState();
}

class _GoLiveScreenState extends State<GoLiveScreen> {
  final _title = TextEditingController(text: tr('Live Satsang'));
  List<Map<String, dynamic>> _communities = [];
  int? _communityId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.get('/app/pandit/communities').then((r) {
      if (!mounted) return;
      setState(() {
        _communities = asMapList(asMap(r)['items']);
        if (_communities.isNotEmpty) _communityId = asInt(_communities.first['id']);
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final perms = await [Permission.camera, Permission.microphone].request();
    if (perms.values.any((p) => !p.isGranted)) {
      if (mounted) showSnack(context, tr('Camera and microphone permission is needed to go live'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/pandit/live', {'title': _title.text.trim(), 'community_id': _communityId}));
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LiveHostScreen(session: r)));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Go Live'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          height: 160,
          decoration: BoxDecoration(gradient: AppColors.sunsetGradient, borderRadius: BorderRadius.circular(22)),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.live_tv, color: Colors.white, size: 54),
            const SizedBox(height: 8),
            Text(tr('Start a live satsang'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(tr('Your followers & community members can watch and chat'), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ]),
        ),
        const SizedBox(height: 20),
        TextField(controller: _title, decoration: InputDecoration(labelText: tr('Title'), prefixIcon: const Icon(Icons.title))),
        if (_communities.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(tr('Show in community'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _communities
                .map((c) => ChoiceChip(
                      label: Text(c['name']?.toString() ?? ''),
                      selected: _communityId == asInt(c['id']),
                      onSelected: (_) => setState(() => _communityId = asInt(c['id'])),
                    ))
                .toList(),
          ),
        ],
        const SizedBox(height: 26),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.live),
          onPressed: _busy ? null : _start,
          icon: const Icon(Icons.videocam),
          label: Text(_busy ? tr('Starting…') : tr('Go Live Now')),
        ),
      ]),
    );
  }
}

/// Broadcasting screen: camera preview, live comments, viewer count, end button.
class LiveHostScreen extends StatefulWidget {
  final Map<String, dynamic> session;

  const LiveHostScreen({super.key, required this.session});

  @override
  State<LiveHostScreen> createState() => _LiveHostScreenState();
}

class _LiveHostScreenState extends State<LiveHostScreen> {
  RtcEngine? _engine;
  bool _joined = false;
  bool _muted = false;
  bool _ending = false;
  int _viewers = 0;
  int _likes = 0;
  double _giftsTotal = 0;
  bool _commentsOn = true;
  String? _error;
  final _gifts = GiftOverlayController();
  final _reactions = ReactionController();

  void _onStats(LiveStats s) {
    if (!mounted) return;
    if (s.viewers != _viewers || s.likes != _likes || s.giftsTotal != _giftsTotal || s.commentsEnabled != _commentsOn) {
      setState(() {
        _viewers = s.viewers;
        _likes = s.likes;
        _giftsTotal = s.giftsTotal;
        _commentsOn = s.commentsEnabled;
      });
    }
  }

  Future<void> _toggleComments() async {
    final on = !_commentsOn;
    setState(() => _commentsOn = on);
    try {
      await Api.post('/app/live/$_id/moderate', {'action': on ? 'comments_on' : 'comments_off'});
      if (mounted) showSnack(context, tr(on ? 'Comments are on' : 'Comments are off for viewers'));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _commentsOn = !on);
      showSnack(context, e.message, error: true);
    }
  }

  int get _id => asInt(widget.session['id']);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final a = asMap(widget.session['agora']);
    try {
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(RtcEngineContext(appId: a['app_id'].toString(), channelProfile: ChannelProfileType.channelProfileLiveBroadcasting));
      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection c, int elapsed) {
          if (mounted) setState(() => _joined = true);
        },
        onError: (ErrorCodeType err, String msg) => debugPrint('Agora: $err $msg'),
      ));
      await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      await engine.enableVideo();
      await engine.startPreview();
      await engine.joinChannel(
        token: (a['token'] ?? '').toString(),
        channelId: a['channel'].toString(),
        uid: asInt(a['uid']),
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
        ),
      );
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start live: $e');
    }
  }

  Future<void> _end() async {
    if (_ending) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('End live?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Continue'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('End live'), style: const TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    _ending = true;
    try {
      await Api.post('/app/pandit/live/$_id/end');
    } catch (_) {}
    await _leave();
    if (mounted) {
      showSnack(context, tr('Live ended 🙏'));
      Navigator.pop(context);
    }
  }

  Future<void> _leave() async {
    final e = _engine;
    _engine = null;
    if (e == null) return;
    try {
      await e.leaveChannel();
      await e.release();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (!_ending) Api.post('/app/pandit/live/$_id/end').catchError((_) => null);
    _leave();
    _gifts.dispose();
    _reactions.dispose();
    super.dispose();
  }

  Widget _pill(IconData icon, Color color, String text) => Container(
        margin: const EdgeInsets.only(left: 4),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: Colors.black.withAlpha(110), borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final engine = _engine;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(
            child: engine != null && _joined
                ? AgoraVideoView(controller: VideoViewController(rtcEngine: engine, canvas: const VideoCanvas(uid: 0)))
                : Container(
                    decoration: BoxDecoration(gradient: AppColors.sunsetGradient),
                    alignment: Alignment.center,
                    child: Text(_error ?? tr('Starting camera…'), style: const TextStyle(color: Colors.white)),
                  ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 8, 20),
              decoration:
                  const BoxDecoration(gradient: LinearGradient(colors: [Colors.black54, Colors.transparent], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
              child: Row(children: [
                LiveBadge(viewers: _viewers),
                const SizedBox(width: 6),
                _pill(Icons.favorite, AppColors.danger, compactCount(_likes)),
                if (_giftsTotal > 0) _pill(Icons.card_giftcard, AppColors.gold, formatMoney(_giftsTotal)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(widget.session['title']?.toString() ?? '',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  onPressed: () {
                    setState(() => _muted = !_muted);
                    _engine?.muteLocalAudioStream(_muted);
                  },
                  icon: Icon(_muted ? Icons.mic_off : Icons.mic, color: Colors.white),
                ),
                IconButton(onPressed: () => _engine?.switchCamera(), icon: const Icon(Icons.cameraswitch, color: Colors.white)),
                IconButton(
                  tooltip: tr(_commentsOn ? 'Turn comments off' : 'Turn comments on'),
                  onPressed: _toggleComments,
                  icon: Icon(_commentsOn ? Icons.comment_outlined : Icons.comments_disabled_outlined, color: Colors.white),
                ),
                TextButton(
                  style: TextButton.styleFrom(backgroundColor: AppColors.live, foregroundColor: Colors.white),
                  onPressed: _end,
                  child: Text(tr('END')),
                ),
              ]),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: MediaQuery.of(context).size.height * .42,
            child: Container(
              decoration:
                  const BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Colors.black87], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
              child: LiveChatPanel(
                sessionId: _id,
                overlay: true,
                isHost: true,
                onStats: _onStats,
                onReaction: _reactions.add,
                onGift: (c) => _gifts.play(GiftItem.fromJson({...c.gift, 'id': 0}), c.name),
              ),
            ),
          ),
          Positioned(right: 4, bottom: MediaQuery.of(context).size.height * .42 - 30, height: 260, child: FloatingReactions(controller: _reactions)),
          Positioned.fill(child: GiftOverlay(controller: _gifts)),
        ]),
      ),
    );
  }
}
