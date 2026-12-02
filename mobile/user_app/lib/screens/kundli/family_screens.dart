import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../actions.dart';
import '../../widgets/astro_cards.dart';
import '../../widgets/page.dart';
import '../epooja_screen.dart';
import '../horoscope_screen.dart';
import '../store/product_screens.dart';
import 'kundli_form_screen.dart';
import 'kundli_screen.dart';

/// "Family Profiles": everyone in the family under one account, each with kundli, horoscope and recommendations.
class FamilyProfilesScreen extends StatefulWidget {
  const FamilyProfilesScreen({super.key});

  @override
  State<FamilyProfilesScreen> createState() => _FamilyProfilesScreenState();
}

class _FamilyProfilesScreenState extends State<FamilyProfilesScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/kundli'));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const KundliFormScreen(family: true)));
    if (saved == true) _load();
  }

  Future<void> _actions(Map<String, dynamic> p) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(p['name'].toString(), style: AppText.display(size: 19)), subtitle: Text('${tr(p['relation_label'].toString())} · ${p['sun_sign'] ?? ''}')),
          ListTile(leading: const Icon(Icons.auto_awesome), title: Text(tr('Personal recommendations')), onTap: () => Navigator.pop(c, 'rec')),
          ListTile(leading: const Icon(Icons.brightness_7_outlined), title: Text(tr('View kundli')), onTap: () => Navigator.pop(c, 'kundli')),
          ListTile(leading: const Icon(Icons.wb_sunny_outlined), title: Text(tr('Today\'s horoscope')), onTap: () => Navigator.pop(c, 'horoscope')),
          ListTile(leading: const Icon(Icons.edit_outlined), title: Text(tr('Edit details')), onTap: () => Navigator.pop(c, 'edit')),
          ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.danger),
              title: Text(tr('Remove'), style: const TextStyle(color: AppColors.danger)),
              onTap: () => Navigator.pop(c, 'delete')),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'rec':
        push(context, RecommendationsScreen(profileId: asInt(p['id']), name: p['name'].toString()));
      case 'kundli':
        try {
          final r = asMap(await Api.get('/app/kundli/${p['id']}'));
          if (mounted) push(context, KundliScreen(data: r));
        } on ApiException catch (e) {
          if (mounted) showSnack(context, e.message, error: true);
        }
      case 'horoscope':
        final sign = signKeyOf(p['birth_date']?.toString());
        push(context, HoroscopeScreen(sign: sign));
      case 'edit':
        final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => KundliFormScreen(profile: p)));
        if (saved == true) _load();
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(tr('Remove {name}?', {'name': p['name']})),
            content: Text(tr('Their saved kundli and details will be deleted.')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
              TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Remove')))
            ],
          ),
        );
        if (ok != true) return;
        try {
          await Api.post('/app/kundli/${p['id']}/delete');
          _load();
        } on ApiException catch (e) {
          if (mounted) showSnack(context, e.message, error: true);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().account;
    return AstroPage(
      title: 'Family Profiles',
      subtitle: 'Kundli, horoscope and guidance for everyone in your family.',
      onRefresh: _load,
      bottom: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: GradientButton('Add Family Member', icon: Icons.person_add_alt_1, onPressed: _add)),
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: _ProfileCard(
            name: me['name']?.toString() ?? '',
            relation: 'Me',
            sign: signLabelOf(me['birth_date']?.toString()),
            details: _birthLine(me['birth_date'], me['birth_time'], me['birth_place']),
            onTap: () => push(context, const RecommendationsScreen()),
          ),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: const TextStyle(color: AppColors.danger)))
        else if (_items == null)
          const SkeletonList()
        else if (_items!.isEmpty)
          const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: NoteBox(
                  kind: 'info',
                  icon: Icons.family_restroom,
                  text:
                      'Add your spouse, children or parents to see their kundli, daily horoscope and personal recommendations, and to share their birth details with an astrologer in chat.'))
        else
          for (final p in _items!)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _ProfileCard(
                name: p['name'].toString(),
                relation: p['relation_label']?.toString() ?? 'Other',
                sign: p['sun_sign']?.toString(),
                details: _birthLine(p['birth_date'], p['birth_time'], p['place']),
                extra: '${tr('Lagna')}: ${p['lagna']} · ${tr('Moon')}: ${p['moon_sign']}',
                onTap: () => _actions(p),
              ),
            ),
        const SizedBox(height: 90),
      ],
    );
  }
}

String _birthLine(dynamic date, dynamic time, dynamic place) {
  final d = DateTime.tryParse(date?.toString() ?? '');
  if (d == null) return tr('Birth details not added');
  return [DateFormat('d MMM yyyy').format(d), time, place].where((x) => x != null && x.toString().isNotEmpty).join(' · ');
}

class _ProfileCard extends StatelessWidget {
  final String name;
  final String relation;
  final String? sign;
  final String details;
  final String? extra;
  final VoidCallback onTap;

  const _ProfileCard({required this.name, required this.relation, required this.sign, required this.details, this.extra, required this.onTap});

  @override
  Widget build(BuildContext context) => AstroCard(
        onTap: onTap,
        child: Row(children: [
          Avatar(name: name.isEmpty ? '?' : name, size: 50),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                const SizedBox(width: 6),
                Tag(tr(relation)),
              ]),
              if (sign != null) Text(sign!, style: TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w600, fontSize: 12.5)),
              Text(details, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              if (extra != null) Text(extra!, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: AppColors.muted),
        ]),
      );
}

