import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/audio_controller.dart';
import '../widgets/mini_player.dart';
import 'now_playing_screen.dart';

class MantraScreen extends StatefulWidget {
  const MantraScreen({super.key});

  @override
  State<MantraScreen> createState() => _MantraScreenState();
}

class _MantraScreenState extends State<MantraScreen> {
  static const _cats = {'': 'All', 'mantra': 'Mantra', 'aarti': 'Aarti', 'bhajan': 'Bhajan', 'chalisa': 'Chalisa'};
  String _cat = '';
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _items = null;
      _error = null;
    });
    try {
      final r = asMap(await Api.get('/app/media', query: {'category': _cat}));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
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

  void _tap(AudioController audio, int i) {
    final t = _items![i];
    if (audio.isCurrent(asInt(t['id']))) {
      openNowPlaying(context);
    } else {
      audio.playList(_items!, i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioController>();
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            expandedHeight: 190,
            pinned: true,
            backgroundColor: AppColors.night,
            foregroundColor: Colors.white,
            title: Text(tr('Mantra & Bhajan'), style: const TextStyle(color: Colors.white)),
            flexibleSpace: FlexibleSpaceBar(background: _Header(playing: audio.playing)),
          ),
        ],
        body: Column(children: [
          SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              children: _cats.entries
                  .map((e) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(tr(e.value)),
                          selected: _cat == e.key,
                          onSelected: (_) {
                            if (_cat == e.key) return;
                            setState(() => _cat = e.key);
                            _load();
                          },
                        ),
                      ))
                  .toList(),
            ),
          ),
          Expanded(
            child: AsyncBody(
              loading: _items == null,
              error: _items == null ? _error : null,
              onRetry: _load,
              builder: () => _items!.isEmpty
                  ? const EmptyView(icon: Icons.music_off_rounded, title: 'No tracks yet', subtitle: 'New mantras and bhajans will appear here soon.')
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                        itemCount: _items!.length,
                        itemBuilder: (_, i) => FadeSlideIn(
                          key: ValueKey('$_cat-${_items![i]['id']}'),
                          index: i,
                          child: _TrackTile(
                            track: _items![i],
                            current: audio.isCurrent(asInt(_items![i]['id'])),
                            playing: audio.playing,
                            loading: audio.loading,
                            onTap: () => _tap(audio, i),
                            onLyrics: () => _lyrics(_items![i]),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          const MiniPlayer(),
        ]),
      ),
    );
  }
}

/// Night header with a glowing diya and a slowly turning zodiac wheel (turns faster while playing).
class _Header extends StatefulWidget {
  final bool playing;

  const _Header({required this.playing});

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _spin.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NightSky(
      wheel: false,
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          right: -50,
          top: 10,
          child: RotationTransition(
            turns: _spin,
            child: const SizedBox(width: 220, height: 220, child: Opacity(opacity: .7, child: CustomPaint(painter: ZodiacWheelPainter()))),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 50),
          child: AnimatedBuilder(
            animation: _glow,
            builder: (_, child) => Container(
              width: 92,
              height: 92,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: AppColors.gold.withAlpha((50 + 70 * _glow.value).round()), blurRadius: 30 + 20 * _glow.value, spreadRadius: 2),
              ]),
              child: Transform.scale(scale: 1 + .05 * _glow.value, child: child),
            ),
            child: const Text('🪔', style: TextStyle(fontSize: 56)),
          ),
        ),
      ]),
    );
  }
}

class _TrackTile extends StatelessWidget {
  final Map<String, dynamic> track;
  final bool current;
  final bool playing;
  final bool loading;
  final VoidCallback onTap;
  final VoidCallback onLyrics;

  const _TrackTile({required this.track, required this.current, required this.playing, required this.loading, required this.onTap, required this.onLyrics});

  @override
  Widget build(BuildContext context) {
    final t = track;
    final meta = [
      t['duration'],
      tr('{n} plays', {'n': compactCount(asInt(t['plays']))}),
      t['deity']
    ].where((x) => x != null && x.toString().isNotEmpty).join(' • ');
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: current ? [BoxShadow(color: AppColors.orange.withAlpha(45), blurRadius: 16, offset: const Offset(0, 6))] : null,
      ),
      child: AstroCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
        borderColor: current ? AppColors.orange.withAlpha(120) : null,
        color: current ? AppColors.cream : Colors.white,
        child: Row(children: [
          Stack(alignment: Alignment.center, children: [
            NetImage(t['image']?.toString(), width: 54, height: 54, radius: 14, placeholderIcon: Icons.music_note),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: current ? 1 : 0,
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: Colors.black.withAlpha(110), borderRadius: BorderRadius.circular(14)),
                alignment: Alignment.center,
                child: current && loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : EqualizerBars(active: current && playing, color: Colors.white, size: 20),
              ),
            ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['title']?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: current ? AppColors.orangeDark : AppColors.ink)),
              const SizedBox(height: 3),
              Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
          if ((t['lyrics'] ?? '').toString().isNotEmpty)
            IconButton(onPressed: onLyrics, icon: Icon(Icons.lyrics_outlined, color: AppColors.orange), tooltip: tr('Lyrics')),
          Icon(current && playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: AppColors.orange, size: 34),
          const SizedBox(width: 8),
        ]),
      ),
    );
  }
}
