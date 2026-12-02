import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../actions.dart';
import '../../widgets/gallery.dart';
import '../../state.dart';
import '../../widgets/page.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'store_widgets.dart';

/// Bottom-tab "Store": search, banner, trust row, categories, best sellers, featured.
class StoreHomeScreen extends StatefulWidget {
  final bool embedded;

  const StoreHomeScreen({super.key, this.embedded = false});

  @override
  State<StoreHomeScreen> createState() => _StoreHomeScreenState();
}

class _StoreHomeScreenState extends State<StoreHomeScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/store'));
      AppState.instance.setCart(asInt(r['cart_count']));
      if (mounted) {
        setState(() {
          _d = r;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final cats = asMapList(d?['categories']);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          AstroHeader(
            showBack: !widget.embedded,
            title: 'Astrovani',
            titleAccent: 'Store',
            subtitle: 'Original & energized gemstones, rudraksha, puja items and more.',
            actions: [
              HeaderIcon(
                  icon: Icons.favorite_border,
                  onTap: () async {
                    if (await requireLogin(context) && context.mounted) push(context, const WishlistScreen());
                  }),
              const CartAction(),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              child: TypingSearchBar(
                elevated: true,
                hints: const ['Rudraksha', 'Gemstones', 'Crystal bracelet', 'Puja items', 'Shree Yantra', 'Karungali mala'],
                onTap: () => push(context, const StoreSearchScreen()),
                trailing: Padding(padding: const EdgeInsets.only(right: 10), child: Icon(Icons.shopping_bag_outlined, color: AppColors.orange, size: 20)),
              ),
            ),
          ),
          if (_error != null && d == null)
            EmptyView(
                icon: Icons.wifi_off,
                title: 'Could not load',
                subtitle: _error,
                action: SizedBox(width: 160, child: OutlinedButton(onPressed: _load, child: Text(tr('Try again')))))
          else if (d == null)
            const SkeletonList()
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 150,
                  child: NightSky(
                    wheelSize: 150,
                    child: Row(children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(tr('Original & Energized'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            Text(tr('Gemstones for a Brighter Future'), style: AppText.display(size: 19, color: AppColors.gold)),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 32,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 14)),
                                onPressed: cats.isEmpty ? null : () => push(context, ProductListScreen(category: cats.first)),
                                child: Text(tr('Shop Now →'), style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ]),
                        ),
                      ),
                      if (cats.isNotEmpty)
                        Padding(padding: const EdgeInsets.all(12), child: NetImage(cats.first['image']?.toString(), width: 110, height: 110, radius: 55)),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const TrustRow(),
            AstroSection('Shop by Category', onTap: () => push(context, const StoreCategoriesScreen())),
            SizedBox(
              height: 96,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: cats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => push(context, ProductListScreen(category: cats[i])),
                  child: SizedBox(
                    width: 68,
                    child: Column(children: [
                      NetImage(cats[i]['image']?.toString(), width: 62, height: 62, radius: 31),
                      const SizedBox(height: 4),
                      Text(tr(cats[i]['name'].toString()),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ),
            if (asMapList(d['featured']).isNotEmpty) ...[
              const AstroSection('Featured Products'),
              SizedBox(
                height: 268,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: asMapList(d['featured']).length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => SizedBox(width: 160, child: ProductCard(asMapList(d['featured'])[i])),
                ),
              ),
            ],
            AstroSection('Best Selling Products', onTap: () => push(context, const ProductListScreen(title: 'Best Sellers'))),
            ProductGrid(asMapList(d['bestsellers'])),
            const ShopAssurance(),
          ],
        ]),
      ),
    );
  }
}