/// Sun-sign key (aries…pisces) for a birth date, matching the server.
String? signKeyOf(String? date) {
  final d = DateTime.tryParse(date ?? '');
  if (d == null) return null;
  final md = d.month * 100 + d.day;
  const edges = [
    (120, 'capricorn'),
    (219, 'aquarius'),
    (320, 'pisces'),
    (420, 'aries'),
    (521, 'taurus'),
    (621, 'gemini'),
    (722, 'cancer'),
    (823, 'leo'),
    (923, 'virgo'),
    (1023, 'libra'),
    (1122, 'scorpio'),
    (1222, 'sagittarius'),
    (1231, 'capricorn')
  ];
  for (final (edge, sign) in edges) {
    if (md < edge) return sign;
  }
  return 'capricorn';
}

String? signLabelOf(String? date) {
  final k = signKeyOf(date);
  return k == null ? null : k[0].toUpperCase() + k.substring(1);
}

/// "For You": zodiac profile, today's guidance, lucky things, remedy, and astrologers / products / poojas picked for the sign.
class RecommendationsScreen extends StatefulWidget {
  final int? profileId;
  final String? name;

  const RecommendationsScreen({super.key, this.profileId, this.name});

  @override
  State<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends State<RecommendationsScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/recommendations', query: {'profile_id': widget.profileId}));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return AstroPage(
      title: widget.profileId == null ? 'For You' : widget.name ?? 'For You',
      subtitle: 'Personal guidance based on the birth details.',
      onRefresh: _load,
      content: [
        if (_error != null)
          Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: const TextStyle(color: AppColors.danger)))
        else if (d == null)
          const SkeletonList()
        else if (d['needs_birth_details'] == true)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              const NoteBox(kind: 'info', icon: Icons.cake_outlined, text: 'Add your date, time and place of birth to get personal recommendations.'),
              const SizedBox(height: 12),
              GradientButton('Add Birth Details', icon: Icons.edit_outlined, onPressed: () => push(context, const KundliFormScreen())),
            ]),
          )
        else
          ..._content(d),
      ],
    );
  }

  List<Widget> _content(Map<String, dynamic> d) {
    final sign = asMap(d['sign']);
    final lucky = asMap(d['lucky']);
    final astros = asMapList(d['astrologers']).map(Astrologer.fromJson).toList();
    final products = asMapList(d['products']);
    final poojas = asMapList(d['poojas']);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: AppColors.royalGradient, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sign['label'].toString(), style: AppText.display(size: 24, color: AppColors.gold)),
            Text('${sign['dates']} · ${tr(sign['element'].toString())} · ${tr('ruled by {p}', {'p': sign['planet']})}',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 8),
            Text(tr(sign['traits'].toString()), style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 6),
            Text('${tr('Best match')}: ${asStrings(sign['best_matches']).join(', ')}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
      ),
      AstroSection("Today's Guidance", onTap: () => push(context, HoroscopeScreen(sign: sign['key']?.toString()))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(child: Text(asMap(d['today'])['prediction']?.toString() ?? '', style: const TextStyle(height: 1.5))),
      ),
      const AstroSection('Lucky For You'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.6,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final (icon, label, value) in [
              (Icons.palette_outlined, 'Colour', lucky['color']),
              (Icons.tag, 'Number', lucky['number']),
              (Icons.calendar_today_outlined, 'Day', lucky['day']),
              (Icons.diamond_outlined, 'Gemstone', lucky['gemstone']),
            ])
              AstroCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  Icon(icon, color: AppColors.orange, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                      Text(tr('$value'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
      ),
      const AstroSection('Mantra & Remedy'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d['mantra'].toString(), style: AppText.display(size: 17, color: AppColors.orangeDark)),
            const SizedBox(height: 6),
            Text(tr(d['remedy'].toString()), style: const TextStyle(height: 1.4)),
          ]),
        ),
      ),
      if (astros.isNotEmpty) ...[
        const AstroSection('Astrologers For You'),
        SizedBox(
          height: 252,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: astros.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => AstroMiniCard(astros[i]),
          ),
        ),
      ],
      if (products.isNotEmpty) ...[
        AstroSection('Recommended for ${sign['label'].toString().split(' ').first}'),
        SizedBox(
          height: 190,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final p = products[i];
              return SizedBox(
                width: 140,
                child: AstroCard(
                  padding: const EdgeInsets.all(8),
                  onTap: () => push(context, ProductDetailScreen(id: asInt(p['id']))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(10), child: NetImage(p['image']?.toString(), height: 100, width: double.infinity)),
                    const SizedBox(height: 6),
                    Text(p['name'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                    Text(formatMoney(asDouble(p['price'])), style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
                  ]),
                ),
              );
            },
          ),
        ),
      ],
      if (poojas.isNotEmpty) ...[
        AstroSection('Poojas For You', onTap: () => push(context, const EPoojaScreen())),
        for (final p in poojas)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: AstroCard(
              onTap: () => push(context, const EPoojaScreen()),
              child: Row(children: [
                Icon(Icons.local_fire_department_outlined, color: AppColors.orange),
                const SizedBox(width: 10),
                Expanded(child: Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600))),
                Text(formatMoney(asDouble(p['price'])), style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
      ],
      const SizedBox(height: 24),
    ];
  }
}
