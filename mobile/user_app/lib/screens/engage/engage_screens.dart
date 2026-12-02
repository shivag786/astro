import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../actions.dart';
import '../../services/audio_controller.dart';
import '../../widgets/page.dart';
import '../now_playing_screen.dart';

String _time(String? dt) {
  final d = DateTime.tryParse(dt ?? '');
  return d == null ? '—' : DateFormat('h:mm a').format(d);
}

String _day(String? date) {
  final d = DateTime.tryParse(date ?? '');
  return d == null ? '' : DateFormat('EEE, d MMM').format(d);
}

/* ======================= Home: "Today" ======================= */

/// Home screen block: check-in & streak, announcement, quote, mantra / bhajan of the day, Panchang, upcoming vrats & festivals.
class TodaySection extends StatefulWidget {
  const TodaySection({super.key});

  @override
  State<TodaySection> createState() => _TodaySectionState();
}

class _TodaySectionState extends State<TodaySection> {
  Map<String, dynamic>? _d;
  bool _checking = false;
  static final Set<int> _popupShown = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/today'));
      if (!mounted) return;
      setState(() => _d = r);
      _maybePopup(r);
    } catch (_) {}
  }

  void _maybePopup(Map<String, dynamic> r) {
    final popup = asMapList(r['announcements']).where((a) => a['style'] == 'popup' && !_popupShown.contains(asInt(a['id']))).firstOrNull;
    if (popup == null) return;
    _popupShown.add(asInt(popup['id']));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(popup['title'].toString()),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if ((popup['image'] ?? '').toString().isNotEmpty)
              ClipRRect(borderRadius: BorderRadius.circular(12), child: NetImage(popup['image'].toString(), height: 150, width: double.infinity)),
            if ((popup['body'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(popup['body'].toString())),
          ]),
          actions: [
            if ((popup['link'] ?? '').toString().isNotEmpty)
              TextButton(onPressed: () => launchUrl(Uri.parse(popup['link'].toString()), mode: LaunchMode.externalApplication), child: Text(tr('Open'))),
            TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Close'))),
          ],
        ),
      ).then((_) => _dismiss(popup));
    });
  }

  Future<void> _dismiss(Map<String, dynamic> a) async {
    if (!context.read<Session>().loggedIn) return;
    await Api.post('/app/announcements/${a['id']}/dismiss').catchError((_) => null);
    if (mounted) setState(() => _d!['announcements'] = asMapList(_d!['announcements']).where((x) => x['id'] != a['id']).toList());
  }

  Future<void> _checkin() async {
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _checking = true);
    try {
      final r = asMap(await Api.post('/app/checkin'));
      if (!mounted) return;
      final badges = asStrings(r['new_badges']);
      showSnack(
          context,
          r['already'] == true
              ? tr('Already checked in today')
              : '${tr('Day {n} streak! +{c} coins', {'n': '${r['streak']}', 'c': '${r['earned']}'})}${badges.isNotEmpty ? ' · 🏅 ${badges.join(', ')}' : ''}');
      setState(() {
        _d!['checkin'] = r;
        _d!['coins'] = r['coins'];
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _play(Map<String, dynamic> t) {
    context.read<AudioController>().playList([t], 0);
    openNowPlaying(context);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return const SizedBox.shrink();
    final c = asMap(d['checkin']);
    final insp = asMap(d['inspiration']);
    final p = asMap(d['panchang']);
    final banners = asMapList(d['announcements']).where((a) => a['style'] != 'popup');
    final survey = d['survey'] == null ? null : asMap(d['survey']);
    final upcoming = asMapList(d['upcoming']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final a in banners)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AstroCard(
            color: const Color(0xFFFFF7E6),
            onTap: (a['link'] ?? '').toString().isEmpty ? null : () => launchUrl(Uri.parse(a['link'].toString()), mode: LaunchMode.externalApplication),
            child: Row(children: [
              Icon(Icons.campaign_outlined, color: AppColors.orange),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  if ((a['body'] ?? '').toString().isNotEmpty) Text(a['body'].toString(), style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                ]),
              ),
              IconButton(onPressed: () => _dismiss(a), icon: const Icon(Icons.close, size: 18), tooltip: tr('Close')),
            ]),
          ),
        ),
      // check-in & streak
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(gradient: AppColors.royalGradient, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Text('🔥', style: TextStyle(fontSize: 30, color: c['streak'] == 0 ? Colors.white38 : null)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.isEmpty ? tr('Daily check-in') : tr('{n}-day streak', {'n': '${c['streak']}'}), style: AppText.display(size: 18, color: Colors.white)),
                Text(c.isEmpty ? tr('Check in daily to earn coins and badges') : '${tr('Best')}: ${c['best']} · 🪙 ${d['coins']} ${tr('coins')}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ),
            if (c['checked_in_today'] == true)
              TextButton(onPressed: () => push(context, const RewardsScreen()), child: Text(tr('Rewards'), style: TextStyle(color: AppColors.gold)))
            else
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
                onPressed: _checking ? null : _checkin,
                child: Text(c.isEmpty ? tr('Check in') : tr('Check in +{c}', {'c': '${c['next_reward']}'})),
              ),
          ]),
        ),
      ),
      if (survey != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: AstroCard(
            onTap: () async {
              final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => SurveyScreen(survey: survey)));
              if (done == true) _load();
            },
            child: Row(children: [
              const Icon(Icons.poll_outlined, color: AppColors.violet),
              const SizedBox(width: 10),
              Expanded(
                  child: Text('${survey['title']}${asInt(survey['reward_coins']) > 0 ? ' · +${survey['reward_coins']} ${tr('coins')}' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600))),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ]),
          ),
        ),
      // quote + mantra / bhajan of the day
      if (insp['quote'] != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AstroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Thought for today'), style: TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w700, fontSize: 12)),
              const SizedBox(height: 6),
              Text('“${asMap(insp['quote'])['text']}”', style: AppText.display(size: 16, weight: 600, height: 1.35)),
              if ((asMap(insp['quote'])['author'] ?? '').toString().isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('— ${asMap(insp['quote'])['author']}', style: const TextStyle(color: AppColors.muted, fontSize: 12))),
            ]),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(children: [
          for (final (key, label, icon) in [('mantra', 'Mantra of the day', Icons.self_improvement), ('bhajan', 'Bhajan of the day', Icons.music_note)])
            if (insp[key] != null)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: AstroCard(
                    padding: const EdgeInsets.all(10),
                    onTap: () => _play(asMap(insp[key])),
                    child: Row(children: [
                      CircleAvatar(radius: 18, backgroundColor: AppColors.soft, child: Icon(icon, color: AppColors.orange, size: 20)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
                          Text(asMap(insp[key])['title'].toString(),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        ]),
                      ),
                      Icon(Icons.play_circle_fill, color: AppColors.orange),
                    ]),
                  ),
                ),
              ),
        ]),
      ),
      // Panchang
      AstroSection("Today's Panchang", onTap: () => push(context, const PanchangScreen())),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(
          onTap: () => push(context, const PanchangScreen()),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${asMap(p['tithi'])['paksha']} ${asMap(p['tithi'])['name']} · ${asMap(p['nakshatra'])['name']}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 4),
            Text(
                '☀ ${_time(p['sunrise']?.toString())} – ${_time(p['sunset']?.toString())}   ·   ${tr('Rahu kaal')} ${_time(asStrings(p['rahu_kaal']).firstOrNull)}–${_time(asStrings(p['rahu_kaal']).lastOrNull)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            if (upcoming.isNotEmpty) ...[
              const Divider(height: 18),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final u in upcoming.take(4))
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(u['type'] == 'vrat' ? Icons.spa_outlined : Icons.celebration_outlined, size: 16, color: AppColors.orange),
                    label: Text('${u['name']} · ${_day(u['date']?.toString())}', style: const TextStyle(fontSize: 11.5)),
                  ),
              ]),
            ],
          ]),
        ),
      ),
    ]);
  }
}

