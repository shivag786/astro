import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'actions.dart';

class AstrologerDetailScreen extends StatefulWidget {
  final int id;

  const AstrologerDetailScreen({super.key, required this.id});

  @override
  State<AstrologerDetailScreen> createState() => _AstrologerDetailScreenState();
}

class _AstrologerDetailScreenState extends State<AstrologerDetailScreen> {
  Astrologer? _a;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/astrologers/${widget.id}');
      if (mounted) setState(() => _a = Astrologer.fromJson(Map<String, dynamic>.from(r)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Widget _stat(String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(appBar: AppBar(), body: EmptyView(icon: Icons.person_off, title: _error!));
    }
    final a = _a;
    if (a == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(gradient: AppColors.heroGradient),
                child: SafeArea(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(height: 20),
                    Avatar(photo: a.photo, name: a.name, size: 110, online: a.online),
                    const SizedBox(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(
                        child: Text(a.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.verified, color: AppColors.gold, size: 20),
                    ]),
                    const SizedBox(height: 4),
                    Text(a.busy ? 'On another call' : (a.online ? '● Online now' : 'Offline'),
                        style: TextStyle(color: a.online ? const Color(0xFF86EFAC) : Colors.white60, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(children: [
              SectionCard(
                child: Row(children: [
                  _stat(a.rating > 0 ? a.rating.toStringAsFixed(1) : 'New', 'Rating'),
                  _stat('${a.experienceYears} yrs', 'Experience'),
                  _stat('${a.totalConsultations}', 'Consultations'),
                ]),
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Expertise', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: a.skills.map((s) => Tag(s)).toList()),
                  const SizedBox(height: 14),
                  const Text('Languages', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: a.languages.map((s) => Tag(s, color: AppColors.muted)).toList()),
                ]),
              ),
              if ((a.bio ?? a.shortBio ?? '').isNotEmpty) ...[
                const SizedBox(height: 14),
                SectionCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('About', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const SizedBox(height: 8),
                    Text(a.bio ?? a.shortBio ?? '', style: const TextStyle(height: 1.55, color: AppColors.ink)),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Reviews (${a.ratingCount})', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const SizedBox(height: 8),
                  if (a.reviews.isEmpty)
                    const Text('No reviews yet. Be the first to consult!', style: TextStyle(color: AppColors.muted)),
                  ...a.reviews.map((r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Avatar(name: r.name, size: 36),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                const Spacer(),
                                RatingStars(r.rating.toDouble(), size: 13),
                              ]),
                              if ((r.comment ?? '').isNotEmpty)
                                Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.comment!)),
                            ]),
                          ),
                        ]),
                      )),
                ]),
              ),
              const SizedBox(height: 90),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: a.chatEnabled ? () => openChat(context, a) : null,
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(a.isFree ? 'Free Chat' : 'Chat'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: a.online && !a.busy ? AppColors.online : Colors.grey.shade400,
                ),
                onPressed: a.callEnabled ? () => startVideoCall(context, a) : null,
                icon: const Icon(Icons.videocam),
                label: Text(a.isFree ? 'Free Video Call' : 'Video Call'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
