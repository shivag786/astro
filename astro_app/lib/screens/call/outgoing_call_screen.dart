import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../user/packages_screen.dart';
import 'video_call_screen.dart';

/// User side: places the call and waits (ringing) until the astrologer accepts.
class OutgoingCallScreen extends StatefulWidget {
  final int astrologerId;
  final String name;
  final String? photo;

  const OutgoingCallScreen({super.key, required this.astrologerId, required this.name, this.photo});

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
    final perms = await [Permission.camera, Permission.microphone].request();
    if (perms.values.any((p) => !p.isGranted)) {
      _fail('Camera and microphone permission is needed for video calls.');
      return;
    }
    try {
      final r = await Api.post('/app/calls', {'astrologer_id': widget.astrologerId});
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
            MaterialPageRoute(builder: (_) => VideoCallScreen(call: r, peerName: widget.name, peerPhoto: widget.photo)),
          );
          break;
        case 'rejected':
          _fail('${widget.name} is not available right now.');
          break;
        case 'missed':
          _fail('${widget.name} did not answer. Please try again later or send a chat message.');
          break;
        case 'cancelled':
        case 'completed':
          _fail('Call ended.');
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _error != null,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 60),
              Text(_error == null ? 'Video call' : 'Call not connected', style: const TextStyle(color: Colors.white70, fontSize: 15)),
              const SizedBox(height: 40),
              AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Stack(alignment: Alignment.center, children: [
                  if (_error == null)
                    for (final offset in [0.0, .5])
                      Builder(builder: (_) {
                        final t = (_pulse.value + offset) % 1;
                        return Container(
                          width: 130 + 90 * t,
                          height: 130 + 90 * t,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha((60 * (1 - t)).toInt())),
                        );
                      }),
                  child!,
                ]),
                child: Avatar(photo: widget.photo, name: widget.name, size: 130),
              ),
              const SizedBox(height: 34),
              Text(widget.name, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(_error ?? _status,
                    textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.4)),
              ),
              const Spacer(),
              if (_error == null)
                Column(children: [
                  FloatingActionButton.large(
                    heroTag: 'cancel',
                    backgroundColor: AppColors.danger,
                    onPressed: _cancel,
                    child: const Icon(Icons.call_end, color: Colors.white, size: 36),
                  ),
                  const SizedBox(height: 10),
                  const Text('Cancel', style: TextStyle(color: Colors.white70)),
                ])
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(children: [
                    if (_paymentRequired)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.night),
                        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PackagesScreen())),
                        child: const Text('View packages'),
                      ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ]),
                ),
              const SizedBox(height: 48),
            ]),
          ),
        ),
      ),
    );
  }
}