/* ======================= Panchang & festival calendar ======================= */

class PanchangScreen extends StatefulWidget {
  const PanchangScreen({super.key});

  @override
  State<PanchangScreen> createState() => _PanchangScreenState();
}

class _PanchangScreenState extends State<PanchangScreen> {
  DateTime _date = DateTime.now();
  Map<String, dynamic>? _p;
  Map<String, dynamic>? _cal;
  List<String> _following = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = DateFormat('yyyy-MM-dd').format(_date);
    final m = DateFormat('yyyy-MM').format(_date);
    try {
      final r = await Future.wait([
        Api.get('/app/panchang', query: {'date': d}),
        if (_cal == null || _cal!['month'] != m) Api.get('/app/calendar', query: {'month': m})
      ]);
      if (!mounted) return;
      setState(() {
        _p = asMap(r[0]);
        if (r.length > 1) {
          _cal = asMap(r[1]);
          _following = asStrings(_cal!['following']);
        }
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _go(int days) {
    setState(() {
      _date = _date.add(Duration(days: days));
      _p = null;
    });
    _load();
  }

  Future<void> _toggleVrat(String key, bool on) async {
    if (!await requireLogin(context) || !mounted) return;
    final next = on ? {..._following, key}.toList() : _following.where((k) => k != key).toList();
    setState(() => _following = next);
    try {
      await Api.post('/app/vrats', {'follows': next});
      if (mounted && on) showSnack(context, tr('We will remind you the day before'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final days = asMapList(_cal?['days']).where((d) => asMapList(d['vrats']).isNotEmpty || asMapList(d['festivals']).isNotEmpty).toList();
    return AstroPage(
      title: 'Panchang',
      subtitle: 'Tithi, nakshatra, muhurat, vrats and festivals',
      onRefresh: _load,
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
          child: Row(children: [
            IconButton(onPressed: () => _go(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                  if (d != null) {
                    setState(() {
                      _date = d;
                      _p = null;
                    });
                    _load();
                  }
                },
                child: Text(DateFormat('EEEE, d MMMM yyyy').format(_date), style: AppText.display(size: 16)),
              ),
            ),
            IconButton(onPressed: () => _go(1), icon: const Icon(Icons.chevron_right)),
          ]),
        ),
        if (p == null)
          const SkeletonList()
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AstroCard(
              child: Column(children: [
                for (final (label, value) in [
                  ('Vaar', p['vaar']),
                  (
                    'Tithi',
                    '${asMap(p['tithi'])['paksha']} ${asMap(p['tithi'])['name']}${asMap(p['tithi'])['ends_at'] != null ? ' ${tr('till')} ${_time(asMap(p['tithi'])['ends_at']?.toString())}' : ''}'
                  ),
                  (
                    'Nakshatra',
                    '${asMap(p['nakshatra'])['name']}${asMap(p['nakshatra'])['ends_at'] != null ? ' ${tr('till')} ${_time(asMap(p['nakshatra'])['ends_at']?.toString())}' : ''}'
                  ),
                  ('Yoga', p['yoga']),
                  ('Karana', p['karana']),
                  ('Moon sign', p['moon_rashi']),
                  ('Sun sign', p['sun_rashi']),
                  ('Sunrise / Sunset', '${_time(p['sunrise']?.toString())} / ${_time(p['sunset']?.toString())}'),
                  ('Rahu kaal', '${_time(asStrings(p['rahu_kaal']).firstOrNull)} – ${_time(asStrings(p['rahu_kaal']).lastOrNull)}'),
                  ('Abhijit muhurat', '${_time(asStrings(p['abhijit']).firstOrNull)} – ${_time(asStrings(p['abhijit']).lastOrNull)}'),
                ])
                  KeyValueRow(label: label, value: tr('$value')),
              ]),
            ),
          ),
          for (final v in [...asMapList(p['vrats']), ...asMapList(p['festivals'])])
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: NoteBox(kind: 'note', icon: Icons.spa_outlined, title: v['name'].toString(), text: (v['note'] ?? v['description'] ?? '').toString()),
            ),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(tr(p['note']?.toString() ?? ''), style: const TextStyle(color: AppColors.muted, fontSize: 11))),
        ],
        const AstroSection('This Month: Vrats & Festivals'),
        if (_cal != null && days.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(tr('Nothing this month.'), style: const TextStyle(color: AppColors.muted))),
        for (final d in days)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: AstroCard(
              onTap: () {
                setState(() {
                  _date = DateTime.parse(d['date'].toString());
                  _p = null;
                });
                _load();
              },
              child: Row(children: [
                SizedBox(
                  width: 46,
                  child: Column(children: [
                    Text(DateFormat('d').format(DateTime.parse(d['date'].toString())), style: AppText.display(size: 20, color: AppColors.orange)),
                    Text(DateFormat('EEE').format(DateTime.parse(d['date'].toString())), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                  ]),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final f in asMapList(d['festivals'])) Text('🎉 ${f['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    for (final v in asMapList(d['vrats'])) Text('🙏 ${v['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('${d['paksha']} ${d['tithi']} · ${d['nakshatra']}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                  ]),
                ),
              ]),
            ),
          ),
        if (_cal != null) ...[
          const AstroSection('Vrat Reminders'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AstroCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final v in asMapList(_cal!['vrat_types']))
                  SwitchListTile(
                    value: _following.contains(v['key']),
                    onChanged: (on) => _toggleVrat(v['key'].toString(), on),
                    title: Text(tr(v['name'].toString())),
                    subtitle: Text(tr(v['note'].toString()), style: const TextStyle(fontSize: 12)),
                  ),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

/* ======================= Rewards ======================= */

const _badgeIcons = {
  'flag': Icons.flag,
  'local_fire_department': Icons.local_fire_department,
  'whatshot': Icons.whatshot,
  'self_improvement': Icons.self_improvement,
  'forum': Icons.forum,
  'workspace_premium': Icons.workspace_premium,
  'auto_awesome': Icons.auto_awesome,
  'family_restroom': Icons.family_restroom,
  'music_note': Icons.music_note,
  'shopping_bag': Icons.shopping_bag,
  'volunteer_activism': Icons.volunteer_activism,
  'rate_review': Icons.rate_review,
  'group_add': Icons.group_add,
  'diversity_3': Icons.diversity_3,
};

/// Coins, check-in streak, badges, referral, promo codes and limited-time offers.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  Map<String, dynamic>? _d;
  final _promo = TextEditingController();
  final _ref = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _promo.dispose();
    _ref.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/rewards'));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _post(String path, Map<String, dynamic> body, String Function(Map<String, dynamic>) ok) async {
    try {
      final r = asMap(await Api.post(path, body));
      if (!mounted) return;
      showSnack(context, ok(r));
      _load();
      AppStateRefresh.wallet(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _redeem() async {
    final d = _d!;
    final per = asInt(d['coins_per_rupee']);
    final max = asInt(d['coins']) - asInt(d['coins']) % per;
    final ctrl = TextEditingController(text: '$max');
    final coins = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Redeem coins')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('{per} coins = ₹1 bonus balance. Minimum {min} coins.', {'per': '$per', 'min': '${d['min_redeem']}'}), style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 10),
          TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: tr('Coins'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, int.tryParse(ctrl.text) ?? 0), child: Text(tr('Redeem'))),
        ],
      ),
    );
    if (coins == null || coins <= 0) return;
    await _post('/app/rewards/redeem', {'coins': coins}, (r) => tr('₹{r} added to your wallet as bonus', {'r': '${r['rupees']}'}));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return AstroPage(
      title: 'Rewards',
      subtitle: 'Coins, streaks, badges and offers',
      onRefresh: _load,
      content: d == null
          ? [const SkeletonList()]
          : [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    const Text('🪙', style: TextStyle(fontSize: 34)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${d['coins']} ${tr('coins')}', style: AppText.display(size: 24)),
                        Text(tr('Worth ₹{v} bonus', {'v': '${d['coins_value']}'}), style: const TextStyle(fontSize: 12.5)),
                      ]),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.ink),
                      onPressed: asInt(d['coins']) >= asInt(d['min_redeem']) ? _redeem : null,
                      child: Text(tr('Redeem')),
                    ),
                  ]),
                ),
              ),
              _streak(asMap(d['streak'])),
              const AstroSection('Badges'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: .8,
                  children: [
                    for (final b in asMapList(d['badges']))
                      Tooltip(
                        message: tr(b['how'].toString()),
                        child: AstroCard(
                          padding: const EdgeInsets.all(8),
                          color: b['earned'] == true ? const Color(0xFFFFF7E6) : Colors.white,
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(_badgeIcons[b['icon']] ?? Icons.emoji_events, size: 30, color: b['earned'] == true ? AppColors.orange : AppColors.line),
                            const SizedBox(height: 6),
                            Text(tr(b['name'].toString()),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5, color: b['earned'] == true ? AppColors.ink : AppColors.muted)),
                            const SizedBox(height: 4),
                            if (b['earned'] != true)
                              LinearProgressIndicator(
                                  value: asInt(b['progress']) / asInt(b['target']).clamp(1, 1 << 30), minHeight: 4, borderRadius: BorderRadius.circular(4))
                            else
                              Text(tr('Earned'), style: const TextStyle(color: AppColors.green, fontSize: 10.5, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                  ],
                ),
              ),
              _referral(asMap(d['referral'])),
              const AstroSection('Promo Code'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Expanded(
                      child: TextField(
                          controller: _promo,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(hintText: tr('Enter promo code'), prefixIcon: const Icon(Icons.confirmation_number_outlined)))),
                  const SizedBox(width: 8),
                  FilledButton(
                      onPressed: () => _post('/app/promo', {'code': _promo.text.trim()}, (r) {
                            _promo.clear();
                            return r['message'].toString();
                          }),
                      child: Text(tr('Apply'))),
                ]),
              ),
              if (asMapList(d['offers']).isNotEmpty || asMapList(d['coupons']).isNotEmpty) ...[
                const AstroSection('Limited-time Offers'),
                for (final o in [...asMapList(d['offers']), ...asMapList(d['coupons'])])
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: AstroCard(
                      child: Row(children: [
                        Icon(o['code'] != null ? Icons.local_offer_outlined : Icons.bolt, color: AppColors.orange),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(o['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                                [if (o['code'] != null) '${tr('Code')}: ${o['code']}', (o['subtitle'] ?? o['description'] ?? '').toString()]
                                    .where((x) => x.isNotEmpty)
                                    .join(' · '),
                                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                          ]),
                        ),
                        _endsIn(o['valid_till']?.toString()),
                      ]),
                    ),
                  ),
              ],
              const AstroSection('How to Earn'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AstroCard(child: Column(children: [for (final r in (d['earn_rules'] as List)) KeyValueRow(label: tr(r[0].toString()), value: '+${r[1]} 🪙')])),
              ),
              const AstroSection('Coin History'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: AstroCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    if (asMapList(d['history']).isEmpty)
                      Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(tr('No coins yet — check in to earn your first!'), style: const TextStyle(color: AppColors.muted))),
                    for (final t in asMapList(d['history']))
                      ListTile(
                        dense: true,
                        title: Text(t['note']?.toString() ?? t['reason'].toString()),
                        subtitle: Text(asDate(t['at']) == null ? '' : DateFormat('d MMM, h:mm a').format(asDate(t['at'])!)),
                        trailing: Text('${asInt(t['amount']) > 0 ? '+' : ''}${t['amount']}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: asInt(t['amount']) > 0 ? AppColors.green : AppColors.danger)),
                      ),
                  ]),
                ),
              ),
            ],
    );
  }

  Widget _endsIn(String? date) {
    final d = DateTime.tryParse(date ?? '');
    if (d == null) return const SizedBox.shrink();
    final left = DateTime(d.year, d.month, d.day).difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).inDays;
    return Tag(left <= 0 ? tr('Ends today') : tr('{n} days left', {'n': '$left'}), color: left <= 2 ? AppColors.danger : AppColors.orangeDark);
  }

  Widget _streak(Map<String, dynamic> s) {
    final days = asStrings(s['days']).toSet();
    final today = DateTime.now();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AstroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('🔥 ${tr('{n}-day streak', {'n': '${s['streak']}'})}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const Spacer(),
            Text('${tr('Best')}: ${s['best']} · ${tr('Total')}: ${s['total_days']}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (var i = 34; i >= 0; i--)
              Builder(builder: (_) {
                final day = DateFormat('yyyy-MM-dd').format(today.subtract(Duration(days: i)));
                final on = days.contains(day);
                return Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: on ? AppColors.orange : AppColors.soft, borderRadius: BorderRadius.circular(6), border: i == 0 ? Border.all(color: AppColors.ink) : null),
                  child: Text(day.substring(8), style: TextStyle(fontSize: 9, color: on ? Colors.white : AppColors.muted)),
                );
              }),
          ]),
          if (s['checked_in_today'] != true) ...[
            const SizedBox(height: 10),
            GradientButton('Check in today',
                icon: Icons.local_fire_department,
                onPressed: () => _post('/app/checkin', {}, (r) => tr('Day {n} streak! +{c} coins', {'n': '${r['streak']}', 'c': '${r['earned']}'}))),
          ],
        ]),
      ),
    );
  }

  Widget _referral(Map<String, dynamic> r) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const AstroSection('Invite Friends'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('You get ₹{a} + {c} coins, your friend gets ₹{f} when they join with your code and make their first recharge.',
                {'a': '${r['you_get']}', 'c': '${r['you_get_coins']}', 'f': '${r['friend_gets']}'})),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border.all(color: AppColors.gold, width: 1.5), borderRadius: BorderRadius.circular(12)),
                  child: Text(r['code']?.toString() ?? '', style: AppText.display(size: 20, color: AppColors.orangeDark)),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: r['share_text']?.toString() ?? ''));
                  showSnack(context, tr('Invite message copied — paste it in WhatsApp or SMS'));
                },
                icon: const Icon(Icons.copy, size: 18),
                label: Text(tr('Copy invite')),
              ),
            ]),
            const SizedBox(height: 8),
            Text(tr('{i} friends joined · {r} rewarded', {'i': '${r['invited']}', 'r': '${r['rewarded']}'}),
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            if (r['can_apply'] == true) ...[
              const Divider(height: 22),
              Text(tr('Have a friend\'s code?'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    child: TextField(controller: _ref, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(hintText: tr('Referral code')))),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () => _post('/app/referral/apply', {'code': _ref.text.trim()}, (x) => x['message'].toString()), child: Text(tr('Apply'))),
              ]),
            ],
          ]),
        ),
      ),
    ]);
  }
}

