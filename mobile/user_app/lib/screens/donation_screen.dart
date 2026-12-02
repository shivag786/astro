import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import '../widgets/page.dart';
import '../widgets/seva_widgets.dart';
import 'bookings_screen.dart';

/// Donations: categories (Anna Daan, Gau Seva…) as aligned cards with progress, recent donor activity, my donations.
/// [templeId] shows that temple's categories first and its donor activity.
class DonationScreen extends StatefulWidget {
  final int? templeId;
  final String? templeName;
  final String? image;

  const DonationScreen({super.key, this.templeId, this.templeName, this.image});

  @override
  State<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends State<DonationScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/seva', query: {'temple_id': widget.templeId}));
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

  Future<void> _open(Map<String, dynamic> category) async {
    final done = await push<bool>(context, DonateScreen(category: category, templeId: widget.templeId, templeName: widget.templeName, home: _d!));
    if (done == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final cats = d == null ? const <Map<String, dynamic>>[] : asMapList(d['categories']);
    final feed = d == null ? const <Map<String, dynamic>>[] : asMapList(d['feed']);
    final mine = asMap(d?['mine']);
    final month = asMap(d?['month']);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          AstroHeader(
            title: widget.templeName == null ? 'Donate &' : 'Support',
            titleAccent: widget.templeName ?? 'Seva',
            subtitle: (d?['note'] ?? '').toString().isNotEmpty ? d!['note'].toString() : 'Your seva feeds devotees, cares for cows and keeps temples shining.',
            actions: const [WalletAction()],
            child: month.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Row(children: [
                      _stat(formatMoney(asDouble(month['raised'])), 'raised this month'),
                      const SizedBox(width: 10),
                      _stat(compactCount(asInt(month['donors'])), 'devotees donated'),
                    ]),
                  ),
          ),
          if (d == null)
            LoadingOrError(
                error: _error,
                onRetry: () {
                  setState(() => _error = null);
                  _load();
                },
                loading: const SkeletonList(count: 4, itemHeight: 120, avatar: false))
          else ...[
            const AstroSection('Choose a cause'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cats.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 196),
                itemBuilder: (_, i) => FadeSlideIn(index: i, child: _CategoryCard(c: cats[i], onTap: () => _open(cats[i]))),
              ),
            ),
            if (context.watch<Session>().loggedIn && mine.isNotEmpty && asInt(mine['count']) > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: AstroCard(
                  onTap: () => push(context, const BookingsScreen(initialTab: 1)),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.receipt_long, color: AppColors.orange)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('My donations & receipts'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(tr('{n} donations · {amount} in total', {'n': mine['count'], 'amount': formatMoney(asDouble(mine['total']))}),
                            style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ]),
                ),
              ),
            if (d['feed_enabled'] == true) ...[
              AstroSection('Recent seva', trailing: feed.isEmpty ? null : 'See all', onTap: () => push(context, DonorActivityScreen(templeId: widget.templeId))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AstroCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: feed.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(tr('Be the first to offer seva 🙏'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)))
                      : Column(children: [for (final (i, f) in feed.take(6).indexed) FadeSlideIn(index: i, child: DonorFeedTile(item: f))]),
                ),
              ),
            ],
            const SizedBox(height: 18),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _TrustRow()),
          ],
        ]),
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(22), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: AppText.display(size: 18, color: AppColors.gold)),
            Text(tr(label), style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
          ]),
        ),
      );
}

/// Equal-height category card: picture / emoji, name, short text, progress to the goal.
class _CategoryCard extends StatelessWidget {
  final Map<String, dynamic> c;
  final VoidCallback onTap;