/// "Product Categories" grid.
class StoreCategoriesScreen extends StatelessWidget {
  const StoreCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/store/categories'),
      builder: (context, d, reload) {
        final cats = asMapList(d['items']);
        return AstroPage(
          title: 'Product Categories',
          subtitle: 'Explore our wide range of authentic spiritual products.',
          actions: [HeaderIcon(icon: Icons.search, onTap: () => push(context, const StoreSearchScreen())), const CartAction()],
          onRefresh: reload,
          content: [
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 196),
              itemCount: cats.length,
              itemBuilder: (_, i) {
                final c = cats[i];
                final color = _hex(c['color']?.toString()) ?? AppColors.cream;
                return Material(
                  color: color,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => push(context, ProductListScreen(category: c)),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Center(child: NetImage(c['image']?.toString(), width: 80, height: 80, radius: 12)),
                        const SizedBox(height: 6),
                        Text(tr(c['name'].toString()), style: AppText.display(size: 14)),
                        Expanded(
                            child: Text(tr((c['subtitle'] ?? '').toString()),
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: AppColors.muted))),
                        Row(children: [
                          Expanded(
                              child: Text(tr('{n} Products', {'n': c['product_count']}),
                                  style: TextStyle(fontSize: 11, color: AppColors.orange, fontWeight: FontWeight.w600))),
                          const Icon(Icons.chevron_right, size: 18),
                        ]),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

Color? _hex(String? s) {
  if (s == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return null;
  return Color(int.parse('FF${s.substring(1)}', radix: 16));
}

/// Active product filters (shared by the list and the filter screen).
class ProductFilter {
  Set<int> categories;
  RangeValues? price;
  double? rating;
  Set<String> variants;
  Set<String> badges;
  Set<String> colors;
  Set<String> origins;

  ProductFilter({Set<int>? categories, this.price, this.rating, Set<String>? variants, Set<String>? badges, Set<String>? colors, Set<String>? origins})
      : categories = categories ?? {},
        variants = variants ?? {},
        badges = badges ?? {},
        colors = colors ?? {},
        origins = origins ?? {};

  ProductFilter copy() =>
      ProductFilter(categories: {...categories}, price: price, rating: rating, variants: {...variants}, badges: {...badges}, colors: {...colors}, origins: {...origins});

  int get count => categories.length + (price != null ? 1 : 0) + (rating != null ? 1 : 0) + variants.length + badges.length + colors.length + origins.length;

  Map<String, dynamic> get query => {
        'category': categories.isEmpty ? null : categories.join(','),
        'min': price?.start.round(),
        'max': price?.end.round(),
        'rating': rating,
        'variant': variants.isEmpty ? null : variants.join(','),
        'badge': badges.isEmpty ? null : badges.join(','),
        'color': colors.isEmpty ? null : colors.join(','),
        'origin': origins.isEmpty ? null : origins.join(','),
      };
}

/// Products of a category, best sellers, or search results — with filters and sort.
class ProductListScreen extends StatefulWidget {
  final Map<String, dynamic>? category;
  final String? query;
  final String? title;

  const ProductListScreen({super.key, this.category, this.query, this.title});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late final ProductFilter _f = ProductFilter(categories: widget.category == null ? {} : {asInt(widget.category!['id'])});
  String _sort = '';
  String? _variant;
  List<Map<String, dynamic>>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final q = {..._f.query, 'q': widget.query, 'sort': _sort};
      if (_variant != null) q['variant'] = _variant;
      final r = await Api.get('/app/products', query: q);
      AppState.instance.setCart(asInt(r['cart_count']));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _filters() async {
    final f = await push<ProductFilter>(context, StoreFilterScreen(initial: _f.copy()));
    if (f == null) return;
    setState(() {
      _f
        ..categories = f.categories
        ..price = f.price
        ..rating = f.rating
        ..variants = f.variants
        ..badges = f.badges
        ..colors = f.colors
        ..origins = f.origins;
    });
    _load();
  }

  Future<void> _pickSort() async {
    const sorts = {'': 'Popularity', 'price_low': 'Price: Low to High', 'price_high': 'Price: High to Low', 'rating': 'Customer Rating', 'newest': 'Newest First'};
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in sorts.entries)
            ListTile(title: Text(tr(e.value)), trailing: _sort == e.key ? Icon(Icons.check, color: AppColors.orange) : null, onTap: () => Navigator.pop(c, e.key)),
        ]),
      ),
    );
    if (v == null) return;
    setState(() => _sort = v);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final variants = <String>{
      for (final p in items ?? <Map<String, dynamic>>[])
        if ((p['variant'] ?? '').toString().isNotEmpty) p['variant'].toString()
    }.toList();
    final title = widget.query != null ? '"${widget.query}"' : (widget.category?['name']?.toString() ?? widget.title ?? 'Products');
    return AstroPage(
      title: title,
      subtitle: widget.query != null ? 'Search results' : widget.category?['subtitle']?.toString(),
      actions: [HeaderIcon(icon: Icons.search, onTap: () => push(context, const StoreSearchScreen())), const CartAction()],
      onRefresh: _load,
      content: [
        const SizedBox(height: 12),
        const TrustRow(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            Expanded(
                child: Text(items == null ? '' : tr('{n} Products', {'n': items.length}), style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), foregroundColor: AppColors.ink, side: const BorderSide(color: AppColors.line)),
              onPressed: _filters,
              icon: Badge(isLabelVisible: _f.count > 0, label: Text('${_f.count}'), child: const Icon(Icons.filter_alt_outlined, size: 18)),
              label: Text(tr('Filter')),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), foregroundColor: AppColors.ink, side: const BorderSide(color: AppColors.line)),
              onPressed: _pickSort,
              icon: const Icon(Icons.sort, size: 18),
              label: Text(tr('Sort By')),
            ),
          ]),
        ),
        if (variants.length > 1 || _variant != null)
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 6, 16, 2), children: [
              Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                      label: Text(tr('All')),
                      selected: _variant == null,
                      onSelected: (_) {
                        setState(() => _variant = null);
                        _load();
                      })),
              for (final v in variants)
                Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                        label: Text(v),
                        selected: _variant == v,
                        onSelected: (_) {
                          setState(() => _variant = v);
                          _load();
                        })),
            ]),
          ),
        const SizedBox(height: 8),
        if (items == null)
          const SkeletonList()
        else if (items.isEmpty)
          const EmptyView(icon: Icons.search_off, title: 'No products found', subtitle: 'Try a different search or clear the filters.')
        else
          ProductGrid(items),
      ],
    );
  }
}