/// Tells the wallet badge in the app header to refresh after coins become bonus balance.
class AppStateRefresh {
  static void wallet(BuildContext context) {
    try {
      context.read<Session>().refreshMe();
    } catch (_) {}
  }
}

/* ======================= Interests & consent ======================= */

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  Map<String, dynamic>? _d;
  Set<String> _sel = {};
  bool _personalize = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.get('/app/interests').then((r) {
      final d = asMap(r);
      if (mounted) {
        setState(() {
          _d = d;
          _sel = asStrings(d['interests']).toSet();
          _personalize = d['personalize'] != false;
        });
      }
    }).catchError((_) {});
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await Api.post('/app/interests', {'interests': _sel.toList(), 'personalize': _personalize});
      if (!mounted) return;
      showSnack(context, tr('Preferences saved'));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return AstroPage(
      title: 'My Interests',
      subtitle: 'So we can suggest the right astrologers and content',
      bottom: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: GradientButton('Save', busy: _busy, onPressed: d == null ? null : _save)),
      content: d == null
          ? [const SkeletonList()]
          : [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final o in asMapList(d['options']))
                    FilterChip(
                      label: Text(tr(o['label'].toString())),
                      selected: _sel.contains(o['key']),
                      onSelected: (v) => setState(() => v ? _sel.add(o['key'].toString()) : _sel.remove(o['key'])),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: AstroCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    value: _personalize,
                    onChanged: (v) => setState(() => _personalize = v),
                    title: Text(tr('Personalised recommendations')),
                    subtitle: Text(tr('Use my interests and activity in the app to suggest astrologers, products and content. You can turn this off at any time.'),
                        style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ),
              const SizedBox(height: 100),
            ],
    );
  }
}

