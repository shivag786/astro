import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../actions.dart';
import '../../widgets/page.dart';
import '../astro/astrologers_screen.dart';

const _planetColors = {
  'Sun': Color(0xFFF59E0B),
  'Moon': Color(0xFF64748B),
  'Mars': Color(0xFFE5484D),
  'Mercury': Color(0xFF1F9D55),
  'Jupiter': Color(0xFFD99A1E),
  'Venus': Color(0xFFDB2777),
  'Saturn': Color(0xFF3B5BDB),
  'Rahu': Color(0xFF7C5CFC),
  'Ketu': Color(0xFF9F1239),
};

/// North Indian style chart. [houses]: [{house, sign, planets:[short]}] starting from house 1.
class NorthIndianChart extends StatelessWidget {
  final List<Map<String, dynamic>> houses;

  const NorthIndianChart({super.key, required this.houses});

  @override
  Widget build(BuildContext context) => AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _ChartPainter(houses)));
}

class _ChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> houses;

  _ChartPainter(this.houses);

  static const _centers = [
    Offset(.5, .25),
    Offset(.25, .1),
    Offset(.1, .25),
    Offset(.25, .5),
    Offset(.1, .75),
    Offset(.25, .9),
    Offset(.5, .75),
    Offset(.75, .9),
    Offset(.9, .75),
    Offset(.75, .5),
    Offset(.9, .25),
    Offset(.75, .1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final bg = Paint()..color = const Color(0xFFFFFAF2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)), bg);
    final line = Paint()
      ..color = AppColors.orange.withAlpha(170)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawRect(Offset.zero & size, line);
    canvas.drawLine(Offset.zero, Offset(w, w), line);
    canvas.drawLine(Offset(w, 0), Offset(0, w), line);
    final diamond = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w, w / 2)
      ..lineTo(w / 2, w)
      ..lineTo(0, w / 2)
      ..close();
    canvas.drawPath(diamond, line);

    for (final h in houses) {
      final i = asInt(h['house']) - 1;
      if (i < 0 || i > 11) continue;
      final c = Offset(_centers[i].dx * w, _centers[i].dy * w);
      final sign = TextPainter(
        text: TextSpan(text: '${h['sign']}', style: TextStyle(fontSize: w * .038, color: AppColors.muted, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      final planets = asStrings(h['planets']);
      final pText = TextPainter(
        text: TextSpan(
          children: [
            for (var k = 0; k < planets.length; k++)
              TextSpan(
                  text: '${planets[k]}${k < planets.length - 1 ? (k.isOdd ? '\n' : ' ') : ''}',
                  style: TextStyle(color: i == 0 && planets[k] == 'Asc' ? AppColors.danger : AppColors.orangeDark)),
          ],
          style: TextStyle(fontSize: w * .042, fontWeight: FontWeight.w800, height: 1.15),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: w * .22);
      final total = sign.height + (planets.isEmpty ? 0 : pText.height + 1);
      var y = c.dy - total / 2;
      sign.paint(canvas, Offset(c.dx - sign.width / 2, y));
      y += sign.height + 1;
      if (planets.isNotEmpty) pText.paint(canvas, Offset(c.dx - pText.width / 2, y));
    }
    // Ascendant marker in house 1
    final asc = TextPainter(
      text: TextSpan(text: 'Asc', style: TextStyle(fontSize: w * .034, color: AppColors.danger, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    asc.paint(canvas, Offset(w * .5 - asc.width / 2, w * .40));
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) => oldDelegate.houses != houses;
}

/// Kundli / Birth Chart result with tabs.
class KundliScreen extends StatefulWidget {
  final Map<String, dynamic> data;

  const KundliScreen({super.key, required this.data});

  @override
  State<KundliScreen> createState() => _KundliScreenState();
}

class _KundliScreenState extends State<KundliScreen> {
  int _tab = 0;

  Map<String, dynamic> get _k => widget.data;
  Map<String, dynamic> get _c => asMap(_k['chart']);

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final lagna = asMap(c['lagna']);
    final moon = asMap(c['moon_sign']);
    final date = DateTime.tryParse(_k['birth_date'].toString());
    return AstroPage(
      title: 'Kundli / Birth Chart',
      subtitle: 'Your personalized birth chart with detailed astrological analysis.',
      actions: const [WalletAction()],
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: AstroCard(
            child: Row(children: [
              Avatar(name: _k['name'].toString(), size: 58),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_k['name'].toString(), style: AppText.display(size: 18)),
                  _line(Icons.calendar_today_outlined, date == null ? '' : DateFormat('d MMM yyyy').format(date)),
                  _line(Icons.schedule, '${_k['birth_time']} (IST)'),
                  _line(Icons.place_outlined, _k['place'].toString()),
                ]),
              ),
              _signBox(moon['rashi'].toString(), moon['rashi_hi'].toString(), 'Moon Sign'),
              const SizedBox(width: 6),
              _signBox(lagna['rashi'].toString(), lagna['rashi_hi'].toString(), 'Ascendant'),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        SegmentTabs(
          labels: const ['Birth Chart', 'Planetary Positions', 'Dasha', 'Predictions', 'Remedies'],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 12),
        ...switch (_tab) {
          0 => _chartTab(),
          1 => _planetsTab(),
          2 => _dashaTab(),
          3 => _predictionsTab(),
          _ => _remediesTab(),
        },
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: GradientButton('Ask an Astrologer about your Kundli',
              icon: Icons.chat_bubble_outline, onPressed: () => push(context, const AstrologersScreen(skill: 'Vedic', title: 'Kundli Experts'))),
        ),
      ],
    );
  }

  Widget _line(IconData icon, String t) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Icon(icon, size: 13, color: AppColors.orange),
          const SizedBox(width: 4),
          Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
        ]),
      );

  Widget _signBox(String rashi, String hi, String label) => Container(
        width: 66,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
        child: Column(children: [
          Text(tr(rashi), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
          Text('($hi)', style: const TextStyle(fontSize: 10, color: AppColors.muted)),
          Text(tr(label), textAlign: TextAlign.center, style: TextStyle(fontSize: 9.5, color: AppColors.orangeDark)),
        ]),
      );

  List<Widget> _chartTab() {
    final c = _c;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _chartCard('Lagna Chart (North Indian Style)', asMapList(c['lagna_chart']))),
          const SizedBox(width: 10),
          Expanded(child: _chartCard('Rashi Chart (Moon Chart)', asMapList(c['rashi_chart']))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: AstroCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.description_outlined, color: AppColors.orange),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Kundli Summary'), style: AppText.display(size: 16)),
                const SizedBox(height: 4),
                Text(c['summary'].toString(), style: const TextStyle(height: 1.5, fontSize: 13)),
              ]),
            ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Row(children: [
          for (final p in asMapList(c['predictions']).take(4))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: FeatureTile(
                  icon: switch (p['icon']) { 'love' => Icons.favorite, 'career' => Icons.work, 'finance' => Icons.savings, _ => Icons.spa },
                  label: p['area'].toString(),
                  color: switch (p['icon']) { 'love' => AppColors.danger, 'career' => AppColors.info, 'finance' => AppColors.gold, _ => AppColors.green },
                  onTap: () => setState(() => _tab = 3),
                ),
              ),
            ),
        ]),
      ),
    ];
  }

  Widget _chartCard(String title, List<Map<String, dynamic>> houses) => AstroCard(
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
          const SizedBox(height: 6),
          NorthIndianChart(houses: houses),
        ]),
      );

  List<Widget> _planetsTab() {
    final c = _c;
    final av = asMap(c['ashtakavarga']);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Planetary Positions in Detail'), style: AppText.display(size: 16)),
            const SizedBox(height: 8),
            Table(
              columnWidths: const {0: FlexColumnWidth(2.3), 1: FlexColumnWidth(2.6), 2: FlexColumnWidth(2.6), 3: FlexColumnWidth(1.8), 4: FlexColumnWidth(1.1)},
              children: [
                _row(['Planet', 'Rashi (Sign)', 'Nakshatra', 'Degree', 'House'], header: true),
                for (final p in asMapList(c['planets']))
                  _row([
                    '${p['name']}${p['retrograde'] == true && p['name'] != 'Rahu' && p['name'] != 'Ketu' ? ' (R)' : ''}',
                    '${p['rashi']} (${p['rashi_hi']})',
                    '${p['nakshatra']} ${p['pada']}',
                    p['degree'].toString(),
                    '${p['house']}',
                  ], color: _planetColors[p['name']]),
              ],
            ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: AstroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(tr('Ashtakavarga'), style: AppText.display(size: 16))),
              Text('${tr('Sarva')}: ${av['total']}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            for (final p in asMapList(av['planets']))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(Icons.circle, size: 10, color: _planetColors[p['planet']]),
                  const SizedBox(width: 6),
                  SizedBox(width: 64, child: Text(tr(p['planet'].toString()), style: const TextStyle(fontSize: 12.5))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: asInt(p['score']) / 8,
                        minHeight: 8,
                        color: _planetColors[p['planet']],
                        backgroundColor: AppColors.line,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${p['score']}/8', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: AstroCard(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('House Details'), style: AppText.display(size: 16)),
            const SizedBox(height: 8),
            Table(children: [
              _row(['House', 'Rashi', 'Lord'], header: true),
              for (final h in asMapList(c['houses']))
                _row(['${h['house']}${h['house'] == 1 ? ' (Lagna)' : ''}', '${h['rashi']} (${h['rashi_hi']})', h['lord'].toString()]),
            ]),
          ]),
        ),
      ),
    ];
  }

  TableRow _row(List<String> cells, {bool header = false, Color? color}) => TableRow(
        decoration: BoxDecoration(color: header ? AppColors.cream : null, border: const Border(bottom: BorderSide(color: AppColors.line))),
        children: [
          for (var i = 0; i < cells.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
              child: Text(
                header ? tr(cells[i]) : cells[i],
                style: TextStyle(fontSize: 11.5, fontWeight: header || i == 0 ? FontWeight.w700 : FontWeight.w500, color: !header && i == 0 ? color : AppColors.ink),
              ),
            ),
        ],
      );

  List<Widget> _dashaTab() {
    final c = _c;
    final cur = asMap(c['current_dasha']);
    final next = asMap(c['next_dasha']);
    final f = DateFormat('MMM yyyy');
    String range(Map<String, dynamic> d) => d.isEmpty ? '' : '${f.format(DateTime.parse(d['start']))} – ${f.format(DateTime.parse(d['end']))}';
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(child: _dashaCard('Current Dasha', '${cur['lord'] ?? '—'} ${tr('Mahadasha')}', range(cur), AppColors.info)),
          const SizedBox(width: 10),
          Expanded(child: _dashaCard('Next Dasha', '${next['lord'] ?? '—'} ${tr('Mahadasha')}', range(next), AppColors.danger)),
        ]),
      ),
      const AstroSection('Vimshottari Dasha', padding: EdgeInsets.fromLTRB(16, 18, 16, 8)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AstroCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final d in asMapList(c['dashas']))
              ListTile(
                dense: true,
                leading: Icon(Icons.circle, size: 12, color: _planetColors[d['lord']]),
                title: Text('${d['lord']} ${tr('Mahadasha')}', style: TextStyle(fontWeight: d['lord'] == cur['lord'] ? FontWeight.w800 : FontWeight.w600)),
                subtitle: Text(range(d)),
                trailing: d['lord'] == cur['lord']
                    ? const StatusPill('upcoming', label: 'Running')
                    : Text('${d['years']} ${tr('yrs')}', style: const TextStyle(color: AppColors.muted)),
              ),
          ]),
        ),
      ),
    ];
  }

  Widget _dashaCard(String title, String lord, String range, Color color) => AstroCard(
        child: Row(children: [
          CircleAvatar(radius: 18, backgroundColor: color.withAlpha(26), child: Icon(Icons.nightlight_round, color: color, size: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
              Text(lord, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              Text(range, style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
            ]),
          ),
        ]),
      );

  List<Widget> _predictionsTab() => [
        for (final p in asMapList(_c['predictions']))
          AstroCard(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(switch (p['icon']) { 'love' => Icons.favorite, 'career' => Icons.work, 'finance' => Icons.savings, _ => Icons.spa },
                  color: switch (p['icon']) { 'love' => AppColors.danger, 'career' => AppColors.info, 'finance' => AppColors.gold, _ => AppColors.green }),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(p['area'].toString()), style: AppText.display(size: 16)),
                  const SizedBox(height: 4),
                  Text(p['text'].toString(), style: const TextStyle(height: 1.5, fontSize: 13)),
                ]),
              ),
            ]),
          ),
      ];

  List<Widget> _remediesTab() => [
        for (final r in asMapList(_c['remedies']))
          AstroCard(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.spa, color: _planetColors[r['planet']] ?? AppColors.orange),
                const SizedBox(width: 8),
                Expanded(child: Text(tr(r['planet'].toString()), style: AppText.display(size: 16))),
              ]),
              Text(tr(r['reason'].toString()), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 6),
              for (final item in asStrings(r['items']))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.check_circle, color: AppColors.green, size: 16),
                    const SizedBox(width: 6),
                    Expanded(child: Text(tr(item), style: const TextStyle(fontSize: 13))),
                  ]),
                ),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: NoteBox(kind: 'note', text: 'Gemstones should be worn only after consulting an astrologer.'),
        ),
      ];
}
