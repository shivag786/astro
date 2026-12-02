import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'actions.dart';
import 'astrologer_detail_screen.dart';

class AstrologerListScreen extends StatefulWidget {
  const AstrologerListScreen({super.key});

  @override
  State<AstrologerListScreen> createState() => _AstrologerListScreenState();
}

class _AstrologerListScreenState extends State<AstrologerListScreen> {
  List<Astrologer>? _items;
  String? _error;
  String _q = '';
  String? _skill;
  bool _onlineOnly = false;
  Timer? _debounce;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    // keep online / busy status fresh
    _refresh = Timer.periodic(const Duration(seconds: 15), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final r = await Api.get('/app/astrologers', query: {'q': _q, 'skill': _skill, 'online': _onlineOnly ? 1 : null});
      final list = (r['items'] as List).map((e) => Astrologer.fromJson(Map<String, dynamic>.from(e))).toList();
      if (mounted) {
        setState(() {
          _items = list;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.message);
    }
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _q = v.trim();
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final firstName = session.name.split(' ').first;

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 20, 22),
              decoration: const BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Namaste, $firstName 🙏', style: const TextStyle(color: Colors.white70, fontSize: 15)),
                      const SizedBox(height: 4),
                      const Text('Talk to an Astrologer', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                  const Icon(Icons.auto_awesome, color: AppColors.gold, size: 32),
                ]),
                if (session.config.freeMode) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(12)),
                    child: const Row(children: [
                      Icon(Icons.card_giftcard, size: 18, color: AppColors.night),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('Chat & video calls are FREE for a limited time!',
                            style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  onChanged: _onSearch,
                  decoration: InputDecoration(
                    hintText: 'Search astrologer, Tarot, Vastu…',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Online now'),
                      avatar: const Icon(Icons.circle, size: 10, color: AppColors.online),
                      selected: _onlineOnly,
                      onSelected: (v) {
                        setState(() => _onlineOnly = v);
                        _load();
                      },
                    ),
                  ),
                  ...['All', ...session.config.skills].map((s) {
                    final selected = (s == 'All' && _skill == null) || s == _skill;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s),
                        selected: selected,
                        selectedColor: AppColors.soft,
                        onSelected: (_) {
                          setState(() => _skill = s == 'All' ? null : s);
                          _load();
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          if (_items == null && _error == null)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            SliverFillRemaining(
              child: EmptyView(
                icon: Icons.wifi_off,
                title: 'Could not load astrologers',
                subtitle: _error,
                action: OutlinedButton(onPressed: _load, child: const Text('Try again')),
              ),
            )
          else if (_items!.isEmpty)
            const SliverFillRemaining(
              child: EmptyView(icon: Icons.search_off, title: 'No astrologers found', subtitle: 'Try another search or filter.'),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              sliver: SliverList.separated(
                itemCount: _items!.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => AstrologerCard(astrologer: _items![i], onChanged: _load),
              ),
            ),
        ],
      ),
    );
  }
}

class AstrologerCard extends StatelessWidget {
  final Astrologer astrologer;
  final VoidCallback? onChanged;

  const AstrologerCard({super.key, required this.astrologer, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final a = astrologer;
    final cur = context.read<Session>().config.currency;
    final statusText = a.busy ? 'On a call' : (a.online ? 'Online' : 'Offline');
    final statusColor = a.busy ? Colors.orange : (a.online ? AppColors.online : AppColors.muted);

    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => AstrologerDetailScreen(id: a.id)));
          onChanged?.call();
        },
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(photo: a.photo, name: a.name, size: 72, online: a.online),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(a.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  ),
                  const Icon(Icons.verified, size: 18, color: AppColors.primary),
                ]),
                const SizedBox(height: 2),
                Text(a.skills.take(3).join(' • '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 2),
                Text('${a.languages.join(', ')}${a.experienceYears > 0 ? '  •  ${a.experienceYears} yrs exp' : ''}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 6),
                Row(children: [
                  RatingStars(a.rating, size: 15),
                  const SizedBox(width: 4),
                  Text(a.ratingCount > 0 ? '${a.rating} (${a.ratingCount})' : 'New',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const Spacer(),
                  Icon(Icons.circle, size: 8, color: statusColor),
                  const SizedBox(width: 4),
                  Text(statusText, style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            if (a.isFree) const FreeTag() else Text('$cur${a.chatRate.toStringAsFixed(0)}/min', style: const TextStyle(fontWeight: FontWeight.w800)),
            const Spacer(),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: a.chatEnabled ? () => openChat(context, a) : null,
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Chat'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 40,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  backgroundColor: a.online && !a.busy ? AppColors.online : Colors.grey.shade400,
                ),
                onPressed: a.callEnabled ? () => startVideoCall(context, a) : null,
                icon: const Icon(Icons.videocam, size: 18),
                label: const Text('Call'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
