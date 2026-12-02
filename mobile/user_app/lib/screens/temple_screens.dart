import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/gallery.dart';
import '../widgets/seva_widgets.dart';
import '../actions.dart';
import '../widgets/youtube_view.dart';
import 'donation_screen.dart';
import 'epooja_screen.dart';
import 'live_screens.dart';
import 'pandit_screens.dart';

class TemplesScreen extends StatefulWidget {
  final bool autofocusSearch;

  const TemplesScreen({super.key, this.autofocusSearch = false});

  @override
  State<TemplesScreen> createState() => _TemplesScreenState();
}

class _TemplesScreenState extends State<TemplesScreen> {
  static const _tabs = {'all': 'All', 'popular': 'Popular', 'live': 'Live', 'featured': 'Featured'};
  String _tab = 'all';
  String _q = '';
  String? _city;
  List<Map<String, dynamic>>? _items;
  List<String> _cities = [];
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/temples', query: {'tab': _tab, 'q': _q, 'city': _city}));
      if (mounted) {
        setState(() {
          _items = asMapList(r['items']);
          _cities = asStrings(r['cities']);
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Temples Near You')),
          if (_city != null) Text(_city!, style: const TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500)),
        ]),
        actions: [
          if (_cities.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.tune),
              onSelected: (c) {
                setState(() => _city = c.isEmpty ? null : c);
                _load();
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: '', child: Text(tr('All cities'))),
                ..._cities.map((c) => PopupMenuItem(value: c, child: Text(c))),
              ],
            ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TypingSearchBar(
            autofocus: widget.autofocusSearch,
            hints: const ['Somnath', 'Kashi Vishwanath', 'Shiva temples', 'Ujjain', 'Hanuman mandir'],
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                _q = v.trim();
                _load();
              });
            },
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: _tabs.entries
                .map((e) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(tr(e.value)),
                        selected: _tab == e.key,
                        onSelected: (_) {
                          setState(() => _tab = e.key);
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
                ? EmptyView(icon: Icons.temple_hindu, title: tr('No temples found'))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => TempleCard(temple: _items![i]),
                    ),
                  ),
          ),
        ),
      ]),
    );
  }
}

class TempleCard extends StatelessWidget {
  final Map<String, dynamic> temple;

  const TempleCard({super.key, required this.temple});

