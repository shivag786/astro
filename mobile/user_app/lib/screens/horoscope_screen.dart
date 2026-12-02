import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../actions.dart';
import '../widgets/consult_fab.dart';
import '../widgets/page.dart';
import 'astro/astrologers_screen.dart';
import 'kundli/kundli_form_screen.dart';

const zodiacSigns = [
  ['aries', 'Aries', '♈'],
  ['taurus', 'Taurus', '♉'],
  ['gemini', 'Gemini', '♊'],
  ['cancer', 'Cancer', '♋'],
  ['leo', 'Leo', '♌'],
  ['virgo', 'Virgo', '♍'],
  ['libra', 'Libra', '♎'],
  ['scorpio', 'Scorpio', '♏'],
  ['sagittarius', 'Sagittarius', '♐'],
  ['capricorn', 'Capricorn', '♑'],
  ['aquarius', 'Aquarius', '♒'],
  ['pisces', 'Pisces', '♓'],
];

/// Sun sign from a birth date (tropical, as used for daily horoscopes).
String signFromDate(DateTime d) {
  final md = d.month * 100 + d.day;
  const edges = [
    [120, 'capricorn'],
    [219, 'aquarius'],
    [320, 'pisces'],
    [420, 'aries'],
    [521, 'taurus'],
    [621, 'gemini'],
    [722, 'cancer'],
    [823, 'leo'],
    [923, 'virgo'],
    [1023, 'libra'],
    [1122, 'scorpio'],
    [1222, 'sagittarius']
  ];
  for (final e in edges) {
    if (md < (e[0] as int)) return e[1] as String;
  }
  return 'capricorn';
}

class ZodiacBadge extends StatelessWidget {
  final String sign;
  final double size;

  const ZodiacBadge(this.sign, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final s = zodiacSigns.firstWhere((z) => z[0] == sign, orElse: () => zodiacSigns.first);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFFF0E2), border: Border.all(color: const Color(0xFFF8D6B3))),
      alignment: Alignment.center,
      child: Text(s[2], style: TextStyle(fontSize: size * .5, color: AppColors.orange)),
    );
  }
}

class HoroscopeScreen extends StatefulWidget {
  final bool embedded;
  final String? sign;

  const HoroscopeScreen({super.key, this.embedded = false, this.sign});

  @override
  State<HoroscopeScreen> createState() => _HoroscopeScreenState();
}