/* ======================= Feedback & surveys ======================= */

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  int _rating = 0;
  final _msg = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/feedback', {if (_rating > 0) 'rating': _rating, 'message': _msg.text.trim(), 'context': 'profile'}));
      if (!mounted) return;
      showSnack(context, r['message']?.toString() ?? tr('Thank you!'));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AstroPage(
      title: 'Send Feedback',
      subtitle: 'Tell us what you like and what we should improve',
      bottom: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: GradientButton('Send', busy: _busy, onPressed: _send)),
      content: [
        const SizedBox(height: 20),
        Center(child: Text(tr('How do you like the app?'), style: AppText.display(size: 18))),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
                iconSize: 38,
                onPressed: () => setState(() => _rating = i),
                icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold)),
        ]),
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(controller: _msg, maxLines: 6, maxLength: 3000, decoration: InputDecoration(hintText: tr('Your feedback (optional)'))),
        ),
      ],
    );
  }
}

class SurveyScreen extends StatefulWidget {
  final Map<String, dynamic> survey;

  const SurveyScreen({super.key, required this.survey});

  @override
  State<SurveyScreen> createState() => _SurveyScreenState();
}

class _SurveyScreenState extends State<SurveyScreen> {
  final Map<String, dynamic> _answers = {};
  bool _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/surveys/${widget.survey['id']}', {'answers': _answers}));
      if (!mounted) return;
      showSnack(context, asInt(r['coins']) > 0 ? tr('Thank you! +{c} coins', {'c': '${r['coins']}'}) : tr('Thank you!'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _question(Map<String, dynamic> q) {
    final k = '${q['index']}';
    final opts = asStrings(q['options']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: AstroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${asInt(q['index']) + 1}. ${q['question']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          switch (q['type']) {
            'rating' => Row(children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                      onPressed: () => setState(() => _answers[k] = i),
                      icon: Icon(i <= asInt(_answers[k]) ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold)),
              ]),
            'choice' => Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in opts) ChoiceChip(label: Text(o), selected: _answers[k] == o, onSelected: (_) => setState(() => _answers[k] = o)),
              ]),
            'multi' => Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in opts)
                  FilterChip(
                    label: Text(o),
                    selected: (_answers[k] as List? ?? []).contains(o),
                    onSelected: (v) => setState(() {
                      final list = List<String>.from(_answers[k] as List? ?? []);
                      v ? list.add(o) : list.remove(o);
                      _answers[k] = list;
                    }),
                  ),
              ]),
            _ => TextField(maxLines: 3, onChanged: (v) => _answers[k] = v, decoration: InputDecoration(hintText: tr('Your answer'))),
          },
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.survey;
    return AstroPage(
      title: s['title'].toString(),
      subtitle: (s['description'] ?? '').toString().isEmpty ? null : s['description'].toString(),
      bottom: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: GradientButton('Submit', busy: _busy, onPressed: _submit)),
      content: [const SizedBox(height: 14), for (final q in asMapList(s['questions'])) _question(q), const SizedBox(height: 90)],
    );
  }
}
