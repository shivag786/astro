import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../widgets/astro_cards.dart';
import '../../widgets/page.dart';

enum AstroListMode { search, online, recommended }

/// "Search Astrologer" / "Online Astrologers" / "Recommended Astrologers".
class AstrologersScreen extends StatefulWidget {
  final AstroListMode mode;
  final String? skill;
  final String? title;
  final bool autofocus;
  final bool embedded;

  const AstrologersScreen({super.key, this.mode = AstroListMode.search, this.skill, this.title, this.autofocus = false, this.embedded = false});

  @override
  State<AstrologersScreen> createState() => _AstrologersScreenState();
}

class _AstrologersScreenState extends State<AstrologersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Astrologer>? _items;
  String? _error;
  String? _skill;
  String? _language;
  String _sort = '';
  bool _onlineOnly = false;
  double? _maxPrice;
  double? _minRating;
  String? _gender;
  RangeValues? _exp;

  @override
  void initState() {
    super.initState();
    _skill = widget.skill;
    _onlineOnly = widget.mode == AstroListMode.online;
    if (widget.mode == AstroListMode.recommended) _sort = 'rating';
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/astrologers', query: {
        'q': _search.text.trim(),
        'skill': _skill,
        'language': _language,
        'online': _onlineOnly ? 1 : null,
        'sort': _sort,
        'max_price': _maxPrice?.round(),
        'min_rating': _minRating,
        'gender': _gender,
        'min_exp': _exp?.start.round(),
        'max_exp': _exp != null && _exp!.end < 30 ? _exp!.end.round() : null,
      });
      if (!mounted) return;
      setState(() {
        _items = asMapList(r['items']).map(Astrologer.fromJson).toList();
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  String get _title => switch (widget.mode) {
        AstroListMode.online => 'Online Astrologers',
        AstroListMode.recommended => 'Recommended',
        _ => widget.title ?? 'Search Astrologer',
      };

  static const _sortLabels = {
    '': 'Recommended',
    'rating': 'Top Rated',
    'price_low': 'Price: Low to High',
    'price_high': 'Price: High to Low',
    'experience': 'Most Experienced',
    'newest': 'Newest First',
  };

  static const _languages = ['Hindi', 'English', 'Sanskrit', 'Gujarati', 'Marathi', 'Bengali', 'Tamil', 'Telugu', 'Kannada', 'Malayalam', 'Punjabi', 'Odia', 'Urdu'];

  /// All filters in one sheet (opened from the filter icon in the search bar): the list itself stays clean.
  void _openFilters() async {
    var language = _language;
    var sort = _sort;
    var price = _maxPrice ?? 200;
    var rating = _minRating;
    var gender = _gender;
    var exp = _exp ?? const RangeValues(0, 30);
    var online = _onlineOnly;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(tr('Filter'), style: AppText.display(size: 21))),
                TextButton(
                  onPressed: () => set(() {
                    price = 200;
                    rating = null;
                    gender = null;
                    exp = const RangeValues(0, 30);
                    online = false;
                    language = null;
                    sort = widget.mode == AstroListMode.recommended ? 'rating' : '';
                  }),
                  child: Text(tr('Clear Filters')),
                ),
              ]),
              Text(tr('Sort by'), style: const TextStyle(fontWeight: FontWeight.w600)),
              Wrap(spacing: 8, children: [
                for (final e in _sortLabels.entries)
                  ChoiceChip(label: Text(tr(e.value)), selected: sort == e.key, onSelected: (_) => set(() => sort = e.key)),
              ]),
              const SizedBox(height: 6),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(tr('Available now')), value: online, onChanged: (v) => set(() => online = v)),
              Text(tr('Language'), style: const TextStyle(fontWeight: FontWeight.w600)),
              Wrap(spacing: 8, children: [
                for (final l in _languages)
                  ChoiceChip(label: Text(tr(l)), selected: language == l, onSelected: (on) => set(() => language = on ? l : null)),
              ]),
              const SizedBox(height: 10),
              Text('${tr('Price Range (₹/min)')}: ₹0 – ₹${price.round()}${price >= 200 ? '+' : ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
              Slider(value: price, min: 10, max: 200, divisions: 19, onChanged: (v) => set(() => price = v)),
              Text(tr('Rating'), style: const TextStyle(fontWeight: FontWeight.w600)),
              Wrap(spacing: 8, children: [
                for (final r in [4.5, 4.0, 3.5]) ChoiceChip(label: Text('$r ★ & above'), selected: rating == r, onSelected: (on) => set(() => rating = on ? r : null)),
              ]),
              const SizedBox(height: 10),
              Text('${tr('Experience')}: ${exp.start.round()} – ${exp.end.round()}${exp.end >= 30 ? '+' : ''} ${tr('years')}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              RangeSlider(values: exp, min: 0, max: 30, divisions: 30, onChanged: (v) => set(() => exp = v)),
              Text(tr('Gender'), style: const TextStyle(fontWeight: FontWeight.w600)),
              Wrap(spacing: 8, children: [
                for (final g in ['male', 'female'])
                  ChoiceChip(label: Text(tr(g == 'male' ? 'Male' : 'Female')), selected: gender == g, onSelected: (on) => set(() => gender = on ? g : null)),
              ]),
              const SizedBox(height: 16),
              GradientButton('Apply Filters', onPressed: () => Navigator.pop(c, true)),
            ]),
          ),
        ),
      ),
    );
    if (apply != true) return;
    setState(() {
      _maxPrice = price >= 200 ? null : price;
      _minRating = rating;
      _gender = gender;
      _exp = exp.start == 0 && exp.end >= 30 ? null : exp;
      _onlineOnly = online;
      _language = language;
      _sort = sort;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final online = items?.where((a) => a.online).length ?? 0;

    final header = AstroHeader(
      showBack: !widget.embedded,
      title: _title,
      titleAccent: widget.mode == AstroListMode.recommended ? 'Astrologers' : null,
      subtitle: switch (widget.mode) {
        AstroListMode.online => 'Talk to verified astrologers who are online now',
        AstroListMode.recommended => 'Carefully selected astrologers based on your interests and past activity.',
        _ => 'Find the right astrologer for your life\'s questions',
      },
      actions: const [WalletAction()],
    );

    final controls = [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: TypingSearchBar(
          controller: _search,
          autofocus: widget.autofocus,
          onChanged: _onSearch,
          hints: const ['Vedic astrology', 'Tarot reading', 'Love & relationship', 'Numerology', 'Hindi', 'Palmistry'],
          trailing: IconButton(tooltip: tr('Filters'), onPressed: _openFilters, icon: Icon(Icons.tune, color: AppColors.orange)),
        ),
      ),
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          _catChip(null, 'All', Icons.grid_view_rounded, AppColors.orange),
          _newChip(),
          for (final c in consultCategories) _catChip(c.skill, _shortLabel(c.label), c.icon, c.color),
        ]),
      ),
      if (items != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(children: [
            if (widget.mode == AstroListMode.online) const Icon(Icons.circle, color: AppColors.online, size: 10),
            if (widget.mode == AstroListMode.online) const SizedBox(width: 6),
            Expanded(
              child: Text(
                widget.mode == AstroListMode.online ? tr('{n} Astrologers Online Now', {'n': online}) : tr('{n} Astrologers Found', {'n': items.length}),
                style: AppText.display(size: 16),
              ),
            ),
          ]),
        ),
    ];

    Widget body;
    if (_error != null && items == null) {
      body = EmptyView(
          icon: Icons.wifi_off,
          title: 'Could not load',
          subtitle: _error,
          action: SizedBox(width: 160, child: OutlinedButton(onPressed: _load, child: Text(tr('Try again')))));
    } else if (items == null) {
      body = const SkeletonList();
    } else if (items.isEmpty) {
      body = const EmptyView(icon: Icons.person_search_outlined, title: 'No astrologers found', subtitle: 'Try changing the filters or search text.');
    } else if (widget.mode == AstroListMode.recommended) {
      body = GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 330),
        itemCount: items.length,
        itemBuilder: (_, i) => FadeSlideIn(index: i, child: AstroGridCard(items[i])),
      );
    } else {
      body = Column(children: [for (final (i, a) in items.indexed) FadeSlideIn(key: ValueKey(a.id), index: i, child: AstroListCard(a))]);
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [header, ...controls, body]),
      ),
    );
  }

  /// "Love & Relationship" -> "Love", "Career & Job" -> "Career" (chip row stays compact).
  static String _shortLabel(String label) {
    final first = label.split(RegExp(r'\s*(&|and)\s*')).first.trim();
    return first.isEmpty ? label : first;
  }

  /// "New": newest astrologers first (joined recently ones carry a "New" badge).
  Widget _newChip() => _chip(
        label: 'New',
        icon: Icons.fiber_new_outlined,
        color: AppColors.violet,
        on: _skill == null && _sort == 'newest',
        onTap: () {
          setState(() {
            _skill = null;
            _sort = 'newest';
          });
          _load();
        },
      );

  Widget _catChip(String? skill, String label, IconData icon, Color color) => _chip(
        label: label,
        icon: icon,
        color: color,
        on: _skill == skill && !(skill == null && _sort == 'newest'),
        onTap: () {
          setState(() {
            // Leaving the "New" chip also drops its newest-first order.
            if (_skill == null && _sort == 'newest') _sort = widget.mode == AstroListMode.recommended ? 'rating' : '';
            _skill = skill;
          });
          _load();
        },
      );

  Widget _chip({required String label, required IconData icon, required Color color, required bool on, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? AppColors.soft : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? AppColors.orange : AppColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 17, color: on ? AppColors.orange : color),
            const SizedBox(width: 6),
            Text(tr(label), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: on ? AppColors.orange : AppColors.ink)),
          ]),
        ),
      ),
    );
  }
}
