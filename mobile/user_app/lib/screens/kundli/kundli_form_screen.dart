import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../actions.dart';
import '../../widgets/page.dart';
import 'kundli_screen.dart';

/// Searchable birth place field (cities with coordinates from the API).
class PlaceField extends StatefulWidget {
  final String? initial;
  final void Function(Map<String, dynamic> place) onSelected;

  const PlaceField({super.key, this.initial, required this.onSelected});

  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  late final _c = TextEditingController(text: widget.initial);
  List<Map<String, dynamic>> _results = [];
  Timer? _t;
  Map<String, dynamic>? _picked;

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _search(String q) {
    _t?.cancel();
    _picked = null;
    _t = Timer(const Duration(milliseconds: 300), () async {
      if (q.trim().length < 2) {
        if (mounted) setState(() => _results = []);
        return;
      }
      try {
        final r = await Api.get('/app/places', query: {'q': q.trim()});
        if (mounted) setState(() => _results = asMapList(r['items']));
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      TextField(
        controller: _c,
        onChanged: _search,
        decoration: InputDecoration(
          hintText: tr('Enter the city where you were born'),
          prefixIcon: const Icon(Icons.place_outlined),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _c.clear();
                    setState(() => _results = []);
                  },
                  icon: const Icon(Icons.close, size: 18)),
        ),
      ),
      if (_picked != null)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF8DDBF))),
          child: Row(children: [
            Icon(Icons.location_on, color: AppColors.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_picked!['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${tr('Latitude')}: ${asDouble(_picked!['lat']).toStringAsFixed(4)}° | ${tr('Longitude')}: ${asDouble(_picked!['lon']).toStringAsFixed(4)}°',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ]),
            ),
          ]),
        ),
      for (final p in _results.take(6))
        ListTile(
          dense: true,
          leading: const Icon(Icons.location_city, color: AppColors.muted),
          title: Text(p['name'].toString()),
          onTap: () {
            _c.text = p['name'].toString();
            setState(() {
              _picked = p;
              _results = [];
            });
            widget.onSelected(p);
            FocusScope.of(context).unfocus();
          },
        ),
    ]);
  }
}

/// Relations for family profiles (same keys as the API).
const kRelations = {
  'self': 'Self',
  'spouse': 'Spouse',
  'son': 'Son',
  'daughter': 'Daughter',
  'father': 'Father',
  'mother': 'Mother',
  'brother': 'Brother',
  'sister': 'Sister',
  'grandparent': 'Grandparent',
  'friend': 'Friend',
  'other': 'Other'
};

/// "Generate Kundli": name, gender, date / time / place of birth, timezone.
/// Also adds a family member ([family]) or edits a saved profile ([profile]); those return `true` when saved.
class KundliFormScreen extends StatefulWidget {
  final Map<String, dynamic>? profile;
  final bool family;

  const KundliFormScreen({super.key, this.profile, this.family = false});

  @override
  State<KundliFormScreen> createState() => _KundliFormScreenState();
}

class _KundliFormScreenState extends State<KundliFormScreen> {
  final _name = TextEditingController();
  String _gender = 'male';
  DateTime? _date;
  TimeOfDay? _time;
  bool _unknownTime = false;
  Map<String, dynamic>? _place;
  double _tz = 5.5;
  String _relation = 'self';
  bool _busy = false;
  List<Map<String, dynamic>> _saved = [];

