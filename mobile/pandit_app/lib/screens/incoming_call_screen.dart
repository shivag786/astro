import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

/// Astrologer side: shown automatically when a user calls (detected by the shell's polling).
class IncomingCallScreen extends StatefulWidget {
  final Map<String, dynamic> call;

  const IncomingCallScreen({super.key, required this.call});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> with SingleTickerProviderStateMixin {
  final _ringtone = FlutterRingtonePlayer();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Timer? _timer;
  bool _busy = false;
  bool _done = false;

  Map<String, dynamic> get user => asMap(widget.call['user']);
  bool get _video => widget.call['type'] != 'audio';

  @override
  void initState() {
    super.initState();
    _ringtone.playRingtone(looping: true);
    final ms = context.read<Session>().config.callPollMs;
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ringtone.stop();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_done || _busy) return;
    try {
      final r = await Api.get('/app/calls/${widget.call['id']}');
      if (!mounted || _done) return;
      if (r['status'] != 'ringing') {
        _close(r['status'] == 'cancelled' ? tr('Caller cancelled the call') : tr('Missed call from {name}', {'name': user['name']}));
      }
    } catch (_) {}
  }

  void _close(String message) {
    _done = true;
    _timer?.cancel();
    _ringtone.stop();
    if (!mounted) return;
    showSnack(context, message);
    Navigator.pop(context);
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    _ringtone.stop();
    final perms = await [if (_video) Permission.camera, Permission.microphone].request();
    if (perms.values.any((p) => !p.isGranted)) {
      if (mounted) showSnack(context, tr(_video ? 'Camera and microphone permission is required' : 'Microphone permission is required'), error: true);
      setState(() => _busy = false);
      return;
    }
    try {
      final r = Map<String, dynamic>.from(await Api.post('/app/calls/${widget.call['id']}/accept'));
      _done = true;
      _timer?.cancel();
      if (!mounted) return;
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => VideoCallScreen(call: r, peerName: user['name'] ?? 'User', peerPhoto: user['photo']?.toString(), peerInfo: user)));
    } on ApiException catch (e) {
      _close(e.message);
    }
  }

  Future<void> _reject() async {
    _done = true;
    _timer?.cancel();
    _ringtone.stop();
    try {
      await Api.post('/app/calls/${widget.call['id']}/reject');
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  Widget _info(IconData icon, String value, String label) => Expanded(
        child: Column(children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(height: 4),
          Text(value, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
          Text(tr(label), style: const TextStyle(color: Colors.white60, fontSize: 10.5)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final birth = user['birth_date'] != null ? DateTime.tryParse(user['birth_date']) : null;
    return PopScope(
      canPop: false,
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
                  child: Avatar(photo: user['photo']?.toString(), name: user['name'] ?? 'U', size: 150, borderColor: Colors.transparent),
                ),
              ),
              const SizedBox(height: 24),
              Text(user['name'] ?? 'User', style: AppText.display(size: 27, color: Colors.white)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(color: _video ? AppColors.violet : AppColors.green, borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_video ? Icons.videocam : Icons.call, color: Colors.white, size: 17),
                  const SizedBox(width: 6),
                  Text(tr(_video ? 'Incoming Video Call…' : 'Incoming Audio Call…'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ]),
              ),
              const Spacer(),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration:
                    BoxDecoration(color: Colors.white.withAlpha(16), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withAlpha(30))),
                child: Row(children: [
                  _info(Icons.cake_outlined, birth == null ? '—' : DateFormat('d MMM yyyy').format(birth), 'Date of Birth'),
                  _info(Icons.schedule, (user['birth_time'] ?? '—').toString(), 'Time of Birth'),
                  _info(Icons.place_outlined, ((user['birth_place'] ?? '—').toString()).split(',').first, 'Birth Place'),
                ]),
              ),
              if (asDouble(widget.call['rate_per_min']) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(tr('Paid consultation • {r}/min', {'r': money2(asDouble(widget.call['rate_per_min']))}), style: TextStyle(color: AppColors.goldLight)),
                ),
              const SizedBox(height: 30),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                Column(children: [
                  FloatingActionButton.large(
                      heroTag: 'reject',
                      shape: const CircleBorder(),
                      backgroundColor: AppColors.danger,
                      onPressed: _busy ? null : _reject,
                      child: const Icon(Icons.call_end, color: Colors.white, size: 36)),
                  const SizedBox(height: 8),
                  Text(tr('Reject'), style: const TextStyle(color: Colors.white70)),
                ]),
                Column(children: [
                  FloatingActionButton.large(
                    heroTag: 'accept',
                    shape: const CircleBorder(),
                    backgroundColor: AppColors.online,
                    onPressed: _busy ? null : _accept,
                    child: _busy ? const CircularProgressIndicator(color: Colors.white) : Icon(_video ? Icons.videocam : Icons.call, color: Colors.white, size: 36),
                  ),
                  const SizedBox(height: 8),
                  Text(tr('Accept'), style: const TextStyle(color: Colors.white70)),
                ]),
              ]),
              const SizedBox(height: 40),
            ]),
          ),
        ),
      ),
    );
  }
}
