import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'video_call_screen.dart';

/// Astrologer side: shown automatically when a user calls (detected by AstroShell polling).
class IncomingCallScreen extends StatefulWidget {
  final Map<String, dynamic> call;

  const IncomingCallScreen({super.key, required this.call});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> {
  final _ringtone = FlutterRingtonePlayer();
  Timer? _timer;
  bool _busy = false;
  bool _done = false;

  Map<String, dynamic> get user => Map<String, dynamic>.from(widget.call['user'] ?? {});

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
    super.dispose();
  }

  Future<void> _check() async {
    if (_done || _busy) return;
    try {
      final r = await Api.get('/app/calls/${widget.call['id']}');
      if (!mounted || _done) return;
      if (r['status'] != 'ringing') {
        _close(r['status'] == 'cancelled' ? 'Caller cancelled the call' : 'Missed call from ${user['name']}');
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
    final perms = await [Permission.camera, Permission.microphone].request();
    if (perms.values.any((p) => !p.isGranted)) {
      if (mounted) showSnack(context, 'Camera and microphone permission is required', error: true);
      setState(() => _busy = false);
      return;
    }
    try {
      final r = Map<String, dynamic>.from(await Api.post('/app/calls/${widget.call['id']}/accept'));
      _done = true;
      _timer?.cancel();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => VideoCallScreen(call: r, peerName: user['name'] ?? 'User', peerPhoto: null, peerInfo: user)),
      );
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

  @override
  Widget build(BuildContext context) {
    final birth = user['birth_date'] != null ? DateTime.tryParse(user['birth_date']) : null;
    final details = [
      if (birth != null) DateFormat('d MMM yyyy').format(birth),
      if (user['birth_time'] != null) user['birth_time'],
      if ((user['birth_place'] ?? '').toString().isNotEmpty) user['birth_place'],
    ].join('  •  ');

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 70),
              const Text('Incoming video call', style: TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 40),
              Avatar(name: user['name'] ?? 'U', size: 130),
              const SizedBox(height: 26),
              Text(user['name'] ?? 'User', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(20)),
                  child: Text(details, style: const TextStyle(color: Colors.white)),
                ),
              ],
              const Spacer(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                Column(children: [
                  FloatingActionButton.large(
                    heroTag: 'reject',
                    backgroundColor: AppColors.danger,
                    onPressed: _busy ? null : _reject,
                    child: const Icon(Icons.call_end, color: Colors.white, size: 36),
                  ),
                  const SizedBox(height: 10),
                  const Text('Decline', style: TextStyle(color: Colors.white70)),
                ]),
                Column(children: [
                  FloatingActionButton.large(
                    heroTag: 'accept',
                    backgroundColor: AppColors.online,
                    onPressed: _busy ? null : _accept,
                    child: _busy
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Icon(Icons.videocam, color: Colors.white, size: 36),
                  ),
                  const SizedBox(height: 10),
                  const Text('Accept', style: TextStyle(color: Colors.white70)),
                ]),
              ]),
              const SizedBox(height: 60),
            ]),
          ),
        ),
      ),
    );
  }
}