  bool get _editing => widget.profile != null;
  bool get _familyMode => widget.family || _editing;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    if (p != null) {
      _name.text = p['name']?.toString() ?? '';
      _gender = (p['gender'] ?? 'male').toString().toLowerCase();
      _date = DateTime.tryParse(p['birth_date']?.toString() ?? '');
      final pt = (p['birth_time'] ?? '').toString().split(':');
      if (pt.length >= 2) _time = TimeOfDay(hour: int.tryParse(pt[0]) ?? 12, minute: int.tryParse(pt[1]) ?? 0);
      _place = {'name': p['place'], 'lat': p['lat'], 'lon': p['lon'], 'tz': p['tz']};
      _tz = asDouble(p['tz'] ?? 5.5);
      _relation = p['relation']?.toString() ?? 'other';
      return;
    }
    if (widget.family) {
      _relation = 'spouse';
      return;
    }
    final a = context.read<Session>().account;
    _name.text = a['name']?.toString() ?? '';
    _gender = (a['gender'] ?? 'male').toString().toLowerCase();
    _date = DateTime.tryParse(a['birth_date']?.toString() ?? '');
    final t = (a['birth_time'] ?? '').toString().split(':');
    if (t.length >= 2) _time = TimeOfDay(hour: int.tryParse(t[0]) ?? 12, minute: int.tryParse(t[1]) ?? 0);
    _loadSaved();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    if (!context.read<Session>().loggedIn) return;
    try {
      final r = await Api.get('/app/kundli');
      if (mounted) setState(() => _saved = asMapList(r['items']));
    } catch (_) {}
  }

  Future<void> _generate() async {
    if (!await requireLogin(context) || !mounted) return;
    if (_name.text.trim().isEmpty || _date == null || _place == null || (!_unknownTime && _time == null)) {
      showSnack(context, tr('Please fill name, date, time and place of birth'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final t = _unknownTime ? null : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}';
      final r = asMap(await Api.post(_editing ? '/app/kundli/${widget.profile!['id']}' : '/app/kundli', {
        'name': _name.text.trim(),
        'relation': _relation,
        'gender': _gender,
        'birth_date': DateFormat('yyyy-MM-dd').format(_date!),
        'birth_time': t,
        'place': _place!['name'],
        'lat': _place!['lat'],
        'lon': _place!['lon'],
        'tz': _tz,
      }));
      if (!mounted) return;
      if (_familyMode) {
        showSnack(context, tr(_editing ? 'Profile updated' : 'Family member added'));
        Navigator.pop(context, true);
        return;
      }
      await push(context, KundliScreen(data: r));
      _loadSaved();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 8), child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    return AstroPage(
      title: _editing
          ? 'Edit Profile'
          : widget.family
              ? 'Add Family Member'
              : 'Generate Kundli',
      subtitle:
          _familyMode ? 'Birth details are used for their kundli, horoscope and recommendations.' : 'Enter your birth details to generate your personalized kundli.',
      content: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: NoteBox(
              kind: 'note',
              icon: Icons.auto_awesome,
              title: 'Your Kundli includes',
              text: 'Lagna Chart, Planetary Positions, Dasha, Predictions and Remedies based on Vedic Astrology.'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _label(_familyMode ? 'Relation' : 'This kundli is for'),
            DropdownButtonFormField<String>(
              initialValue: _relation,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.family_restroom)),
              items: [for (final e in kRelations.entries) DropdownMenuItem(value: e.key, child: Text(tr(e.value)))],
              onChanged: (v) => setState(() => _relation = v ?? 'other'),
            ),
            _label('Full Name'),
            TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(hintText: tr('Enter your full name'), prefixIcon: const Icon(Icons.person_outline))),
            _label('Gender'),
            Row(children: [
              for (final (g, icon) in [('male', Icons.male), ('female', Icons.female), ('other', Icons.transgender)])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        backgroundColor: _gender == g ? AppColors.soft : Colors.white,
                        foregroundColor: _gender == g ? AppColors.orange : AppColors.ink,
                        side: BorderSide(color: _gender == g ? AppColors.orange : AppColors.line),
                      ),
                      onPressed: () => setState(() => _gender = g),
                      icon: Icon(icon, size: 18),
                      label: Text(tr(g[0].toUpperCase() + g.substring(1))),
                    ),
                  ),
                ),
            ]),
            _label('Date of Birth'),
            InkWell(
              onTap: () async {
                final d = await showDatePicker(context: context, firstDate: DateTime(1900), lastDate: DateTime.now(), initialDate: _date ?? DateTime(1995, 1, 1));
                if (d != null) setState(() => _date = d);
              },
              child: InputDecorator(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.calendar_today_outlined), suffixIcon: Icon(Icons.event)),
                child: Text(_date == null ? tr('Select date of birth') : DateFormat('d MMM yyyy').format(_date!)),
              ),
            ),
            _label('Time of Birth'),
            Row(children: [
              Expanded(
                child: InkWell(
                  onTap: _unknownTime
                      ? null
                      : () async {
                          final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0));
                          if (t != null) setState(() => _time = t);
                        },
                  child: InputDecorator(
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.schedule)),
                    child: Text(_unknownTime ? '12:00 PM' : (_time == null ? tr('Select time') : _time!.format(context)),
                        style: TextStyle(color: _unknownTime ? AppColors.muted : AppColors.ink)),
                  ),
                ),
              ),
              Checkbox(value: _unknownTime, onChanged: (v) => setState(() => _unknownTime = v ?? false)),
              Flexible(child: Text(tr('I don\'t know exact time'), style: const TextStyle(fontSize: 12))),
            ]),
            _label('Place of Birth'),
            PlaceField(
                initial: widget.profile?['place']?.toString(),
                onSelected: (p) => setState(() {
                      _place = p;
                      _tz = asDouble(p['tz']);
                    })),
            _label('Time Zone'),
            DropdownButtonFormField<double>(
              initialValue: _tz,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.public)),
              items: [
                for (final tz in const [5.5, 5.75, 4.0, 0.0, 1.0, 3.0, 8.0, 10.0, -5.0, -8.0])
                  DropdownMenuItem(
                      value: tz,
                      child: Text(tz == 5.5
                          ? 'IST (GMT +5:30)'
                          : 'GMT ${tz >= 0 ? '+' : ''}${tz.toString().replaceAll('.5', ':30').replaceAll('.75', ':45').replaceAll('.0', ':00')}'))
              ],
              onChanged: (v) => setState(() => _tz = v ?? 5.5),
            ),
            const SizedBox(height: 18),
            GradientButton(
                _editing
                    ? 'Save Changes'
                    : widget.family
                        ? 'Add Family Member'
                        : 'Generate Kundli',
                icon: Icons.auto_awesome,
                busy: _busy,
                onPressed: _generate),
            const SizedBox(height: 12),
            const NoteBox(
                kind: 'info',
                icon: Icons.verified_user_outlined,
                text: 'Your information is safe and secure. We use it only to generate your kundli and astrological insights.'),
            if (_saved.isNotEmpty && !_familyMode) ...[
              _label('My Kundlis'),
              for (final k in _saved)
                AstroCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  onTap: () async {
                    try {
                      final r = asMap(await Api.get('/app/kundli/${k['id']}'));
                      if (context.mounted) push(context, KundliScreen(data: r));
                    } on ApiException catch (e) {
                      if (context.mounted) showSnack(context, e.message, error: true);
                    }
                  },
                  child: Row(children: [
                    CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.brightness_7_outlined, color: AppColors.orange)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(k['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${k['birth_date']} • ${k['birth_time']} • ${k['place']}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                        Text('${tr('Lagna')}: ${k['lagna']} • ${tr('Moon')}: ${k['moon_sign']}', style: TextStyle(color: AppColors.orangeDark, fontSize: 11.5)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ]),
                ),
            ],
          ]),
        ),
      ],
    );
  }
}
