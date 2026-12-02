import 'dart:math' as math;

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/audio_controller.dart';

/// Opens the full-screen player (slides up from the bottom).
Future<void> openNowPlaying(BuildContext context) => Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => const NowPlayingScreen(),
      transitionsBuilder: (_, a, __, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
        child: child,
      ),
    ));

/// Full-screen mantra / bhajan player: turning artwork with glowing ripples while it plays,
/// sound bars, seek bar, previous / play / next, repeat (for jaap), a 108-bead jaap counter and lyrics.
class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  late final AnimationController _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  double? _dragging; // seek bar position while the finger is on it
  int _jaap = 0;
  int? _trackId;

  @override
  void dispose() {
    _spin.dispose();
    _ripple.dispose();
    super.dispose();
  }

  void _syncAnimations(bool playing) {
    if (playing) {
      if (!_spin.isAnimating) _spin.repeat();
      if (!_ripple.isAnimating) _ripple.repeat();
    } else {
      _spin.stop();
      _ripple.stop();
    }
  }

  void _count() {
    HapticFeedback.lightImpact();
    setState(() => _jaap++);
    if (_jaap % 108 == 0) {
      HapticFeedback.heavyImpact();
      showSnack(context, tr('🙏 One mala complete ({n})', {'n': '${_jaap ~/ 108}'}));
    }
  }

  void _lyrics(Map<String, dynamic> t) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        builder: (_, controller) => ListView(controller: controller, padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: [
          Text(t['title']?.toString() ?? '', style: AppText.display(size: 22)),
          const SizedBox(height: 14),
          Text(t['lyrics']?.toString() ?? '', style: const TextStyle(fontSize: 16.5, height: 1.9)),
        ]),
      ),
    );
  }

  static String _time(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioController>();
    final t = audio.current;
    if (t == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? Navigator.maybePop(context) : null);
      return const Scaffold(backgroundColor: Colors.black);
    }
    final id = asInt(t['id']);
    if (_trackId != id) {
      _trackId = id;
      _jaap = 0;
    }
    final playing = audio.playing && !audio.loading;
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _syncAnimations(playing) : null);
    final total = audio.duration.inMilliseconds;
    final pos = _dragging ?? (total == 0 ? 0.0 : (audio.position.inMilliseconds / total).clamp(0.0, 1.0));
    final lyrics = (t['lyrics'] ?? '').toString().isNotEmpty;
    final sub = [t['deity'], t['category']].where((x) => x != null && x.toString().isNotEmpty).map((x) => tr(x.toString())).join(' • ');
    final width = MediaQuery.sizeOf(context).width;
    final disc = math.min(width * .62, 290.0);

    return Scaffold(
      body: NightSky(
        wheel: false,
        child: SafeArea(
          child: Column(children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
              child: Row(children: [
                IconButton(
                  tooltip: tr('Close'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 32),
                ),
                Expanded(
                  child: Column(children: [
                    Text(tr('NOW PLAYING'), style: TextStyle(color: AppColors.gold, fontSize: 11, letterSpacing: 3, fontWeight: FontWeight.w600)),
                    if (audio.queue.length > 1)
                      Text(tr('{a} of {b}', {'a': '${audio.index + 1}', 'b': '${audio.queue.length}'}), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  ]),
                ),
                IconButton(
                  tooltip: tr('Lyrics'),
                  onPressed: lyrics ? () => _lyrics(t) : null,
                  icon: Icon(Icons.lyrics_outlined, color: lyrics ? Colors.white : Colors.white24),
                ),
              ]),
            ),
            const Spacer(),
            // Artwork with ripples
            SizedBox(
              width: disc + 70,
              height: disc + 70,
              child: Stack(alignment: Alignment.center, children: [
                AnimatedBuilder(
                  animation: _ripple,
                  builder: (_, __) => CustomPaint(size: Size.square(disc + 70), painter: _RipplePainter(_ripple.value, AppColors.gold, active: audio.playing)),
                ),
                RotationTransition(
                  turns: _spin,
                  child: const SizedBox.expand(child: Opacity(opacity: .35, child: CustomPaint(painter: ZodiacWheelPainter()))),
                ),
                AnimatedScale(
                  scale: audio.playing ? 1 : .92,
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutBack,
                  child: RotationTransition(
                    turns: _spin,
                    child: Container(
                      width: disc,
                      height: disc,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.gold, width: 3),
                        boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(90), blurRadius: 40, spreadRadius: 2)],
                      ),
                      child: ClipOval(child: NetImage(t['image']?.toString(), width: disc, height: disc, radius: disc, placeholderIcon: Icons.self_improvement)),
                    ),
                  ),
                ),
                // Centre "spindle"
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.night, border: Border.all(color: AppColors.gold, width: 2)),
                ),
              ]),
            ),
            const Spacer(),
            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: Column(key: ValueKey(id), children: [
                  Text(t['title']?.toString() ?? '',
                      textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(size: 24, color: Colors.white)),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    EqualizerBars(active: audio.playing, color: AppColors.gold, size: 14),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(audio.error ?? sub,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: audio.error != null ? AppColors.orangeLight : Colors.white70)),
                    ),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            // Seek bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 3.5,
                  activeTrackColor: AppColors.gold,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                  overlayColor: AppColors.gold.withAlpha(40),
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                ),
                child: Slider(
                  value: pos,
                  onChanged: total == 0 ? null : (v) => setState(() => _dragging = v),
                  onChangeEnd: (v) {
                    audio.seek(Duration(milliseconds: (v * total).round()));
                    setState(() => _dragging = null);
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Row(children: [
                Text(_time(Duration(milliseconds: (pos * total).round())), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                const Spacer(),
                Text(_time(audio.duration), style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 10),
            // Controls
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              IconButton(
                tooltip: tr('Repeat'),
                onPressed: audio.toggleRepeat,
                icon: Icon(Icons.repeat_one_rounded, color: audio.repeatOne ? AppColors.gold : Colors.white54),
              ),
              IconButton(iconSize: 38, onPressed: audio.previous, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white)),
              Pressable(
                child: GestureDetector(
                  onTap: audio.loading ? null : audio.toggle,
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.goldGradient,
                      boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(110), blurRadius: 24, offset: const Offset(0, 8))],
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                        child: audio.loading
                            ? SizedBox(key: const ValueKey('l'), width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.night))
                            : Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(audio.playing), size: 42, color: AppColors.night),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                iconSize: 38,
                onPressed: audio.hasNext ? audio.next : null,
                icon: Icon(Icons.skip_next_rounded, color: audio.hasNext ? Colors.white : Colors.white24),
              ),
              _JaapButton(count: _jaap, onTap: _count, onReset: () => setState(() => _jaap = 0)),
            ]),
            const SizedBox(height: 26),
          ]),
        ),
      ),
    );
  }
}

/// Tap to count a jaap; the ring fills over 108 (one mala). Long-press resets.
class _JaapButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  final VoidCallback onReset;

  const _JaapButton({required this.count, required this.onTap, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tr('Jaap counter (long-press to reset)'),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onReset,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Stack(alignment: Alignment.center, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: (count % 108) / 108),
              duration: const Duration(milliseconds: 300),
              builder: (_, v, __) => CircularProgressIndicator(value: v, strokeWidth: 3, color: AppColors.gold, backgroundColor: Colors.white12),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text('$count', key: ValueKey(count), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Soft gold rings spreading out from the artwork while music plays.
class _RipplePainter extends CustomPainter {
  final double t;
  final Color color;
  final bool active;

  _RipplePainter(this.t, this.color, {required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;
    final c = size.center(Offset.zero);
    final maxR = size.width / 2;
    final minR = maxR - 35;
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withAlpha(((1 - p) * 120).round());
      canvas.drawCircle(c, minR + (maxR - minR) * p, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t || old.active != active;
}
