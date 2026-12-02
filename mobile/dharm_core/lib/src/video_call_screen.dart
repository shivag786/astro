import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';
import 'rating_dialog.dart';

/// Live 1-to-1 consultation call (Agora), audio or video. Used by both user and astrologer.
/// The class keeps its old name; `call['type'] == 'audio'` switches to the audio-only layout.
class VideoCallScreen extends StatefulWidget {
  final Map<String, dynamic> call; // API payload: id, type, channel, agora {app_id, token, uid}, max_seconds, rate_per_min, wallet_balance
  final String peerName;
  final String? peerPhoto;
  final Map<String, dynamic>? peerInfo;

  /// User app: opens "Top Up Wallet" when the balance runs low.
  final void Function(BuildContext context)? onAddMoney;

  const VideoCallScreen({super.key, required this.call, required this.peerName, this.peerPhoto, this.peerInfo, this.onAddMoney});

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  RtcEngine? _engine;
  int? _remoteUid;
  bool _joined = false;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speaker = true;
  bool _ending = false;
  bool _ended = false;
  bool _lowBalanceShown = false;
  String? _error;
  int _seconds = 0;
  int _finalSeconds = 0;
  Timer? _clock;
  Timer? _statusTimer;

  int get _callId => widget.call['id'] as int;
  String get _channel => widget.call['channel'].toString();
  int get _maxSeconds => (widget.call['max_seconds'] ?? 3600) as int;
  bool get _audio => widget.call['type'] == 'audio';
  bool get _isUser => context.read<Session>().role == 'user';
  double get _rate => asDouble(widget.call['rate_per_min']);
  bool get _billed => widget.call['billing_mode'] == 'wallet' && _rate > 0;
  double get _usage => _billed ? (_seconds / 60).ceil() * _rate : 0;
  double get _remaining => asDouble(widget.call['wallet_balance']) - _usage;
  Map<String, dynamic> get _peer => asMap(widget.call[_isUser ? 'astrologer' : 'user']);