/// "Filter": categories, price range, rating, type, certification, colour, origin.
class StoreFilterScreen extends StatefulWidget {
  final ProductFilter initial;

  const StoreFilterScreen({super.key, required this.initial});

  @override
  State<StoreFilterScreen> createState() => _StoreFilterScreenState();
}

class _StoreFilterScreenState extends State<StoreFilterScreen> {
  late ProductFilter _f = widget.initial;
  Map<String, dynamic>? _opts;

  @override
  void initState() {
    super.initState();
    Api.get('/app/store/filters').then((r) {
      if (mounted) setState(() => _opts = asMap(r));
    }).catchError((_) {});
  }

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 8), child: Text(tr(t), style: AppText.display(size: 16)));

  Widget _chips(List<String> values, Set<String> selected) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final v in values)
            FilterChip(
              label: Text(tr(v)),
              selected: selected.contains(v),
              onSelected: (on) => setState(() => on ? selected.add(v) : selected.remove(v)),
              selectedColor: AppColors.soft,
              checkmarkColor: AppColors.orange,
              showCheckmark: true,
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final o = _opts;
    final max = asDouble(o?['max_price'] ?? 50000);
    final range = _f.price ?? RangeValues(0, max);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Filter')),
        actions: [TextButton(onPressed: () => setState(() => _f = ProductFilter()), child: Text(tr('Clear All')))],
      ),
      body: o == null
          ? const SkeletonList()
          : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
              _title('Categories'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in asMapList(o['categories']))
                    FilterChip(
                      avatar: NetImage(c['image']?.toString(), width: 22, height: 22, radius: 11),
                      label: Text(tr(c['name'].toString())),
                      selected: _f.categories.contains(asInt(c['id'])),
                      onSelected: (on) => setState(() => on ? _f.categories.add(asInt(c['id'])) : _f.categories.remove(asInt(c['id']))),
                      selectedColor: AppColors.soft,
                    ),
                ]),
              ),
              _title('Price Range'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('${formatMoney(range.start)} – ${formatMoney(range.end)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              RangeSlider(values: range, min: 0, max: max, divisions: 50, onChanged: (v) => setState(() => _f.price = v)),
              _title('Rating'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, children: [
                  for (final r in [4.0, 3.0, 2.0, 1.0])
                    ChoiceChip(label: Text('${r.toInt()}★ & above'), selected: _f.rating == r, onSelected: (on) => setState(() => _f.rating = on ? r : null)),
                ]),
              ),
              if (asStrings(o['variants']).isNotEmpty) ...[_title('Type'), _chips(asStrings(o['variants']), _f.variants)],
              if (asStrings(o['badges']).isNotEmpty) ...[_title('Certification'), _chips(asStrings(o['badges']), _f.badges)],
              if (asStrings(o['colors']).isNotEmpty) ...[_title('Color'), _chips(asStrings(o['colors']), _f.colors)],
              if (asStrings(o['origins']).isNotEmpty) ...[_title('Origin'), _chips(asStrings(o['origins']), _f.origins)],
            ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, ProductFilter()), child: Text(tr('Reset')))),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: GradientButton('Apply Filters', onPressed: () => Navigator.pop(context, _f))),
          ]),
        ),
      ),
    );
  }
}

