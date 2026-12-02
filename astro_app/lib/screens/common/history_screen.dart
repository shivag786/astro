import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/rating_dialog.dart';
import 'chat_screen.dart';

const _statusColors = {
  'completed': AppColors.online,
  'active': AppColors.primary,
  'missed': AppColors.danger,
  'rejected': AppColors.danger,
  'cancelled': AppColors.muted,
};

class HistoryScreen extends StatefulWidget {
  final bool active;

  const HistoryScreen({super.key, this.active = true});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Consultation>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/consultations');
      final list = (r['items'] as List).map((e) => Consultation.fromJson(Map<String, dynamic>.from(e))).toList();
      if (mounted) setState(() => _items = list);
    } catch (_) {
      if (mounted && _items == null) setState(() => _items = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = context.read<Session>().isUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Consultation History')),
      body: _items == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items!.isEmpty
                  ? ListView(children: const [
                      SizedBox(height: 420, child: EmptyView(icon: Icons.history, title: 'No consultations yet')),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final c = _items![i];
                        final color = _statusColors[c.status] ?? AppColors.muted;
                        return SectionCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
                              child: Icon(c.type == 'video' ? Icons.videocam : Icons.chat_bubble, color: AppColors.primary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(c.peer['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text('${c.type == 'video' ? 'Video call' : 'Chat'} • ${formatDuration(c.durationSeconds)}',
                                    style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                                Text(fullDate(c.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                              ]),
                            ),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Tag(c.status, color: color),
                              const SizedBox(height: 6),
                              if (isUser && c.status == 'completed' && c.rating == null)
                                InkWell(
                                  onTap: () async {
                                    if (await showRatingDialog(context, c.id, c.peer['name']?.toString() ?? '')) _load();
                                  },
                                  child: const Text('Rate ★', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                                )
                              else if (c.rating != null)
                                RatingStars(c.rating!.toDouble(), size: 13)
                              else if (c.conversationId != null)
                                InkWell(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => ChatScreen(conversationId: c.conversationId!, peer: c.peer)),
                                  ),
                                  child: const Text('Open chat', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                                ),
                            ]),
                          ]),
                        );
                      },
                    ),
            ),
    );
  }
}