  @override
  Widget build(BuildContext context) {
    final t = temple;
    void open() => Navigator.push(context, MaterialPageRoute(builder: (_) => TempleDetailScreen(id: asInt(t['id']))));
    return SectionCard(
      padding: const EdgeInsets.all(10),
      child: InkWell(
        onTap: open,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NetImage(t['image']?.toString(), width: 120, height: 110),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['name']?.toString() ?? '',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.star_rounded, size: 15, color: Color(0xFFFFB300)),
                Text(' ${t['rating']} (${compactCount(asInt(t['rating_count']))})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(width: 10),
                Icon(Icons.location_on_outlined, size: 14, color: AppColors.saffron),
                Expanded(
                    child: Text(t['city']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
              ]),
              if ((t['open_time'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 3),
                Row(children: [
                  const Icon(Icons.access_time, size: 13, color: AppColors.muted),
                  Flexible(
                      child: Text(' ${t['open_time']} – ${t['close_time'] ?? ''}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
                  if (t['open_now'] != null)
                    Text(t['open_now'] == true ? '  · ${tr('Open now')}' : '  · ${tr('Closed')}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t['open_now'] == true ? AppColors.green : AppColors.danger)),
                ]),
              ],
              const SizedBox(height: 6),
              if (t['is_live'] == true)
                const Tag('Live Darshan Available', color: AppColors.live, icon: Icons.circle)
              else if ((t['deity'] ?? '').toString().isNotEmpty)
                Tag(t['deity'].toString()),
              const SizedBox(height: 8),
              SizedBox(
                height: 34,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  onPressed: open,
                  child: Text(tr('View Details')),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class TempleDetailScreen extends StatefulWidget {
  final int id;

  const TempleDetailScreen({super.key, required this.id});

  @override
  State<TempleDetailScreen> createState() => _TempleDetailScreenState();
}

class _TempleDetailScreenState extends State<TempleDetailScreen> {
  Map<String, dynamic>? _t;
  String? _error;
  bool _following = false;
  int _followers = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/temples/${widget.id}'));
      if (mounted) {
        setState(() {
          _t = r;
          _following = r['is_following'] == true;
          _followers = asInt(r['followers_count']);
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _toggleFollow() async {
    if (!await requireLogin(context) || !mounted) return;
    try {
      final r = asMap(await Api.post('/app/follow', {'type': 'temple', 'id': widget.id}));
      setState(() {
        _following = r['following'] == true;
        _followers = asInt(r['followers_count']);
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Widget _action(IconData icon, String label, VoidCallback onTap, {bool active = false}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(shape: BoxShape.circle, color: active ? AppColors.saffron : AppColors.soft),
            child: Icon(icon, color: active ? Colors.white : AppColors.saffronDark),
          ),
          const SizedBox(height: 6),
          Text(tr(label), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    if (t == null) {
      return Scaffold(appBar: AppBar(), body: AsyncBody(loading: _error == null, error: _error, onRetry: _load, builder: () => const SizedBox()));
    }
    final youtubeId = t['youtube_id']?.toString();
    final isLive = t['is_live'] == true && youtubeId != null;
    final schedule = asMapList(t['schedule']);
    final poojas = asMapList(t['poojas']);
    final pandits = asMapList(t['pandits']).map(Astrologer.fromJson).toList();
    final cur = context.read<Session>().config.currency;
    final hours = [t['open_time'], t['close_time']].where((x) => x != null && x.toString().isNotEmpty).join(' - ');

    return Scaffold(
      appBar: AppBar(title: Text(t['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          if (isLive)
            Column(children: [
              YoutubeView(videoId: youtubeId),
              Container(
                width: double.infinity,
                color: AppColors.brown,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(children: [
                  const LiveBadge(),
                  const SizedBox(width: 8),
                  Text(tr('Live Darshan'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))
                ]),
              ),
            ])
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: PhotoGallery(
                images: asStrings(t['images']).isEmpty ? [if ((t['image'] ?? '').toString().isNotEmpty) t['image'].toString()] : asStrings(t['images']),
                height: 230,
                placeholderIcon: Icons.temple_hindu,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['name']?.toString() ?? '', style: AppText.display(size: 24)),
              const SizedBox(height: 4),
              Row(children: [
                if (t['deity'] != null)
                  Flexible(child: Text(t['deity'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted))),
                if (t['deity'] != null) const Text('  ·  ', style: TextStyle(color: AppColors.muted)),
                const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFB300)),
                Text(' ${t['rating']} ', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Text('· ${tr('{n} followers', {'n': compactCount(_followers)})}',
                    style: TextStyle(color: AppColors.saffronDark, fontWeight: FontWeight.w600, fontSize: 13)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              if (t['accepts_donation'] == true)
                _action(
                    Icons.volunteer_activism,
                    'Donate',
                    () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => DonationScreen(templeId: widget.id, templeName: t['name']?.toString(), image: t['image']?.toString())))),
              _action(_following ? Icons.favorite : Icons.favorite_border, _following ? 'Following' : 'Follow', _toggleFollow, active: _following),
              _action(Icons.local_fire_department, 'E-Pooja',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => EPoojaScreen(templeId: widget.id, title: t['name']?.toString())))),
              if (_directionsUrl(t) != null) _action(Icons.directions_outlined, 'Directions', () => openExternal(context, _directionsUrl(t)!)),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: _TempleInfoCard(t: t, hours: hours)),
          if (asStrings(t['facilities']).isNotEmpty) ...[
            const SectionHeader('Facilities'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in asStrings(t['facilities'])) Tag(f, icon: _facilityIcon(f), color: AppColors.info),
              ]),
            ),
          ],
          if (t['live_session'] != null) ...[
            const SectionHeader('Live Satsang'),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: LiveCardInline(item: asMap(t['live_session']))),
          ],
          if (schedule.isNotEmpty) ...[
            const SectionHeader("Today's Pooja"),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: schedule
                      .map((s) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(children: [
                              Icon(Icons.brightness_5_outlined, size: 18, color: AppColors.saffron),
                              const SizedBox(width: 10),
                              Expanded(child: Text(s['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text(s['time']?.toString() ?? '', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                            ]),
                          ))
                      .toList(),
                ),
              ),
            ),
          ],
          if (t['accepts_donation'] == true)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: InkWell(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => DonationScreen(templeId: widget.id, templeName: t['name']?.toString(), image: t['image']?.toString()))),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.saffron.withAlpha(80))),
                  child: Row(children: [
                    Icon(Icons.temple_hindu, size: 40, color: AppColors.saffron),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Make a Donation'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.saffronDark, fontSize: 16)),
                        Text(tr('Support the temple & get blessings'), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      ]),
                    ),
                    Icon(Icons.chevron_right, color: AppColors.saffronDark),
                  ]),
                ),
              ),
            ),
          if (t['accepts_donation'] == true && asMapList(t['recent_donors']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: AstroCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(children: [for (final d in asMapList(t['recent_donors']).take(3)) DonorFeedTile(item: d, dense: true)]),
              ),
            ),
          if (poojas.isNotEmpty) ...[
            const SectionHeader('Book E-Pooja'),
            ...poojas.map((p) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: PoojaTile(pooja: p, currency: cur))),
          ],
          if (pandits.isNotEmpty) ...[
            const SectionHeader('Pandits of this temple'),
            ...pandits.map((a) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: PanditCard(astrologer: a))),
          ],
          if ((t['description'] ?? '').toString().isNotEmpty) ...[
            const SectionHeader('About'),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(t['description'].toString(), style: const TextStyle(height: 1.55))),
          ],
        ]),
      ),
    );
  }
}