/// Store search: top searches, live suggestions, recent searches (saved on the phone).
class StoreSearchScreen extends StatefulWidget {
  const StoreSearchScreen({super.key});

  @override
  State<StoreSearchScreen> createState() => _StoreSearchScreenState();
}

class _StoreSearchScreenState extends State<StoreSearchScreen> {
  static const _key = 'store_recent_searches';
  final _c = TextEditingController();
  Timer? _t;
  List<String> _top = [];
  List<String> _suggest = [];
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _fetch('');
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _recent = p.getStringList(_key) ?? []);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _fetch(String q) async {
    try {
      final r = await Api.get('/app/store/suggest', query: {'q': q});
      if (mounted) {
        setState(() {
          _top = asStrings(r['top']);
          _suggest = asStrings(r['suggestions']);
        });
      }
    } catch (_) {}
  }

  Future<void> _go(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    _recent = [q, ..._recent.where((x) => x.toLowerCase() != q.toLowerCase())].take(8).toList();
    await p.setStringList(_key, _recent);
    if (mounted) push(context, ProductListScreen(query: q));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        AstroHeader(
          actions: const [CartAction()],
          bottomPadding: 16,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(children: [
              Expanded(
                child: TypingSearchBar(
                  controller: _c,
                  autofocus: true,
                  hints: const ['Rudraksha', 'Gemstones', 'Crystal bracelet', 'Puja items', 'Shree Yantra'],
                  onSubmitted: _go,
                  onChanged: (v) {
                    _t?.cancel();
                    _t = Timer(const Duration(milliseconds: 300), () => _fetch(v));
                    setState(() {});
                  },
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(style: ElevatedButton.styleFrom(minimumSize: const Size(80, 50)), onPressed: () => _go(_c.text), child: Text(tr('Search'))),
            ]),
          ),
        ),
        if (_c.text.trim().isNotEmpty)
          for (final s in _suggest)
            ListTile(leading: const Icon(Icons.search, color: AppColors.muted), title: Text(s), trailing: const Icon(Icons.north_west, size: 18), onTap: () => _go(s))
        else ...[
          const AstroSection('Top Searches'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 8, children: [for (final t in _top) ActionChip(label: Text(tr(t)), onPressed: () => _go(t))]),
          ),
          if (_recent.isNotEmpty) ...[
            AstroSection('Recent Searches', trailing: 'Clear All', onTap: () async {
              (await SharedPreferences.getInstance()).remove(_key);
              setState(() => _recent = []);
            }),
            for (final r in _recent)
              ListTile(
                leading: const Icon(Icons.history, color: AppColors.muted),
                title: Text(r),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () async {
                    setState(() => _recent.remove(r));
                    (await SharedPreferences.getInstance()).setStringList(_key, _recent);
                  },
                ),
                onTap: () => _go(r),
              ),
          ],
        ],
      ]),
    );
  }
}

/// Product page: gallery, price, badges, description, quantity, Add to Cart / Buy Now, related.
class ProductDetailScreen extends StatefulWidget {
  final int id;

