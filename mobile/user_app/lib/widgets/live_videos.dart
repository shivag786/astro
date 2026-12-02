import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import 'youtube_view.dart';

/// Big portrait card for Home → Live Astrologers. Works for both:
///  - a live session from /app/live (kind "session")  → joins the live
///  - an admin short video (kind "video")             → plays the video
class LiveAstroCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final double width;
  final double height;

  const LiveAstroCard(this.item, {super.key, this.width = 140, this.height = 210});

  bool get _isVideo => item['kind'] == 'video';

  @override
  Widget build(BuildContext context) {
    final host = asMap(item['host']);
    final name = (_isVideo ? item['astrologer_name'] ?? item['title'] : host['name'])?.toString() ?? '';
    final photo = (_isVideo ? item['photo'] : (host['photo'] ?? item['thumbnail']))?.toString();
    final viewers = asInt(item['viewers']);
    return Pressable(
      child: GestureDetector(
        onTap: () => _isVideo ? push(context, LiveVideoScreen(video: item)) : openLive(context, item),
        child: SizedBox(
          width: width,
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(fit: StackFit.expand, children: [
              // Face fills the card (cover, aligned to the top so heads are not cut).
              NetImage(photo, width: width, height: height, radius: 0, placeholderIcon: Icons.person),
              const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xDD000000)], stops: [.55, 1])),
              ),
              Positioned(top: 8, left: 8, child: _badge(_isVideo ? Icons.play_arrow_rounded : Icons.circle, _isVideo ? tr('VIDEO') : tr('LIVE'), _isVideo ? Colors.black54 : AppColors.danger)),
              if (!_isVideo && viewers > 0) Positioned(top: 8, right: 8, child: _badge(Icons.visibility, compactCount(viewers), Colors.black54)),
              if (_isVideo)
                const Center(
                  child: CircleAvatar(radius: 20, backgroundColor: Colors.white70, child: Icon(Icons.play_arrow_rounded, color: Colors.black87, size: 28)),
                ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                  if (_isVideo && item['astrologer_name'] != null)
                    Text(item['title']?.toString() ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  static Widget _badge(IconData icon, String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: icon == Icons.circle ? 6 : 11, color: Colors.white),
          const SizedBox(width: 3),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
        ]),
      );
}

/// "View All" of Home → Live Astrologers: everything live now, then the short videos.
class LiveVideosScreen extends StatelessWidget {
  final List<Map<String, dynamic>> live;
  final List<Map<String, dynamic>> videos;

  const LiveVideosScreen({super.key, required this.live, required this.videos});

  @override
  Widget build(BuildContext context) {
    final items = [...live, ...videos];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Live Astrologers'))),
      body: items.isEmpty
          ? EmptyView(icon: Icons.live_tv, title: tr('Nothing live right now'))
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 140 / 210),
              itemCount: items.length,
              itemBuilder: (_, i) => LayoutBuilder(builder: (_, c) => LiveAstroCard(items[i], width: c.maxWidth, height: c.maxHeight)),
            ),
    );
  }
}

/// Plays an admin short video, with the astrologer's Chat / Call buttons under it.
class LiveVideoScreen extends StatefulWidget {
  final Map<String, dynamic> video;

  const LiveVideoScreen({super.key, required this.video});

  @override
  State<LiveVideoScreen> createState() => _LiveVideoScreenState();
}

class _LiveVideoScreenState extends State<LiveVideoScreen> {
  Astrologer? _astro;

  @override
  void initState() {
    super.initState();
    final id = widget.video['astrologer_id'];
    if (id != null) _loadAstro(asInt(id));
  }

  Future<void> _loadAstro(int id) async {
    try {
      final a = Astrologer.fromJson(asMap(await Api.get('/app/astrologers/$id')));
      if (mounted) setState(() => _astro = a);
    } on ApiException {
      // Video still plays; only the consult buttons stay hidden.
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    final a = _astro;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(v['title']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16)),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/shorts/${v['youtube_id']}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('YouTube'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Center(
              child: LayoutBuilder(builder: (_, c) {
                // Shorts are 9:16: as tall as the space allows, never wider than the screen.
                final w = (c.maxHeight * 9 / 16).clamp(0.0, c.maxWidth);
                return SizedBox(width: w, child: YoutubeView(videoId: v['youtube_id'].toString(), aspectRatio: 9 / 16));
              }),
            ),
          ),
          if (a != null)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(children: [
                GestureDetector(onTap: () => openAstrologer(context, a.id), child: Avatar(photo: a.photo, name: a.name, size: 44)),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => openAstrologer(context, a.id),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(a.chatRate <= 0 ? tr('Free') : '${formatMoney(a.chatRate)}/min', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => openChat(context, a),
                    icon: const Icon(Icons.chat_bubble_outline, size: 16),
                    label: Text(tr('Chat')),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => startCall(context, a),
                    icon: const Icon(Icons.call, size: 16),
                    label: Text(tr('Call')),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// "Talk to Astrologer for FREE — Chat Now" (shown while free mode or free trial minutes are on).
class FreeChatBanner extends StatelessWidget {
  final int minutes;
  final VoidCallback onTap;

  const FreeChatBanner({super.key, required this.minutes, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 112,
          decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(18), boxShadow: AppColors.softShadow),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: AppColors.night, shape: BoxShape.circle),
              child: const Icon(Icons.support_agent, color: Colors.white, size: 36),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('TALK TO ASTROLOGER FOR'), style: TextStyle(color: AppColors.night, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .6)),
                Text(minutes > 0 ? tr('FREE {n} MIN', {'n': minutes}) : tr('FREE'),
                    style: AppText.display(size: 30, color: AppColors.night)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.night, borderRadius: BorderRadius.circular(20)),
                  child: Text(tr('Chat Now'), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Private & Confidential · Verified Astrologers · Secure Payments.
class TrustBadges extends StatelessWidget {
  const TrustBadges({super.key});

  @override
  Widget build(BuildContext context) {
    Widget badge(IconData icon, String label) => Expanded(
          child: Column(children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: AppColors.soft, shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: AppColors.orangeDark),
            ),
            const SizedBox(height: 8),
            Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.25)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        badge(Icons.lock_outline, 'Private &\nConfidential'),
        badge(Icons.verified_user_outlined, 'Verified\nAstrologers'),
        badge(Icons.security_outlined, 'Secure\nPayments'),
      ]),
    );
  }
}
