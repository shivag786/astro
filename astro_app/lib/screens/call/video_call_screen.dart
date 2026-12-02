import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/rating_dialog.dart';

/// Live 1-to-1 video call using Agora. Used by both user and astrologer.
class VideoCallScreen extends StatefulWidget {
  final Map<String, dynamic> call; // API payload: id, channel, agora {app_id, token, uid}, max_seconds
  final String peerName;
  final String? peerPhoto;
  final Map<String, dynamic>? peerInfo;

  const VideoCallScreen({super.key, required this.call, required this.peerName, this.peerPhoto, this.peerInfo});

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
  String? _error;
  int _seconds = 0;
  int _finalSeconds = 0;
  Timer? _clock;
  Timer? _statusTimer;

  int get _callId => widget.call['id'] as int;
  String get _channel => widget.call['channel'].toString();
  int get _maxSeconds => (widget.call['max_seconds'] ?? 3600) as int;

  @override
  void initState() {
    super.initState();
    _initAgora();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _ended) return;
      setState(() => _seconds++);
      if (_maxSeconds > 0 && _seconds >= _maxSeconds) _end();
    });
    final ms = context.read<Session>().config.callPollMs + 1000;
    _statusTimer = Timer.periodic(Duration(milliseconds: ms), (_) => _checkStatus());
  }

  Future<void> _initAgora() async {
    final agora = Map<String, dynamic>.from(widget.call['agora'] ?? {});
    final appId = (agora['app_id'] ?? '').toString();
    if (appId.isEmpty) {
      setState(() => _error = 'Video calling is not configured on the server.');
      return;
    }
    try {
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));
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
        onError: (ErrorCodeType err, String msg) {
          debugPrint('Agora error: $err $msg');
        },
      ));
      await engine.enableVideo();
      await engine.startPreview();
      await engine.joinChannel(
        token: (agora['token'] ?? '').toString(),
        channelId: _channel,
        uid: (agora['uid'] ?? 0) as int,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );
      await engine.setEnableSpeakerphone(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start video: $e');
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
    if (remote) showSnack(context, '${widget.peerName} ended the call');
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
    if (!_ended) {
      // screen closed unexpectedly: make sure the call is closed on the server
      Api.post('/app/calls/$_callId/end').catchError((_) => null);
    }
    _leave();
    super.dispose();
  }

  String get _timeText {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _control(IconData icon, String label, VoidCallback onTap, {bool active = false, Color? color}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Material(
        color: color ?? (active ? Colors.white : Colors.white.withAlpha(40)),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Icon(icon, color: color != null ? Colors.white : (active ? AppColors.ink : Colors.white), size: 26),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_ended) return _endedView();
    final engine = _engine;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          // remote video (full screen)
          Positioned.fill(
            child: engine != null && _remoteUid != null
                ? AgoraVideoView(
                    controller: VideoViewController.remote(
                      rtcEngine: engine,
                      canvas: VideoCanvas(uid: _remoteUid),
                      connection: RtcConnection(channelId: _channel),
                    ),
                  )
                : Container(
                    decoration: const BoxDecoration(gradient: AppColors.heroGradient),
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Avatar(photo: widget.peerPhoto, name: widget.peerName, size: 110),
                        const SizedBox(height: 16),
                        Text(
                          _error ?? (_joined ? 'Waiting for ${widget.peerName} to join…' : 'Connecting…'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 15),
                        ),
                      ]),
                    ),
                  ),
          ),
          // local preview
          if (engine != null && _joined && !_cameraOff)
            Positioned(
              right: 16,
              top: MediaQuery.of(context).padding.top + 70,
              width: 110,
              height: 160,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AgoraVideoView(
                  controller: VideoViewController(rtcEngine: engine, canvas: const VideoCanvas(uid: 0)),
                ),
              ),
            ),
          // header
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Colors.black54, Colors.transparent], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.peerName, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(_remoteUid != null ? _timeText : 'Connecting…', style: const TextStyle(color: Colors.white70)),
                  ]),
                ),
                if (widget.peerInfo != null)
                  IconButton(
                    onPressed: _showPeerInfo,
                    icon: const Icon(Icons.badge_outlined, color: Colors.white),
                    tooltip: 'Birth details',
                  ),
              ]),
            ),
          ),
          // controls
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(16, 30, 16, MediaQuery.of(context).padding.bottom + 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Colors.transparent, Colors.black87], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _control(_muted ? Icons.mic_off : Icons.mic, _muted ? 'Unmute' : 'Mute', () {
                  setState(() => _muted = !_muted);
                  _engine?.muteLocalAudioStream(_muted);
                }, active: _muted),
                _control(_cameraOff ? Icons.videocam_off : Icons.videocam, _cameraOff ? 'Camera on' : 'Camera off', () {
                  setState(() => _cameraOff = !_cameraOff);
                  _engine?.muteLocalVideoStream(_cameraOff);
                  _engine?.enableLocalVideo(!_cameraOff);
                }, active: _cameraOff),
                _control(Icons.cameraswitch, 'Flip', () => _engine?.switchCamera()),
                _control(_speaker ? Icons.volume_up : Icons.hearing, _speaker ? 'Speaker' : 'Earpiece', () {
                  setState(() => _speaker = !_speaker);
                  _engine?.setEnableSpeakerphone(_speaker);
                }),
                _control(Icons.call_end, 'End', () => _end(), color: AppColors.danger),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  void _showPeerInfo() {
    final p = widget.peerInfo!;
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p['name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Text('Gender: ${p['gender'] ?? '—'}'),
          Text('Date of birth: ${p['birth_date'] ?? '—'}'),
          Text('Time of birth: ${p['birth_time'] ?? '—'}'),
          Text('Place of birth: ${p['birth_place'] ?? '—'}'),
        ]),
      ),
    );
  }

  Widget _endedView() {
    final isUser = context.read<Session>().isUser;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(children: [
              const Spacer(),
              Avatar(photo: widget.peerPhoto, name: widget.peerName, size: 110),
              const SizedBox(height: 20),
              const Text('Call ended', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('${widget.peerName} • ${formatDuration(_finalSeconds)}', style: const TextStyle(color: Colors.white70, fontSize: 16)),
              const Spacer(),
              if (isUser && _finalSeconds > 0) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.night),
                  onPressed: () async {
                    final saved = await showRatingDialog(context, _callId, widget.peerName);
                    if (saved && mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.star_rounded),
                  label: const Text('Rate your consultation'),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