/// Google Maps directions: coordinates when the admin added them, else the maps link.
String? _directionsUrl(Map<String, dynamic> t) {
  if (t['lat'] != null && t['lon'] != null) return 'https://www.google.com/maps/dir/?api=1&destination=${t['lat']},${t['lon']}';
  final link = (t['map_url'] ?? '').toString();
  return link.isEmpty ? null : link;
}

IconData _facilityIcon(String f) {
  final s = f.toLowerCase();
  if (s.contains('park')) return Icons.local_parking;
  if (s.contains('prasad') || s.contains('food') || s.contains('bhojan')) return Icons.restaurant;
  if (s.contains('wheel')) return Icons.accessible;
  if (s.contains('water')) return Icons.water_drop_outlined;
  if (s.contains('shoe') || s.contains('locker') || s.contains('cloak')) return Icons.lock_outline;
  if (s.contains('toilet') || s.contains('wash')) return Icons.wc;
  if (s.contains('stay') || s.contains('dharamshala') || s.contains('room')) return Icons.hotel_outlined;
  return Icons.check_circle_outline;
}

/// Timings (open now / closed), timings note, address, directions and call.
class _TempleInfoCard extends StatelessWidget {
  final Map<String, dynamic> t;
  final String hours;

  const _TempleInfoCard({required this.t, required this.hours});

  @override
  Widget build(BuildContext context) {
    final open = t['open_now'];
    final address = [t['address'], t['city'], t['state']].where((x) => x != null && x.toString().isNotEmpty).join(', ');
    final phone = (t['phone'] ?? '').toString();
    final dir = _directionsUrl(t);
    return AstroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (hours.isNotEmpty)
          Row(children: [
            Icon(Icons.access_time, size: 20, color: AppColors.orange),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('Darshan')} $hours', style: const TextStyle(fontWeight: FontWeight.w600)),
                if ((t['timings_note'] ?? '').toString().isNotEmpty) Text(t['timings_note'].toString(), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ]),
            ),
            if (open != null) Tag(open == true ? 'Open now' : 'Closed now', color: open == true ? AppColors.green : AppColors.danger, icon: Icons.circle),
          ]),
        if (address.isNotEmpty) ...[
          if (hours.isNotEmpty) const Divider(height: 22),
          Row(children: [
            Icon(Icons.location_on_outlined, size: 20, color: AppColors.orange),
            const SizedBox(width: 10),
            Expanded(child: Text(address, style: const TextStyle(height: 1.35))),
          ]),
        ],
        if (dir != null || phone.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [
            if (dir != null)
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => openExternal(context, dir),
                  icon: const Icon(Icons.directions, size: 18),
                  label: Text(tr('Directions')),
                ),
              ),
            if (dir != null && phone.isNotEmpty) const SizedBox(width: 10),
            if (phone.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => openExternal(context, 'tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}'),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: Text(tr('Call temple')),
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}
