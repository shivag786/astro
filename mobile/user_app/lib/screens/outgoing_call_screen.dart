import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../state.dart';

/// User side: places an audio / video call and waits (ringing) until the astrologer accepts.
class OutgoingCallScreen extends StatefulWidget {
  final int astrologerId;
  final String name;
  final String? photo;
  final bool video;
  final Map<String, dynamic> info;

  const OutgoingCallScreen({super.key, required this.astrologerId, required this.name, this.photo, this.video = true, this.info = const {}});

  @override
  State<OutgoingCallScreen> createState() => _OutgoingCallScreenState();
}

class _OutgoingCallScreenState extends State<OutgoingCallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Map<String, dynamic>? _call;
  Timer? _timer;
  String _status = 'Connecting…';
  String? _error;
  bool _finished = false;
  bool _paymentRequired = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final perms = await [if (widget.video) Permission.camera, Permission.microphone].request();
    if (perms.values.any((p) => !p.isGranted)) {
      _fail(tr(widget.video ? 'Camera and microphone permission is needed for video calls.' : 'Microphone permission is needed for audio calls.'));
      return;
    }
    try {
      final r = await Api.post('/app/calls', {'astrologer_id': widget.astrologerId, 'type': widget.video ? 'video' : 'audio'});
      if (!mounted) return;
      _call = Map<String, dynamic>.from(r);
      setState(() => _status = 'Ringing…');
      final ms = context.read<Session>().config.callPollMs;
      _timer = Timer.periodic(Duration(milliseconds: ms), (_) => _check());
    } on ApiException catch (e) {
      _paymentRequired = e.paymentRequired;
      _fail(e.message);
    }
  }

  Future<void> _check() async {
    if (_call == null || _finished) return;
    try {
      final r = Map<String, dynamic>.from(await Api.get('/app/calls/${_call!['id']}'));
      if (!mounted || _finished) return;
      switch (r['status']) {
        case 'active':
          _finished = true;
          _timer?.cancel();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  VideoCallScreen(call: r, peerName: widget.name, peerPhoto: widget.photo, peerInfo: widget.info, onAddMoney: (c) => openTopUp(c, forName: widget.name)),
            ),
          ).then((_) => AppState.instance.refresh());
          break;
        case 'rejected':
          _fail(tr('{name} is not available right now.', {'name': widget.name}));
          break;
        case 'missed':
          _fail(tr('{name} did not answer. Please try again later or send a chat message.', {'name': widget.name}));
          break;
        case 'cancelled':
        case 'completed':
          _fail(tr('Call ended.'));
          break;
      }
    } catch (_) {/* temporary network issue - keep waiting */}
  }

  void _fail(String message) {
    _finished = true;
    _timer?.cancel();
    if (mounted) setState(() => _error = message);
  }

  Future<void> _cancel() async {
    _finished = true;
    _timer?.cancel();
    if (_call != null) {
      try {
        await Api.post('/app/calls/${_call!['id']}/end');
      } catch (_) {}
    }
    if (mounted) Navigator.pop(context);
  }

  Widget _stat(IconData icon, String value, String label) => Expanded(
        child: Column(children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 10.5)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final i = widget.info;
    final rating = asDouble(i['rating']);
    return PopScope(
      canPop: _error != null,
      child: Scaffold(
        body: NightSky(
          wheelAlignment: const Alignment(0, -.42),
          wheelSize: 330,
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 8),
              const BrandLogo(height: 40),
              const Spacer(),
              AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Stack(alignment: Alignment.center, children: [
                  if (_error == null)
                    for (final offset in [0.0, .5])
                      Builder(builder: (_) {
                        final t = (_pulse.value + offset) % 1;
                        return Container(
                          width: 160 + 80 * t,
                          height: 160 + 80 * t,
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold.withAlpha((120 * (1 - t)).toInt()), width: 2)),
                        );
                      }),
                  child!,
                ]),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
                  child: Avatar(photo: widget.photo, name: widget.name, size: 150, borderColor: Colors.transparent),
                ),
              ),
              const SizedBox(height: 26),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(widget.name, style: AppText.display(size: 27, color: Colors.white)),
                if (widget.info['verified'] == true) ...[const SizedBox(width: 6), const VerifiedTick(size: 22)],
              ]),
              if ((i['designation'] ?? '').toString().isNotEmpty) Text(i['designation'].toString(), style: const TextStyle(color: Colors.white70, fontSize: 15)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(
                    color: _error == null ? (widget.video ? AppColors.violet : AppColors.green) : AppColors.danger, borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(widget.video ? Icons.videocam : Icons.call, color: Colors.white, size: 17),
                  const SizedBox(width: 6),
                  Text(
                      _error == null
                          ? tr('{type} · {status}', {'type': tr(widget.video ? 'Video Call' : 'Audio Call'), 'status': tr(_status)})
                          : tr('Call not connected'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 12, 32, 0),
                  child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.4)),
                ),
              const Spacer(),
              if (i.isNotEmpty)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration:
                      BoxDecoration(color: Colors.white.withAlpha(16), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withAlpha(30))),
                  child: Row(children: [
                    _stat(Icons.calendar_month_outlined, '${asInt(i['experience_years'])}+', 'Years Experience'),
                    _stat(Icons.groups_outlined, '${compactCount(asInt(i['total_consultations']))}+', 'Consultations'),
                    _stat(Icons.star_rounded, rating > 0 ? rating.toStringAsFixed(1) : '—', '(${compactCount(asInt(i['rating_count']))} ${tr('reviews')})'),
                  ]),
                ),
              const SizedBox(height: 28),
              if (_error == null)
                Column(children: [
                  FloatingActionButton.large(
                    heroTag: 'cancel',
                    backgroundColor: AppColors.danger,
                    shape: const CircleBorder(),
                    onPressed: _cancel,
                    child: const Icon(Icons.call_end, color: Colors.white, size: 36),
                  ),
                  const SizedBox(height: 8),
                  Text(tr('Cancel'), style: const TextStyle(color: Colors.white70)),
                ])
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(children: [
                    if (_paymentRequired) ...[
                      GoldButton('Add Money', onPressed: () {
                        Navigator.pop(context);
                        openTopUp(context, forName: widget.name);
                      }),
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                      onPressed: () => Navigator.pop(context),
                      child: Text(tr('Close')),
                    ),
                  ]),
                ),
              const SizedBox(height: 36),
            ]),
          ),
        ),
      ),
    );
  }
}