class _HoroscopeScreenState extends State<HoroscopeScreen> {
  static const _periods = ['daily', 'weekly', 'monthly', 'yearly'];
  int _period = 0;
  String _sign = 'aries';
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initSign();
  }

  Future<void> _initSign() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final birth = DateTime.tryParse(context.read<Session>().account['birth_date']?.toString() ?? '');
    setState(() => _sign = widget.sign ?? prefs.getString('my_sign') ?? (birth != null ? signFromDate(birth) : 'aries'));
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _d = null;
      _error = null;
    });
    try {
      final r = asMap(await Api.get('/app/horoscope/$_sign', query: {'period': _periods[_period]}));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _changeSign() async {
    final s = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Choose your sign'), style: AppText.display(size: 20)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: .85,
              children: [
                for (final z in zodiacSigns)
                  InkWell(
                    onTap: () => Navigator.pop(c, z[0]),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: z[0] == _sign ? AppColors.soft : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: z[0] == _sign ? AppColors.orange : AppColors.line),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(z[2], style: TextStyle(fontSize: 26, color: AppColors.orange)),
                        Text(tr(z[1]), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
    if (s == null) return;
    (await SharedPreferences.getInstance()).setString('my_sign', s);
    setState(() => _sign = s);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final z = zodiacSigns.firstWhere((x) => x[0] == _sign);
    return Scaffold(
      floatingActionButton: const ConsultFabBar(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: ConsultFabBar.bottomSpace), children: [
          AstroHeader(
            showBack: !widget.embedded,
            title: 'Horoscope',
            subtitle: _period == 0 ? 'Discover what the stars say about your life today.' : 'Plan ahead with celestial guidance.',
            actions: const [WalletAction()],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
            child: Row(children: [
              for (final (i, label, icon) in [
                (0, 'Daily Horoscope', Icons.today),
                (1, 'Weekly Horoscope', Icons.view_week_outlined),
                (2, 'Monthly Horoscope', Icons.calendar_month_outlined),
                (3, 'Yearly Horoscope', Icons.bar_chart)
              ])
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _period = i);
                      _load();
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _period == i ? AppColors.orange : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _period == i ? AppColors.orange : AppColors.line),
                      ),
                      child: Column(children: [
                        Icon(icon, size: 20, color: _period == i ? Colors.white : AppColors.muted),
                        const SizedBox(height: 3),
                        Text(tr(label),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: _period == i ? Colors.white : AppColors.ink)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              onTap: _changeSign,
              child: Row(children: [
                ZodiacBadge(_sign),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Text(tr(z[1]), style: AppText.display(size: 18)), const Icon(Icons.keyboard_arrow_down)]),
                    Text(d?['dates']?.toString() ?? '', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), foregroundColor: AppColors.ink, side: const BorderSide(color: AppColors.line)),
                  onPressed: _changeSign,
                  icon: const Icon(Icons.sync, size: 16),
                  label: Text(tr('Change Sign'), style: const TextStyle(fontSize: 12)),
                ),
              ]),
            ),
          ),
          if (_error != null)
            EmptyView(
                icon: Icons.wifi_off,
                title: 'Could not load',
                subtitle: _error,
                action: SizedBox(width: 160, child: OutlinedButton(onPressed: _load, child: Text(tr('Try again')))))
          else if (d == null)
            const SkeletonList()
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: NightSky(
                  wheelSize: 170,
                  wheelAlignment: const Alignment(1.3, -.6),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(['Today\'s Horoscope', 'Weekly Horoscope', 'Monthly Horoscope', 'Yearly Horoscope'][_period]),
                          style: AppText.display(size: 22, color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(_rangeLabel(d), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                      const SizedBox(height: 12),
                      Text(d['prediction'].toString(), style: const TextStyle(color: Colors.white, height: 1.5, fontSize: 14)),
                    ]),
                  ),
                ),
              ),
            ),
            if (_period == 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: AstroCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final day in asMapList(d['days']))
                      ListTile(
                        leading: Container(
                          width: 46,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10)),
                          child: Column(children: [
                            Text(DateFormat('EEE').format(DateTime.parse(day['date'])),
                                style: TextStyle(fontSize: 10.5, color: AppColors.orangeDark, fontWeight: FontWeight.w700)),
                            Text(DateFormat('d MMM').format(DateTime.parse(day['date'])), style: const TextStyle(fontSize: 10)),
                          ]),
                        ),
                        title: Text(tr(day['title'].toString()), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        subtitle: Text(tr(day['text'].toString()), style: const TextStyle(fontSize: 12)),
                      ),
                  ]),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.45,
                  children: [for (final a in asMapList(d['areas'])) _area(a)],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AstroCard(
                color: const Color(0xFFFFFAEE),
                borderColor: const Color(0xFFF6E3B8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.lightbulb, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Text(tr('Lucky Guide'), style: AppText.display(size: 16)),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    _lucky('Lucky Number', asMap(d['lucky'])['number'].toString()),
                    _lucky('Lucky Color', asMap(d['lucky'])['color'].toString()),
                    _lucky('Lucky Time', asMap(d['lucky'])['time'].toString()),
                  ]),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                Expanded(
                  child: GradientButton('Talk to Astrologer', icon: Icons.call, onPressed: () => push(context, const AstrologersScreen(mode: AstroListMode.online))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                    onPressed: () => push(context, const KundliFormScreen()),
                    icon: const Icon(Icons.brightness_7_outlined),
                    label: Text(tr('Free Kundli')),
                  ),
                ),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  String _rangeLabel(Map<String, dynamic> d) {
    final s = DateTime.parse(d['start']);
    final e = DateTime.parse(d['end']);
    return switch (_period) {
      0 => DateFormat('EEEE, d MMMM yyyy').format(s),
      1 => '${DateFormat('d MMM yyyy').format(s)} – ${DateFormat('d MMM yyyy').format(e)}',
      2 => DateFormat('MMMM yyyy').format(s),
      _ => DateFormat('yyyy').format(s),
    };
  }

  Widget _area(Map<String, dynamic> a) {
    final meta = {
      'love': [Icons.favorite, AppColors.danger],
      'career': [Icons.work, AppColors.info],
      'finance': [Icons.savings, AppColors.gold],
      'health': [Icons.spa, AppColors.green],
    };
    final m = meta[a['key']] ?? [Icons.star, AppColors.orange];
    // Score is out of 5 (3.0 – 5.0): shown as a percentage like "Love 80%".
    final pct = (asDouble(a['score']) / 5 * 100).round().clamp(0, 100);
    return AstroCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(m[0] as IconData, color: m[1] as Color, size: 20),
          const SizedBox(width: 6),
          Expanded(
              child: Text(tr(a['label'].toString()),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: m[1] as Color))),
          Text('$pct%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
        const SizedBox(height: 4),
        Expanded(child: Text(a['text'].toString(), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.35))),
        RatingStars(asDouble(a['score']), size: 14),
      ]),
    );
  }

  Widget _lucky(String label, String value) => Expanded(
        child: Column(children: [
          Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
          const SizedBox(height: 3),
          Text(tr(value), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ]),
      );
}