  @override
  void initState() {
    super.initState();
    _initAgora();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _ended || _remoteUid == null) return;
      setState(() => _seconds++);
      if (_maxSeconds > 0 && _seconds >= _maxSeconds) _end();
      if (_isUser && _billed && !_lowBalanceShown && _remaining < _rate * 2) {
        _lowBalanceShown = true;
        _showLowBalance();
      }
    });
    final ms = context.read<Session>().config.callPollMs + 1000;
    _statusTimer = Timer.periodic(Duration(milliseconds: ms), (_) => _checkStatus());
  }

  Future<void> _initAgora() async {
    final agora = Map<String, dynamic>.from(widget.call['agora'] ?? {});
    final appId = (agora['app_id'] ?? '').toString();
    if (appId.isEmpty) {
      setState(() => _error = tr('Calling is not configured on the server.'));
      return;
    }
    try {
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(RtcEngineContext(appId: appId, channelProfile: ChannelProfileType.channelProfileCommunication));
      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          if (mounted) setState(() => _joined = true);
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          if (mounted) setState(() => _remoteUid = remoteUid);
        },
        onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
          if (!mounted) return;
          setState(() => _remoteUid = null);
          if (reason == UserOfflineReasonType.userOfflineQuit) _end(remote: true);
        },
        onError: (ErrorCodeType err, String msg) => debugPrint('Agora error: $err $msg'),
      ));
      if (_audio) {
        await engine.disableVideo();
      } else {
        await engine.enableVideo();
        await engine.startPreview();
      }
      await engine.joinChannel(
        token: (agora['token'] ?? '').toString(),
        channelId: _channel,
        uid: (agora['uid'] ?? 0) as int,
        options: ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishCameraTrack: !_audio,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: !_audio,
        ),
      );
      await engine.setEnableSpeakerphone(true);
    } catch (e) {
      if (mounted) setState(() => _error = tr('Could not start the call: {e}', {'e': '$e'}));
    }
  }

  Future<void> _checkStatus() async {
    if (_ended || _ending) return;
    try {
      final r = await Api.get('/app/calls/$_callId');
      if (r['status'] != 'active') _end(remote: true);
    } catch (_) {}
  }

  Future<void> _end({bool remote = false}) async {
    if (_ending || _ended) return;
    _ending = true;
    _clock?.cancel();
    _statusTimer?.cancel();
    int duration = _seconds;
    try {
      final r = await Api.post('/app/calls/$_callId/end');
      duration = (r['duration_seconds'] ?? _seconds) as int;
    } catch (_) {}
    await _leave();
    if (!mounted) return;
    setState(() {
      _ended = true;
      _finalSeconds = duration;
    });
    if (remote) showSnack(context, tr('{name} ended the call', {'name': widget.peerName}));
  }

  Future<void> _leave() async {
    final engine = _engine;
    _engine = null;
    if (engine == null) return;
    try {
      await engine.leaveChannel();
      await engine.release();
    } catch (_) {}
  }

  @override
  void dispose() {
    _clock?.cancel();
    _statusTimer?.cancel();
    if (!_ended) Api.post('/app/calls/$_callId/end').catchError((_) => null);
    _leave();
    super.dispose();
  }

  String get _timeText {
    final h = _seconds ~/ 3600;
    final m = ((_seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '${h.toString().padLeft(2, '0')}:$m:$s' : '$m:$s';
  }

  void _showLowBalance() {
    showDialog(
      context: context,
      builder: (c) => Dialog(
        insetPadding: const EdgeInsets.all(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Align(alignment: Alignment.topRight, child: IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close))),
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger.withAlpha(30)),
              child: const Center(child: CircleAvatar(radius: 26, backgroundColor: AppColors.danger, child: Icon(Icons.priority_high, color: Colors.white, size: 30))),
            ),
            const SizedBox(height: 14),
            Text(tr('Low Wallet Balance'), style: AppText.display(size: 23)),
            const SizedBox(height: 8),
            Text(
                tr('Your wallet balance is low ({amount}). Please add money to continue your conversation without interruption.',
                    {'amount': money2(_remaining < 0 ? 0 : _remaining)}),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 18),
            if (widget.onAddMoney != null) ...[
              GradientButton('Add Money Now', onPressed: () {
                Navigator.pop(c);
                widget.onAddMoney!(context);
              }),
              const SizedBox(height: 10),
            ],
            OutlinedButton(
              onPressed: () => Navigator.pop(c),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(tr('Continue Call')),
                Text(tr('(May disconnect if balance is insufficient)'), style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w400)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _control(IconData icon, String label, VoidCallback onTap, {bool active = false}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Material(
        color: active ? Colors.white : Colors.white.withAlpha(30),
        shape: CircleBorder(side: BorderSide(color: Colors.white.withAlpha(60))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: Icon(icon, color: active ? AppColors.ink : Colors.white, size: 24)),
        ),
      ),
      const SizedBox(height: 6),
      Text(tr(label), style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
    ]);
  }

  List<Widget> get _controls => [
        _control(_muted ? Icons.mic_off : Icons.mic_none, _muted ? 'Unmute' : 'Mute', () {
          setState(() => _muted = !_muted);
          _engine?.muteLocalAudioStream(_muted);
        }, active: _muted),
        if (!_audio)
          _control(_cameraOff ? Icons.videocam_off : Icons.videocam_outlined, 'Video', () {
            setState(() => _cameraOff = !_cameraOff);
            _engine?.muteLocalVideoStream(_cameraOff);
            _engine?.enableLocalVideo(!_cameraOff);
          }, active: _cameraOff),
        if (!_audio) _control(Icons.cameraswitch_outlined, 'Flip', () => _engine?.switchCamera()),
        _control(_speaker ? Icons.volume_up : Icons.hearing, 'Speaker', () {
          setState(() => _speaker = !_speaker);
          _engine?.setEnableSpeakerphone(_speaker);
        }, active: _speaker),
        if (!_isUser && widget.peerInfo != null) _control(Icons.badge_outlined, 'Details', _showPeerInfo),
      ];

  Widget _endButton() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 50),
        child: GradientButton('End Call', icon: Icons.call_end, onPressed: () => _end(), gradient: const LinearGradient(colors: [Color(0xFFF0484E), Color(0xFFD62C33)])),
      );

  Widget _stat(IconData icon, String value, String label) => Expanded(
        child: Column(children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ]),
      );

  Widget _billingCard() {
    if (!_isUser || !_billed) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: Colors.white.withAlpha(16), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withAlpha(30))),
      child: Row(children: [
        _stat(Icons.currency_rupee, '${money2(_rate)}/min', 'Current Rate'),
        _stat(Icons.schedule, _timeText, 'Talk Time'),
        _stat(Icons.receipt_long_outlined, money2(_usage), 'Current Usage'),
        _stat(Icons.account_balance_wallet_outlined, money2(_remaining < 0 ? 0 : _remaining), 'Remaining Balance'),
      ]),
    );
  }

  Widget _secureNote() => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: const Color(0xFF0F3B2A).withAlpha(200), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.green.withAlpha(90))),
        child: Row(children: [
          const Icon(Icons.verified_user, color: AppColors.online),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _isUser
                  ? tr('Your call is secure and private. Charges are calculated per minute; you are charged only for the connected time.')
                  : tr('Your call is secure and private.'),
              style: const TextStyle(color: Colors.white, fontSize: 11.5, height: 1.35),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (_ended) return _endedView();
    return PopScope(canPop: false, child: _audio ? _audioView() : _videoView());
  }

  Widget _audioView() {
    final rating = asDouble(_peer['rating']);
    return Scaffold(
      body: NightSky(
        wheelAlignment: const Alignment(0, -.42),
        wheelSize: 330,
        child: SafeArea(
          child: Column(children: [
            const SizedBox(height: 8),
            const BrandLogo(height: 40),
            const Spacer(),
            Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
                child: Avatar(photo: widget.peerPhoto, name: widget.peerName, size: 150, borderColor: Colors.transparent),
              ),
              Positioned(
                bottom: -10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: _remoteUid != null ? AppColors.online : AppColors.orange, borderRadius: BorderRadius.circular(20)),
                  child:
                      Text(tr(_remoteUid != null ? 'Connected' : 'Connecting…'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
            const SizedBox(height: 22),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.peerName, style: AppText.display(size: 25, color: Colors.white)),
              if (_isUser && widget.peerInfo?['verified'] == true) ...[const SizedBox(width: 6), const VerifiedTick(size: 20)],
            ]),
            if ((_peer['designation'] ?? '').toString().isNotEmpty) Text(_peer['designation'].toString(), style: const TextStyle(color: Colors.white70)),
            if (_isUser && rating > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.star_rounded, color: AppColors.gold, size: 18),
                  Text(' ${rating.toStringAsFixed(1)}  ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text('(${asInt(_peer['rating_count'])} ${tr('reviews')})', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ]),
              ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration:
                  BoxDecoration(color: Colors.white.withAlpha(16), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withAlpha(30))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.graphic_eq, color: AppColors.online),
                const SizedBox(width: 10),
                Column(children: [
                  Text(_timeText, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                  Text(tr(_error ?? (_remoteUid != null ? 'Call in Progress' : (_joined ? 'Waiting for {name} to join…' : 'Connecting…')), {'name': widget.peerName}),
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ]),
            ),
            const Spacer(),
            _billingCard(),
            _secureNote(),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: _controls),
            const SizedBox(height: 18),
            _endButton(),
            const SizedBox(height: 18),
          ]),
        ),
      ),
    );
  }

  Widget _videoView() {
    final engine = _engine;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
          child: engine != null && _remoteUid != null
              ? AgoraVideoView(
                  controller: VideoViewController.remote(rtcEngine: engine, canvas: VideoCanvas(uid: _remoteUid), connection: RtcConnection(channelId: _channel)),
                )
              : NightSky(
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Avatar(photo: widget.peerPhoto, name: widget.peerName, size: 120),
                      const SizedBox(height: 16),
                      Text(_error ?? (_joined ? tr('Waiting for {name} to join…', {'name': widget.peerName}) : tr('Connecting…')),
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15)),
                    ]),
                  ),
                ),
        ),
        if (engine != null && _joined && !_cameraOff)
          Positioned(
            right: 16,
            top: MediaQuery.of(context).padding.top + 16,
            width: 104,
            height: 150,
            child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white, width: 2)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AgoraVideoView(controller: VideoViewController(rtcEngine: engine, canvas: const VideoCanvas(uid: 0))),
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.only(top: 40, bottom: MediaQuery.of(context).padding.bottom + 18),
            decoration:
                const BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Color(0xEE0B0D2C)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
            child: Column(children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                child: Row(children: [
                  Avatar(photo: widget.peerPhoto, name: widget.peerName, size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.peerName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      if ((_peer['designation'] ?? '').toString().isNotEmpty)
                        Text(_peer['designation'].toString(), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(_timeText, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, fontFeatures: [FontFeature.tabularFigures()])),
                    if (_isUser && _billed) Text('${money2(_rate)}/min', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                  ]),
                ]),
              ),
              _billingCard(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: _controls),
              const SizedBox(height: 14),
              _endButton(),
            ]),
          ),
        ),
      ]),
    );
  }

  void _showPeerInfo() {
    final p = widget.peerInfo!;
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name'] ?? '', style: AppText.display(size: 21)),
          const SizedBox(height: 10),
          KeyValueRow(icon: Icons.person_outline, label: 'Gender', value: '${p['gender'] ?? '—'}'),
          KeyValueRow(icon: Icons.cake_outlined, label: 'Date of birth', value: '${p['birth_date'] ?? '—'}'),
          KeyValueRow(icon: Icons.schedule, label: 'Time of birth', value: '${p['birth_time'] ?? '—'}'),
          KeyValueRow(icon: Icons.place_outlined, label: 'Place of birth', value: '${p['birth_place'] ?? '—'}'),
        ]),
      ),
    );
  }

  Widget _endedView() {
    final amount = _billed ? (_finalSeconds / 60).ceil() * _rate : 0.0;
    return Scaffold(
      body: NightSky(
        wheelAlignment: const Alignment(0, -.45),
        wheelSize: 300,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              const BrandLogo(height: 40),
              const Spacer(),
              Avatar(photo: widget.peerPhoto, name: widget.peerName, size: 120),
              const SizedBox(height: 20),
              Text(tr('Call ended'), style: AppText.display(size: 28, color: Colors.white)),
              const SizedBox(height: 8),
              Text('${widget.peerName} • ${formatDuration(_finalSeconds)}', style: const TextStyle(color: Colors.white70, fontSize: 16)),
              if (_isUser && amount > 0) ...[
                const SizedBox(height: 6),
                Text(tr('{amount} deducted from your wallet', {'amount': money2(amount)}), style: TextStyle(color: AppColors.goldLight)),
              ],
              const Spacer(),
              if (_isUser && _finalSeconds > 0) ...[
                GoldButton('Rate your consultation', onPressed: () async {
                  final saved = await showRatingDialog(context, _callId, widget.peerName);
                  if (saved && mounted) Navigator.pop(context);
                }),
                const SizedBox(height: 12),
              ],
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                onPressed: () => Navigator.pop(context),
                child: Text(tr('Done')),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
