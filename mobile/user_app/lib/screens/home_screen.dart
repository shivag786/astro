import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../widgets/astro_cards.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/consult_fab.dart';
import '../widgets/live_videos.dart';
import '../widgets/page.dart';
import 'astro/astrologers_screen.dart';
import 'astro/categories_screen.dart';
import 'community_screen.dart';
import 'engage/engage_screens.dart';
import 'donation_screen.dart';
import 'epooja_screen.dart';
import 'horoscope_screen.dart';
import 'kundli/family_screens.dart';
import 'kundli/kundli_form_screen.dart';
import 'live_screens.dart';
import 'mantra_screen.dart';
import 'premium_screen.dart';
import 'store/orders_screen.dart';
import 'temple_screens.dart';
import 'wallet/offers_screen.dart';
import 'wallet/wallet_screen.dart';
import 'profile/support_screens.dart';

/// Divine Services tiles (Mandir, E-Pooja, Live…) that the admin has not hidden at [place] ('home' or 'menu').
List<(IconData, String, Color, Widget)> divineServices(AppConfig cfg, String place) => [
      if (cfg.shows('temples', place)) (Icons.temple_hindu, 'Mandir', AppColors.orange, const TemplesScreen()),
      if (cfg.shows('epooja', place)) (Icons.local_fire_department, 'E-Pooja', AppColors.danger, const EPoojaScreen()),
      if (cfg.shows('live', place)) (Icons.live_tv, 'Live Darshan', AppColors.violet, const LiveListScreen()),
      if (cfg.shows('donation', place)) (Icons.volunteer_activism, 'Donation', AppColors.green, const DonationScreen()),
      if (cfg.shows('mantra', place)) (Icons.music_note, 'Mantra & Bhajan', AppColors.info, const MantraScreen()),
      if (cfg.shows('community', place)) (Icons.groups, 'Community', AppColors.goldDeep, const CommunityScreen()),
    ];

/// Tabs of MainShell (used by the drawer and home shortcuts).
class Tabs {
  static const home = 0, astrologers = 1, consultations = 2, store = 3, profile = 4;
}

class HomeScreen extends StatefulWidget {
  final void Function(int tab) onOpenTab;

