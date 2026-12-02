import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/now_playing_screen.dart';
import '../services/audio_controller.dart';

/// Small "now playing" bar shown above the bottom navigation. Slides in when a track starts,
/// the artwork turns while it plays; tap it to open the full player.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioController>();
    final t = audio.current;
    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: t == null ? const SizedBox(width: double.infinity) : _bar(context, audio, t),
    );
  }

  Widget _bar(BuildContext context, AudioController audio, Map<String, dynamic> t) {
    final progress = audio.duration.inMilliseconds == 0 ? 0.0 : (audio.position.inMilliseconds / audio.duration.inMilliseconds).clamp(0.0, 1.0);
    return Material(
      color: AppColors.night,
      child: InkWell(
        onTap: () => openNowPlaying(context),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LinearProgressIndicator(value: progress, minHeight: 2, backgroundColor: Colors.white24, color: AppColors.gold),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
            child: Row(children: [
              _SpinningArt(image: t['image']?.toString(), playing: audio.playing),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t['title']?.toString() ?? '',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Row(children: [
                    if (audio.error == null) ...[EqualizerBars(active: audio.playing, color: AppColors.gold, size: 11), const SizedBox(width: 6)],
                    Expanded(
                      child: Text(audio.error ?? tr((t['deity'] ?? t['category'] ?? '').toString()),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    ),
                  ]),
                ]),
              ),
              IconButton(tooltip: tr('Previous'), onPressed: audio.previous, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white)),
              SizedBox(
                width: 48,
                height: 48,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: audio.loading
                      ? const Padding(key: ValueKey('l'), padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : IconButton(
                          key: ValueKey(audio.playing),
                          tooltip: tr(audio.playing ? 'Pause' : 'Play'),
                          onPressed: audio.toggle,
                          icon: Icon(audio.playing ? Icons.pause_circle_filled : Icons.play_circle_fill, color: AppColors.gold, size: 34),
                        ),
                ),
              ),
              IconButton(tooltip: tr('Next'), onPressed: audio.next, icon: const Icon(Icons.skip_next_rounded, color: Colors.white)),
              IconButton(tooltip: tr('Close'), onPressed: audio.stop, icon: const Icon(Icons.close, color: Colors.white54, size: 20)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _SpinningArt extends StatefulWidget {
  final String? image;
  final bool playing;

  const _SpinningArt({this.image, required this.playing});

  @override
  State<_SpinningArt> createState() => _SpinningArtState();
}

class _SpinningArtState extends State<_SpinningArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10));

  @override
  void initState() {
    super.initState();
    if (widget.playing) _c.repeat();
  }

  @override
  void didUpdateWidget(_SpinningArt old) {
    super.didUpdateWidget(old);
    if (widget.playing && !_c.isAnimating) _c.repeat();
    if (!widget.playing && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _c,
      child: Container(
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold, width: 1.5)),
        child: ClipOval(child: NetImage(widget.image, width: 40, height: 40, radius: 40, placeholderIcon: Icons.music_note)),
      ),
    );
  }
}