  const _CategoryCard({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final progress = c['progress'] == null ? null : asDouble(c['progress']);
    final image = (c['image'] ?? '').toString();
    return AstroCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 82,
          width: double.infinity,
          child: Stack(fit: StackFit.expand, children: [
            image.isNotEmpty
                ? NetImage(image, radius: 0)
                : Container(
                    decoration:
                        BoxDecoration(gradient: LinearGradient(colors: [AppColors.goldLight, AppColors.cream], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                    alignment: Alignment.center,
                    child: Text(c['icon']?.toString() ?? '🙏', style: const TextStyle(fontSize: 40)),
                  ),
            if (c['is_featured'] == true) Positioned(left: 8, top: 8, child: Tag('Featured', color: AppColors.orange, solid: true)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              const SizedBox(height: 2),
              Expanded(
                child: Text(c['description']?.toString() ?? '',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.3)),
              ),
              if (progress != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: AppColors.soft, color: AppColors.green),
                  ),
                ),
                const SizedBox(height: 4),
                Text(tr('{raised} of {goal}', {'raised': formatMoney(asDouble(c['raised'])), 'goal': formatMoney(asDouble(c['goal']))}),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              ] else
                Text(tr('{n} devotees', {'n': compactCount(asInt(c['donors']))}),
                    style: TextStyle(fontSize: 11.5, color: AppColors.orangeDark, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String text) => Expanded(
          child: Column(children: [
            Icon(icon, size: 22, color: AppColors.green),
            const SizedBox(height: 4),
            Text(tr(text), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
          ]),
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      item(Icons.verified_user_outlined, '100% safe & secure'),
      item(Icons.receipt_long_outlined, 'Instant receipt'),
      item(Icons.visibility_off_outlined, 'Donate anonymously'),
    ]);
  }
}

/// Donate to one category: amount, message, privacy, payment.
class DonateScreen extends StatefulWidget {
  final Map<String, dynamic> category;
  final Map<String, dynamic> home;
  final int? templeId;
  final String? templeName;

  const DonateScreen({super.key, required this.category, required this.home, this.templeId, this.templeName});

  @override
  State<DonateScreen> createState() => _DonateScreenState();
}

class _DonateScreenState extends State<DonateScreen> {
  late final List<int> _amounts = (widget.category['amounts'] as List? ?? const []).map(asInt).where((a) => a > 0).toList();
  late int? _amount = _amounts.length > 1 ? _amounts[1] : (_amounts.isEmpty ? null : _amounts.first);
  final _custom = TextEditingController();
  final _message = TextEditingController();
  String _privacy = 'public';
  PayMethod _method = PayMethod.online;
  bool _busy = false;
  late final double _balance = asDouble(widget.home['wallet_balance']);

  @override
  void initState() {
    super.initState();
    if (_balance >= (_amount ?? 0) && _balance > 0) _method = PayMethod.wallet;
  }

  @override
  void dispose() {
    _custom.dispose();
    _message.dispose();
    super.dispose();
  }

  int? get _value => _custom.text.trim().isNotEmpty ? int.tryParse(_custom.text.trim()) : _amount;

  Future<void> _donate() async {
    final v = _value;
    if (v == null || v < 1) {
      showSnack(context, tr('Please choose or enter an amount'), error: true);
      return;
    }
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/donations', {
        'amount': v,
        'category_id': widget.category['id'],
        'temple_id': widget.templeId,
        'privacy': _privacy,
        'message': _message.text.trim(),
        'payment_method': _method.name,
      }));
      if (!mounted) return;
      final status = await finishPayment(context, r);
      if (!mounted) return;
      final id = asInt(asMap(r['donation'])['id']);
      if (status == 'failed') {
        showSnack(context, tr('Payment failed. You can try again from My donations.'), error: true);
        return;
      }
      HapticFeedback.mediumImpact();
      await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DonationReceiptScreen(id: id, justDonated: true)));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.paymentRequired) {
        setState(() => _method = PayMethod.online);
        showSnack(context, e.message, error: true);
      } else {
        showSnack(context, e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final value = _value ?? 0;
    final privacy = asMapList(widget.home['privacy_options']);
    return Scaffold(
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        AstroHeader(title: c['name']?.toString() ?? 'Seva', subtitle: c['description']?.toString(), compact: true, actions: const [WalletAction()]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.templeName != null) ...[Tag(widget.templeName!, icon: Icons.temple_hindu, color: AppColors.green), const SizedBox(height: 12)],
            Text(tr('Choose amount'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.7,
              children: [
                for (final a in _amounts)
                  Pressable(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _amount = a;
                        _custom.clear();
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _amount == a && _custom.text.isEmpty ? AppColors.orange : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _amount == a && _custom.text.isEmpty ? AppColors.orange : AppColors.line),
                        ),
                        child: Text(formatMoney(a),
                            style: TextStyle(fontWeight: FontWeight.w700, color: _amount == a && _custom.text.isEmpty ? Colors.white : AppColors.ink)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _custom,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr('Or enter another amount'), prefixText: '₹ '),
            ),
            const SizedBox(height: 12),
            TextField(controller: _message, maxLength: 200, decoration: InputDecoration(labelText: tr('Prayer / message (optional)'), counterText: '')),
            const SizedBox(height: 16),
            Text(tr('On the public donor list'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            RadioGroup<String>(
              groupValue: _privacy,
              onChanged: (v) => setState(() => _privacy = v ?? _privacy),
              child: Column(children: [
                for (final o in privacy)
                  RadioListTile<String>(
                    value: o['key'].toString(),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr(o['label'].toString())),
                    secondary: Icon(switch (o['key']) { 'public' => Icons.public, 'hide_amount' => Icons.badge_outlined, _ => Icons.visibility_off_outlined },
                        color: AppColors.muted),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            PayMethodPicker(value: _method, onChanged: (m) => setState(() => _method = m), amount: value.toDouble(), balance: _balance),
          ]),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: GradientButton(
            value > 0 ? tr('Donate {amount}', {'amount': formatMoney(value)}) : 'Donate',
            icon: Icons.volunteer_activism,
            busy: _busy,
            onPressed: value > 0 && !(_method == PayMethod.wallet && _balance + .001 < value) ? _donate : null,
          ),
        ),
      ),
    );
  }
}

/// Thank-you + receipt: number, amount, cause, privacy, share, printable PDF page.
class DonationReceiptScreen extends StatefulWidget {
  final int id;
  final bool justDonated;

  const DonationReceiptScreen({super.key, required this.id, this.justDonated = false});

  @override
  State<DonationReceiptScreen> createState() => _DonationReceiptScreenState();
}

class _DonationReceiptScreenState extends State<DonationReceiptScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/donations/${widget.id}'));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _pay() async {
    try {
      final r = asMap(await Api.post('/app/donations/${widget.id}/pay', {'payment_method': 'online'}));
      if (!mounted) return;
      await finishPayment(context, r);
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return Scaffold(appBar: AppBar(), body: LoadingOrError(error: _error, onRetry: _load));
    }
    final paid = d['payment_status'] == 'paid';
    final cat = asMap(d['category']);
    final receiptUrl = d['receipt_url']?.toString();
    return Scaffold(
      appBar: AppBar(title: Text(tr(paid ? 'Donation receipt' : 'Donation'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.justDonated && paid) ...[
          const ResultHero(success: true, title: 'Thank you for your seva 🙏', message: 'May your offering bring peace and blessings to you and your family.'),
          const SizedBox(height: 16),
        ],
        FadeSlideIn(
          child: SectionCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(gradient: AppColors.nightGradient, borderRadius: const BorderRadius.vertical(top: Radius.circular(18))),
                child: Column(children: [
                  Text(tr(paid ? 'DONATION RECEIPT' : 'PAYMENT PENDING'),
                      style: TextStyle(color: AppColors.gold, letterSpacing: 2, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(formatMoney(asDouble(d['amount'])), style: AppText.display(size: 34, color: Colors.white)),
                  if (paid) Text(d['receipt_no']?.toString() ?? '', style: const TextStyle(color: Colors.white70)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  KeyValueRow(label: 'Towards', value: '${cat['icon'] ?? ''} ${cat['name'] ?? d['purpose'] ?? ''}'.trim()),
                  if (d['temple_name'] != null) KeyValueRow(label: 'Temple', value: d['temple_name'].toString()),
                  KeyValueRow(label: 'Donor', value: d['donor_name']?.toString() ?? ''),
                  KeyValueRow(label: 'Date', value: fullDate(asDate(d['paid_at'] ?? d['created_at']))),
                  KeyValueRow(label: 'Paid with', value: tr(switch (d['method']) { 'wallet' => 'Wallet', 'online' => 'Online', _ => 'UPI' })),
                  KeyValueRow(
                      label: 'Public list', value: tr(switch (d['privacy']) { 'anonymous' => 'Anonymous', 'hide_amount' => 'Name only', _ => 'Name and amount' })),
                  KeyValueRow(
                    label: 'Status',
                    value: tr(switch (d['payment_status']) { 'paid' => 'Paid', 'submitted' => 'Under verification', 'failed' => 'Failed', _ => 'Pending' }),
                    valueColor: paid ? AppColors.green : AppColors.goldDeep,
                    bold: true,
                  ),
                  if ((d['message'] ?? '').toString().isNotEmpty) ...[
                    const Divider(),
                    Align(alignment: Alignment.centerLeft, child: Text('“${d['message']}”', style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.muted))),
                  ],
                  if ((d['receipt_note'] ?? '').toString().isNotEmpty && paid) ...[
                    const SizedBox(height: 10),
                    Text(d['receipt_note'].toString(), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        if (paid && receiptUrl != null) ...[
          GradientButton('Download / print receipt (PDF)',
              icon: Icons.picture_as_pdf_outlined, onPressed: () => launchUrl(Uri.parse(imageUrl(receiptUrl)), mode: LaunchMode.externalApplication)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => SharePlus.instance.share(ShareParams(
                text: tr('My donation receipt {no}: {amount} towards {cause}.\n{url}',
                    {'no': d['receipt_no'], 'amount': formatMoney(asDouble(d['amount'])), 'cause': cat['name'] ?? d['purpose'], 'url': imageUrl(receiptUrl)}))),
            icon: const Icon(Icons.share_outlined),
            label: Text(tr('Share receipt')),
          ),
        ] else if (d['payment_status'] == 'unpaid' || d['payment_status'] == 'failed')
          GradientButton('Complete payment', icon: Icons.lock_outline, onPressed: _pay)
        else
          NoteBox(icon: Icons.hourglass_top, text: tr('We are verifying your payment. Your receipt will appear here once it is confirmed.')),
      ]),
    );
  }
}

/// Everyone's recent donations (names and amounts as each donor chose).
class DonorActivityScreen extends StatefulWidget {
  final int? templeId;

  const DonorActivityScreen({super.key, this.templeId});

  @override
  State<DonorActivityScreen> createState() => _DonorActivityScreenState();
}

class _DonorActivityScreenState extends State<DonorActivityScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;
  bool _more = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool next = false}) async {
    if (_loading) return;
    _loading = true;
    try {
      final before = next && (_items?.isNotEmpty ?? false) ? _items!.last['id'] : null;
      final r = asMapList(asMap(await Api.get('/app/seva/feed', query: {'temple_id': widget.templeId, 'before_id': before}))['items']);
      if (!mounted) return;
      setState(() {
        _items = next ? [...?_items, ...r] : r;
        _more = r.length >= 30;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Recent seva'))),
      body: items == null
          ? LoadingOrError(error: _error, onRetry: _load)
          : items.isEmpty
              ? const EmptyView(icon: Icons.volunteer_activism, title: 'No donations yet', subtitle: 'Be the first to offer seva 🙏')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (_more && n.metrics.pixels > n.metrics.maxScrollExtent - 300) _load(next: true);
                      return false;
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) => FadeSlideIn(index: i % 8, child: DonorFeedTile(item: items[i])),
                    ),
                  ),
                ),
    );
  }
}
