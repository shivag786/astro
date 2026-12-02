import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'api.dart';
import 'i18n.dart';
import 'motion.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';
import 'rating_dialog.dart';
import 'chat_screen.dart';

final _statusColors = {
  'completed': AppColors.online,
  'active': AppColors.primary,
  'missed': AppColors.danger,
  'rejected': AppColors.danger,
  'cancelled': AppColors.muted,
};

class HistoryScreen extends StatefulWidget {
  final bool active;
  final bool showAppBar;

  const HistoryScreen({super.key, this.active = true, this.showAppBar = true});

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

  String? _error;

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/consultations');
      final list = (r['items'] as List).map((e) => Consultation.fromJson(Map<String, dynamic>.from(e))).toList();
      if (mounted) setState(() => _items = list);
    } on ApiException catch (e) {
      if (mounted && _items == null) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = context.read<Session>().role == 'user';
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: Text(tr('Consultation History'))) : null,
      body: _items == null
          ? LoadingOrError(error: _error, onRetry: _retry)
          : RefreshIndicator(
              onRefresh: _load,
              child: _items!.isEmpty
                  ? ListView(children: [
                      SizedBox(height: 420, child: EmptyView(icon: Icons.history, title: tr('No consultations yet'))),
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
                                Text('${c.type == 'video' ? tr('Video call') : tr('Chat')} • ${formatDuration(c.durationSeconds)}',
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
                                  child: Text(tr('Rate ★'), style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                                )
                              else if (c.rating != null)
                                RatingStars(c.rating!.toDouble(), size: 13)
                              else if (c.conversationId != null)
                                InkWell(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => ChatScreen(conversationId: c.conversationId!, peer: c.peer)),
                                  ),
                                  child: Text(tr('Open chat'), style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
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