  const ProductDetailScreen({super.key, required this.id});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Map<String, dynamic>? _p;
  int _qty = 1;
  bool _wish = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/products/${widget.id}'));
      if (mounted) {
        setState(() {
          _p = r;
          _wish = r['wishlisted'] == true;
        });
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) {
      return const Scaffold(
          body: Column(children: [
        AstroHeader(actions: [CartAction()]),
        Expanded(child: SkeletonList())
      ]));
    }
    final images = asStrings(p['images']);
    return Scaffold(
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        const AstroHeader(actions: [CartAction()], bottomPadding: 12),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
          child: PhotoGallery(
            images: images,
            height: 300,
            fit: BoxFit.contain,
            background: Colors.white,
            imagePadding: const EdgeInsets.fromLTRB(12, 12, 12, 26),
            placeholderIcon: Icons.diamond_outlined,
            overlays: [
              Positioned(
                top: 6,
                left: 6,
                child: IconButton(
                  tooltip: tr('Wishlist'),
                  onPressed: () async {
                    final v = await toggleWishlist(context, p);
                    if (v != null && mounted) setState(() => _wish = v);
                  },
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: Icon(_wish ? Icons.favorite : Icons.favorite_border, key: ValueKey(_wish), color: _wish ? AppColors.danger : AppColors.muted),
                  ),
                ),
              ),
              if (images.isNotEmpty)
                Positioned(
                  bottom: 6,
                  right: 10,
                  child: Row(children: [
                    const Icon(Icons.zoom_in, size: 15, color: AppColors.muted),
                    Text(' ${tr('Tap to zoom')}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                  ]),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p['name'].toString(), style: AppText.display(size: 22)),
            if ((p['subtitle'] ?? '').toString().isNotEmpty) Text(p['subtitle'].toString(), style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 6),
            Row(children: [
              RatingStars(asDouble(p['rating']), size: 16),
              const SizedBox(width: 6),
              Text('${asDouble(p['rating']).toStringAsFixed(1)} (${p['rating_count']} ${tr('reviews')})', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
            const SizedBox(height: 8),
            PriceRow(p, size: 22),
            Text(tr('Inclusive of all taxes'), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            const SizedBox(height: 10),
            ProductBadges(asStrings(p['badges']), max: 4),
            const SizedBox(height: 14),
            Row(children: [
              Text(tr('Quantity'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              _QtyStepper(qty: _qty, onChanged: (v) => setState(() => _qty = v)),
            ]),
            const SizedBox(height: 12),
            const TrustRow(),
            if ((p['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tr('Product Description'), style: AppText.display(size: 17)),
              const SizedBox(height: 6),
              Text(p['description'].toString(), style: const TextStyle(height: 1.55)),
            ],
            const SizedBox(height: 8),
            for (final (k, label) in [('variant', 'Type'), ('origin', 'Origin'), ('color', 'Color'), ('category', 'Category')])
              if ((p[k] ?? '').toString().isNotEmpty) KeyValueRow(label: label, value: p[k].toString()),
          ]),
        ),
        if (asMapList(p['related']).isNotEmpty) ...[
          const AstroSection('You may also like'),
          SizedBox(
            height: 268,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: asMapList(p['related']).length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => SizedBox(width: 160, child: ProductCard(asMapList(p['related'])[i])),
            ),
          ),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: p['in_stock'] == false ? null : () => addToCart(context, p, qty: _qty),
                icon: const Icon(Icons.add_shopping_cart),
                label: Text(tr('Add to Cart')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GradientButton('Buy Now',
                  onPressed: p['in_stock'] == false
                      ? null
                      : () async {
                          await addToCart(context, p, qty: _qty);
                          if (context.mounted && context.read<AppState>().cart > 0) push(context, const CartScreen());
                        }),
            ),
          ]),
        ),
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  final int qty;
  final ValueChanged<int> onChanged;

  const _QtyStepper({required this.qty, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(visualDensity: VisualDensity.compact, onPressed: qty > 1 ? () => onChanged(qty - 1) : null, icon: const Icon(Icons.remove, size: 18)),
        Text('$qty', style: const TextStyle(fontWeight: FontWeight.w700)),
        IconButton(visualDensity: VisualDensity.compact, onPressed: qty < 10 ? () => onChanged(qty + 1) : null, icon: const Icon(Icons.add, size: 18)),
      ]),
    );
  }
}