  const HomeScreen({super.key, required this.onOpenTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  /// Astrologers live right now (from /app/live, temples left out).
  List<Map<String, dynamic>> _live = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadLive() async {
    try {
      final r = asMap(await Api.get('/app/live'));
      final items = asMapList(r['items']).where((x) => asMap(x['host'])['type'] == 'astrologer').toList();
      if (mounted) setState(() => _live = items);
    } on ApiException {
      // The live strip is optional: it stays hidden if this fails.
    }
  }

  Future<void> _load() async {
    _loadLive();
    try {
      final r = asMap(await Api.get('/app/astro-home'));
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

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good Morning' : (h < 17 ? 'Good Afternoon' : 'Good Evening');
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final d = _d;
    final top = asMapList(d?['top_astrologers']).map(Astrologer.fromJson).toList();
    final first = session.name.trim().isEmpty ? tr('Seeker') : session.name.split(' ').first;

    return Scaffold(
      drawer: AppDrawer(onOpenTab: widget.onOpenTab),
      floatingActionButton: ConsultFabBar(onChat: () => widget.onOpenTab(Tabs.astrologers)),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: ConsultFabBar.bottomSpace), children: [
          Builder(
            builder: (ctx) => AstroHeader(
              leading: IconButton(onPressed: () => Scaffold.of(ctx).openDrawer(), icon: const Icon(Icons.menu, color: Colors.white)),
              actions: const [WalletAction(), BellAction()],
              bottomPadding: 16,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(children: [
                  Row(children: [
                    Avatar(photo: session.account['photo']?.toString(), name: session.name, size: 42),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(_greeting), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        Text(first, style: AppText.display(size: 19, color: Colors.white)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  TypingSearchBar(
                    elevated: true,
                    hints: const ['Love astrologer', 'Career guidance', 'Kundli matching', 'Tarot reading', 'Vastu expert', 'Numerology', 'Marriage problems'],
                    onTap: () => push(context, const AstrologersScreen(autofocus: true)),
                    trailing: Padding(padding: const EdgeInsets.only(right: 10), child: Icon(Icons.auto_awesome, color: AppColors.orange, size: 20)),
                  ),
                ]),
              ),
            ),
          ),
          for (final w in _sections(context, session, top)) w,
        ]),
      ),
    );
  }

  /// Sections that need the home data from the server.
  static const _dataSections = {'top_astrologers', 'horoscope', 'store'};

  /// Order used when the server sends no home layout (same as HOME_SECTIONS in api/lib/cms.php).
  static const _defaultOrder = [
    'banners', 'services', 'free_banner', 'categories', 'today', 'top_astrologers', 'live_astrologers',
    'for_you', 'horoscope', 'store', 'services_grid', 'feedback', 'trust_badges',
  ];

  /// The home sections in the order and with the headings set in Admin → App Content → Home layout.
  List<Widget> _sections(BuildContext context, Session session, List<Astrologer> top) {
    final blocks = <String, List<Widget> Function()>{
      'banners': () => [
            if (asMapList(_d?['banners']).isNotEmpty)
              Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: BannerCarousel(banners: asMapList(_d!['banners'])))
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 160,
                    child: Stack(fit: StackFit.expand, children: [
                      brandArt(1),
                      const DecoratedBox(
                          decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF20B0D2C), Color(0xB30B0D2C), Color(0x110B0D2C)], stops: [0, .5, 1]))),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(tr('Talk to Verified'), style: AppText.display(size: 22, color: Colors.white)),
                          Text(tr('Astrologers'), style: AppText.display(size: 22, color: AppColors.gold)),
                          const SizedBox(height: 4),
                          SizedBox(
                              width: 190,
                              child: Text(tr('Get guidance for Love, Career, Health, Finance and more.'), style: const TextStyle(color: Colors.white70, fontSize: 11.5))),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 34,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  backgroundColor: AppColors.gold,
                                  foregroundColor: AppColors.night),
                              onPressed: () => widget.onOpenTab(Tabs.astrologers),
                              child: Text('${tr('Consult Now')} →', style: const TextStyle(fontSize: 12.5)),
                            ),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
      'free_banner': () => [
            if (_d?['free_chat'] == true)
              Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: FreeChatBanner(minutes: asInt(_d!['free_minutes']), onTap: () => widget.onOpenTab(Tabs.astrologers))),
          ],
      'live_astrologers': () {
        // Astrologers live right now first, then the admin's short videos.
        final items = [..._live, ...asMapList(_d?['live_videos'])];
        if (items.isEmpty) return const <Widget>[];
        return [
          AstroSection(session.config.sectionTitle('live_astrologers', 'Live Astrologers'), onTap: () => push(context, LiveVideosScreen(live: _live, videos: asMapList(_d?['live_videos'])))),
          SizedBox(
            height: 210,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => LiveAstroCard(items[i]),
            ),
          ),
        ];
      },
      'trust_badges': () => const [TrustBadges()],
      'services': () => [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
              child: Row(children: [
                for (final (icon, label, color, onTap) in [
                  (Icons.call, 'Audio Call Consultation', AppColors.violet, () => push(context, const AstrologersScreen(mode: AstroListMode.online))),
                  (Icons.chat_bubble, 'Chat Consultation', AppColors.danger, () => widget.onOpenTab(Tabs.astrologers)),
                  if (session.config.shows('appointment', 'home'))
                    (Icons.event_available, 'Book Appointment', AppColors.orange, () => push(context, const AstrologersScreen(mode: AstroListMode.recommended))),
                  if (session.config.shows('kundli', 'home'))
                    (Icons.description, 'Kundli & Reports', AppColors.info, () => push(context, const KundliFormScreen())),
                ])
                  Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FeatureTile(icon: icon, label: label, color: color, onTap: onTap))),
              ]),
            ),
          ],
      'categories': () => [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
              child: Row(children: [
                for (final c in consultCategories.take(6))
                  Expanded(
                      child: CircleCategory(icon: c.icon, label: c.label, color: c.color, onTap: () => push(context, AstrologersScreen(skill: c.skill, title: c.label)))),
                Expanded(
                    child: CircleCategory(icon: Icons.grid_view_rounded, label: 'More', color: AppColors.muted, onTap: () => push(context, const CategoriesScreen()))),
              ]),
            ),
          ],
      'today': () => const [TodaySection()],
      'top_astrologers': () => [
            AstroSection(session.config.sectionTitle('top_astrologers', 'Top Astrologers'),
                onTap: () => push(context, const AstrologersScreen(mode: AstroListMode.recommended))),
            SizedBox(
              height: 236,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: top.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => AstroMiniCard(top[i]),
              ),
            ),
          ],
      'for_you': () => [
            if (context.watch<Session>().loggedIn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: AstroCard(
                  onTap: () => push(context, const RecommendationsScreen()),
                  child: Row(children: [
                    Icon(Icons.auto_awesome, color: AppColors.gold),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('For You'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(tr('Your lucky colour, gemstone, mantra and astrologers picked for your sign'),
                            style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ]),
                ),
              ),
          ],
      'horoscope': () {
        final d = _d!;
        return [
          AstroSection(session.config.sectionTitle('horoscope', "Today's Horoscope"), onTap: () => push(context, const HoroscopeScreen())),
          SizedBox(
            height: 92,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: zodiacSigns.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final z = zodiacSigns[i];
                final mine = d['my_sign'] == z[0];
                return GestureDetector(
                  onTap: () => push(context, HoroscopeScreen(sign: z[0])),
                  child: Container(
                    width: 70,
                    decoration: BoxDecoration(
                      color: mine ? AppColors.soft : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: mine ? AppColors.orange : AppColors.line),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(z[2], style: TextStyle(fontSize: 26, color: AppColors.orange)),
                      Text(tr(z[1]), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      if (mine) Text(tr('Your sign'), style: TextStyle(fontSize: 9, color: AppColors.orangeDark)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ];
      },
      'store': () {
        final d = _d!;
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: AstroCard(
              color: const Color(0xFFFFF4E6),
              borderColor: const Color(0xFFF8DDBF),
              onTap: () => widget.onOpenTab(Tabs.store),
              child: Row(children: [
                if (asMapList(d['products']).isNotEmpty) NetImage(asMapList(d['products']).first['image']?.toString(), width: 76, height: 76, radius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Astrovani Store'), style: TextStyle(color: AppColors.orangeDark, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    Text(tr('Spiritual Products for a Better Life'), style: AppText.display(size: 16)),
                    Text(tr('Gemstones, Rudraksha, Yantra, Puja Items & More'), style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                  ]),
                ),
                SizedBox(
                  height: 34,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => widget.onOpenTab(Tabs.store),
                    child: Text(tr('Shop Now'), style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ]),
            ),
          ),
        ];
      },
      'services_grid': () {
        final tiles = divineServices(session.config, 'home');
        if (tiles.isEmpty) return const <Widget>[];
        return [
          AstroSection(session.config.sectionTitle('services_grid', 'Divine Services')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.25,
              children: [
                for (final (icon, label, color, page) in tiles)
                  Padding(padding: const EdgeInsets.all(4), child: FeatureTile(icon: icon, label: label, color: color, onTap: () => push(context, page))),
              ],
            ),
          ),
        ];
      },
      'feedback': () => const [HomeFeedbackBox()],
    };
    final out = <Widget>[];
    var waiting = false;
    for (final s in session.config.visibleSections(_defaultOrder.where(blocks.containsKey).toList())) {
      final key = s['key'].toString();
      if (_dataSections.contains(key) && _d == null) {
        if (!waiting) {
          waiting = true;
          out.add(_error != null
              ? EmptyView(
                  icon: Icons.wifi_off,
                  title: 'Could not load',
                  subtitle: _error,
                  action: SizedBox(width: 160, child: OutlinedButton(onPressed: _load, child: Text(tr('Try again')))))
              : const SkeletonList());
        }
        continue;
      }
      out.addAll(blocks[key]!());
    }
    return out;
  }
}

/// "Feedback to the Astrovani team" box on Home (saved like Profile → Send Feedback).
class HomeFeedbackBox extends StatefulWidget {
  const HomeFeedbackBox({super.key});

  @override
  State<HomeFeedbackBox> createState() => _HomeFeedbackBoxState();
}

class _HomeFeedbackBoxState extends State<HomeFeedbackBox> {
  final _msg = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msg.text.trim();
    if (text.isEmpty) {
      showSnack(context, tr('Please write your feedback first'), error: true);
      return;
    }
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _sending = true);
    try {
      final r = asMap(await Api.post('/app/feedback', {'message': text, 'context': 'home'}));
      if (!mounted) return;
      _msg.clear();
      FocusScope.of(context).unfocus();
      showSnack(context, r['message']?.toString() ?? tr('Thank you for your feedback! 🙏'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: AstroCard(
        color: const Color(0xFFFFFAF3),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(session.config.sectionTitle('feedback', 'Feedback'), style: AppText.display(size: 17)),
          const SizedBox(height: 2),
          Text(tr('Share your feedback to help us improve the app'), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 10),
          TextField(
            controller: _msg,
            minLines: 4,
            maxLines: 6,
            maxLength: 3000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: tr('Start typing here..'), counterText: '', filled: true, fillColor: Colors.white),
          ),
          const SizedBox(height: 10),
          Center(
            child: SizedBox(
              width: 200,
              child: GradientButton('Send Feedback', busy: _sending, height: 46, onPressed: _sending ? null : _send),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Side menu (PDF: profile header, premium card, all sections).
class AppDrawer extends StatelessWidget {
  final void Function(int tab) onOpenTab;

  const AppDrawer({super.key, required this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    void go(Widget w) {
      Navigator.pop(context);
      push(context, w);
    }

    void tab(int t) {
      Navigator.pop(context);
      onOpenTab(t);
    }

    final cfg = session.config;

    /// Menu entry [key] is shown when it is in the chosen menu (full / short) and its [feature] is not hidden in the menu.
    bool show(String key, [String? feature]) => cfg.menuShows(key) && (feature == null || cfg.shows(feature, 'menu'));
    final divine = divineServices(cfg, 'menu');

    Widget item(IconData icon, String label, Color color, VoidCallback onTap) => ListTile(
          dense: true,
          leading: Icon(icon, color: color, size: 21),
          title: Text(tr(label), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          trailing: const Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
          onTap: onTap,
        );

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(children: [
        NightSky(
          wheelSize: 160,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const BrandLogo(height: 38),
                const SizedBox(height: 14),
                InkWell(
                  onTap: () => tab(Tabs.profile),
                  child: Row(children: [
                    Avatar(photo: session.account['photo']?.toString(), name: session.name, size: 50),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(session.loggedIn ? (session.name.isEmpty ? tr('Astrovani User') : session.name) : tr('Guest'),
                            style: AppText.display(size: 17, color: Colors.white)),
                        Text('${tr(session.loggedIn ? 'View Profile' : 'Login / Sign up')} ›', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ]),
                    ),
                  ]),
                ),
                if (session.config.premiumEnabled) ...[
                  const SizedBox(height: 12),
                  Pressable(
                    child: GestureDetector(
                      onTap: () => go(const PremiumScreen()),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(12)),
                        child: Row(children: [
                          Icon(Icons.workspace_premium, color: AppColors.night),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(tr(session.account['is_premium'] == true ? 'Premium Member' : 'Go Premium – save on every order'),
                                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.night))),
                          Icon(Icons.chevron_right, color: AppColors.night),
                        ]),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            // Entries are keyed like MENU_ITEMS in api/lib/cms.php: the admin picks full or short menu
            // and can hide features (Admin → App Content → Features & menu).
            if (show('home')) item(Icons.home_outlined, 'Home', AppColors.orange, () => tab(Tabs.home)),
            if (show('astrologers')) item(Icons.call_outlined, 'Talk to Astrologers', AppColors.violet, () => tab(Tabs.astrologers)),
            if (show('chat')) item(Icons.chat_bubble_outline, 'Chat Consultation', AppColors.danger, () => go(const AstrologersScreen(mode: AstroListMode.online))),
            if (show('appointment', 'appointment'))
              item(Icons.event_available_outlined, 'Book Appointment', AppColors.orange, () => go(const AstrologersScreen(mode: AstroListMode.recommended))),
            if (show('horoscope', 'horoscope')) item(Icons.wb_sunny_outlined, 'Horoscope', AppColors.gold, () => go(const HoroscopeScreen())),
            if (show('kundli', 'kundli')) item(Icons.description_outlined, 'Kundli & Reports', AppColors.info, () => go(const KundliFormScreen())),
            if (show('categories', 'categories')) ...[
              if (!cfg.shortMenu)
                for (final c in consultCategories.take(5)) item(c.icon, c.label, c.color, () => go(AstrologersScreen(skill: c.skill, title: c.label))),
              item(Icons.grid_view_rounded, 'All Categories', AppColors.muted, () => go(const CategoriesScreen())),
            ],
            if (show('divine') && divine.isNotEmpty)
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  dense: true,
                  leading: Icon(Icons.temple_hindu_outlined, color: AppColors.orange, size: 21),
                  title: Text(tr('Divine Services'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  childrenPadding: const EdgeInsets.only(left: 16),
                  children: [for (final (icon, label, color, page) in divine) item(icon, label, color, () => go(page))],
                ),
              ),
            if (show('store', 'store')) item(Icons.storefront_outlined, 'Astrovani Store', AppColors.orange, () => tab(Tabs.store)),
            if (show('offers', 'offers')) item(Icons.local_offer_outlined, 'Offers & Coupons', AppColors.danger, () => go(const OffersScreen())),
            const Divider(),
            if (session.loggedIn) ...[
              if (show('orders', 'store')) item(Icons.shopping_bag_outlined, 'My Orders', AppColors.orange, () => go(const OrdersScreen())),
              if (show('wallet')) item(Icons.account_balance_wallet_outlined, 'My Wallet', AppColors.green, () => go(const WalletScreen())),
              if (show('wishlist', 'store')) item(Icons.favorite_border, 'My Wishlist', AppColors.danger, () => go(const WishlistScreen())),
              if (show('consultations')) item(Icons.history, 'My Consultations', AppColors.info, () => tab(Tabs.consultations)),
              const Divider(),
            ],
            if (show('settings')) item(Icons.settings_outlined, 'Settings', AppColors.muted, () => tab(Tabs.profile)),
            if (show('help')) item(Icons.support_agent, 'Help & Support', AppColors.green, () => go(const HelpSupportScreen())),
            if (show('about')) item(Icons.info_outline, 'About Astrovani', AppColors.info, () => go(const PageScreen('about'))),
            const SizedBox(height: 20),
          ]),
        ),
      ]),
    );
  }
}
