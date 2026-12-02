import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../actions.dart';
import '../../widgets/page.dart';
import '../booking/book_appointment_screen.dart';
import '../community_screen.dart';
import '../epooja_screen.dart';

/// Astrologer profile: about, expertise, languages, charges, availability, reviews + Chat / Call / Video / Book.
class AstrologerProfileScreen extends StatefulWidget {
  final int id;

  const AstrologerProfileScreen({super.key, required this.id});

  @override
  State<AstrologerProfileScreen> createState() => _AstrologerProfileScreenState();
}

class _AstrologerProfileScreenState extends State<AstrologerProfileScreen> {
  Map<String, dynamic>? _d;
  String? _error;
  bool _following = false;
  final _keys = List.generate(4, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/astrologers/${widget.id}'));
      if (mounted) {
        setState(() {
          _d = r;
          _following = r['is_following'] == true;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _follow() async {
    if (!await requireLogin(context)) return;
    try {
      final r = await Api.post('/app/follow', {'type': 'astrologer', 'id': widget.id});
      if (mounted) setState(() => _following = r['following'] == true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _scrollTo(int i) {
    final ctx = _keys[i].currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 400), alignment: .05);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return Scaffold(
        body: Column(children: [
          const AstroHeader(actions: [WalletAction()]),
          Expanded(
            child: _error != null ? EmptyView(icon: Icons.person_off_outlined, title: 'Could not load', subtitle: _error) : const SkeletonList(),
          ),
        ]),
      );
    }
    final a = Astrologer.fromJson(d);
    final reviews = asMapList(d['reviews']);
    final avail = asMap(d['availability']);
    final poojas = asMapList(d['poojas']);
    final communities = asMapList(d['communities']);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          AstroHeader(
            actions: [
              HeaderIcon(
                icon: Icons.flag_outlined,
                onTap: () async {
                  if (await requireLogin(context) && context.mounted) showReportSheet(context, targetId: a.id, name: a.name);
                },
              ),
              const WalletAction(),
            ],
            bottomPadding: 16,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
                  child: Avatar(photo: a.photo, name: a.name, size: 92, borderColor: Colors.transparent),
                ),
                Positioned(bottom: -6, left: 18, child: OnlineBadge(online: a.online, busy: a.busy)),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(a.name, style: AppText.display(size: 22, color: Colors.white))),
                    if (a.verified) ...[const SizedBox(width: 5), const VerifiedTick(size: 19)],
                  ]),
                  Text(a.designation, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 5),
                  Row(children: [
                    Icon(Icons.star_rounded, color: AppColors.gold, size: 18),
                    Text(' ${a.rating.toStringAsFixed(1)} ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text('(${compactCount(a.ratingCount)} ${tr('reviews')})', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  ]),
                  const SizedBox(height: 4),
                  Wrap(spacing: 12, runSpacing: 2, children: [
                    _meta(Icons.work_outline, '${a.experienceYears}+ ${tr('Years Exp.')}'),
                    _meta(Icons.translate, a.languages.take(2).join(', ')),
                    if ((d['city'] ?? '').toString().isNotEmpty) _meta(Icons.place_outlined, d['city'].toString()),
                  ]),
                ]),
              ),
              Column(children: [
                IconButton(
                  onPressed: _follow,
                  icon: Icon(_following ? Icons.favorite : Icons.favorite_border, color: _following ? AppColors.danger : Colors.white),
                  tooltip: tr(_following ? 'Following' : 'Follow'),
                ),
              ]),
            ]),
          ),
          Container(
            color: Colors.white,
            child: Row(children: [
              for (final (i, t) in ['About', 'Services', 'Availability', 'Reviews'].indexed)
                Expanded(
                  child: InkWell(
                    onTap: () => _scrollTo(i),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Text(tr(t), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                  ),
                ),
            ]),
          ),
          // About
          Padding(
            key: _keys[0],
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('About Me'), style: AppText.display(size: 17)),
                const SizedBox(height: 6),
                Text((a.bio ?? a.shortBio ?? '').isEmpty ? tr('Expert guidance on life, career, love and remedies.') : (a.bio ?? a.shortBio!),
                    style: const TextStyle(color: AppColors.ink, height: 1.5, fontSize: 13.5)),
                const SizedBox(height: 12),
                Row(children: [
                  _stat(Icons.groups_outlined, '${compactCount(a.totalConsultations)}+', 'Consultations'),
                  _stat(Icons.workspace_premium_outlined, '${a.experienceYears}+', 'Years Experience'),
                  _stat(Icons.thumb_up_alt_outlined, a.rating > 0 ? '${(a.rating / 5 * 100).round()}%' : '—', 'Satisfaction'),
                  _stat(Icons.favorite_border, compactCount(a.followersCount), 'Followers'),
                ]),
              ]),
            ),
          ),
          // Expertise & services
          Padding(
            key: _keys[1],
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _cardTitle(Icons.auto_awesome, 'Expertise & Services'),
                Wrap(spacing: 6, runSpacing: 6, children: a.skills.map((s) => _chip(s)).toList()),
                const SizedBox(height: 14),
                _cardTitle(Icons.translate, 'Languages'),
                Wrap(spacing: 6, runSpacing: 6, children: a.languages.map((s) => _chip(s, filled: s == a.languages.first)).toList()),
                const SizedBox(height: 14),
                _cardTitle(Icons.payments_outlined, 'Consultation Charges'),
                Row(children: [
                  _charge(Icons.chat_bubble_outline, a.chatRate, 'Chat Consultation', a.chatEnabled, highlight: true),
                  const SizedBox(width: 8),
                  _charge(Icons.call_outlined, asDouble(d['audio_rate']) > 0 ? asDouble(d['audio_rate']) : a.chatRate, 'Audio Call', d['audio_enabled'] != false),
                  const SizedBox(width: 8),
                  _charge(Icons.videocam_outlined, a.callRate, 'Video Call', a.callEnabled),
                ]),
              ]),
            ),
          ),
          // Availability
          Padding(
            key: _keys[2],
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: _cardTitle(Icons.event_available_outlined, 'Availability')),
                  if (a.online) Text('● ${tr('Online Now')}', style: const TextStyle(color: AppColors.online, fontWeight: FontWeight.w600, fontSize: 12)),
                ]),
                Row(children: [
                  for (final day in const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'])
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: asMap(avail[day])['on'] == true ? const Color(0xFFEAF7EF) : const Color(0xFFF4F2F7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(children: [
                          Text(tr(day[0].toUpperCase() + day.substring(1)), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            asMap(avail[day])['on'] == true ? tr('Available') : tr('Off'),
                            style: TextStyle(fontSize: 8.5, color: asMap(avail[day])['on'] == true ? AppColors.green : AppColors.muted),
                          ),
                        ]),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => push(context, BookAppointmentScreen(astrologer: d)),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(tr('Book Appointment')),
                ),
              ]),
            ),
          ),
          if (poojas.isNotEmpty) ...[
            const AstroSection('E-Pooja by this astrologer'),
            ...poojas.map((p) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: PoojaTile(pooja: p))),
          ],
          if (communities.isNotEmpty) ...[
            const AstroSection('Communities'),
            ...communities.map((c) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: CommunityTile(community: c))),
          ],
          // Reviews
          Padding(
            key: _keys[3],
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _cardTitle(Icons.star_border_rounded, 'Client Reviews'),
                Row(children: [
                  Text(a.rating.toStringAsFixed(1), style: AppText.display(size: 30)),
                  const SizedBox(width: 10),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    RatingStars(a.rating, size: 17),
                    Text(tr('Based on {n} reviews', {'n': a.ratingCount}), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ]),
                if (reviews.isEmpty)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('No written reviews yet.'), style: const TextStyle(color: AppColors.muted)))
                else
                  for (final r in reviews.take(6))
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Avatar(name: r['name']?.toString() ?? '', size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(r['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                              Text(asDate(r['created_at']) == null ? '' : DateFormat('d MMM yyyy').format(asDate(r['created_at'])!),
                                  style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                            ]),
                            RatingStars(asDouble(r['rating']), size: 13),
                            if ((r['comment'] ?? '').toString().isNotEmpty)
                              Padding(padding: const EdgeInsets.only(top: 3), child: Text(r['comment'].toString(), style: const TextStyle(fontSize: 12.5, height: 1.4))),
                          ]),
                        ),
                      ]),
                    ),
              ]),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => openChat(context, a),
                icon: const Icon(Icons.chat_bubble_outline, size: 19),
                label: Text(tr('Chat Now')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => startCall(context, a),
                icon: const Icon(Icons.call, size: 19),
                label: Text(tr('Call Now')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48), backgroundColor: AppColors.night),
                onPressed: () => startCall(context, a, video: true),
                icon: const Icon(Icons.videocam, size: 19),
                label: Text(tr('Video')),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: Colors.white70),
        const SizedBox(width: 3),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
      ]);

  Widget _cardTitle(IconData icon, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.orange),
          const SizedBox(width: 6),
          Text(tr(t), style: AppText.display(size: 16)),
        ]),
      );

  Widget _chip(String t, {bool filled = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? AppColors.orange : const Color(0xFFFFF4E8),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: filled ? AppColors.orange : const Color(0xFFF8DDBF)),
        ),
        child: Text(tr(t), style: TextStyle(fontSize: 12, color: filled ? Colors.white : AppColors.ink)),
      );

  Widget _stat(IconData icon, String value, String label) => Expanded(
        child: Column(children: [
          Icon(icon, color: AppColors.orange, size: 22),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
        ]),
      );

  Widget _charge(IconData icon, double rate, String label, bool enabled, {bool highlight = false}) => Expanded(
        child: Opacity(
          opacity: enabled ? 1 : .45,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: highlight ? AppColors.soft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: highlight ? AppColors.orange : AppColors.line),
            ),
            child: Column(children: [
              Icon(icon, size: 19, color: AppColors.orange),
              const SizedBox(height: 4),
              Text('${formatMoney(rate)}/min', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.orange, fontSize: 13)),
              Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
            ]),
          ),
        ),
      );
}
