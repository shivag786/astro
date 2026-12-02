import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import '../state.dart';
import '../widgets/page.dart';
import '../widgets/seva_widgets.dart';

/// E-Pooja: poojas performed by verified pandits in your name and gotra.
class EPoojaScreen extends StatefulWidget {
  final int? templeId;
  final String? title;

  const EPoojaScreen({super.key, this.templeId, this.title});

  @override
  State<EPoojaScreen> createState() => _EPoojaScreenState();
}

class _EPoojaScreenState extends State<EPoojaScreen> {
  static const _cats = ['', 'special', 'festival', 'daily'];
  static const _labels = ['All', 'Special', 'Festival', 'Daily'];
  int _cat = 0;
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/poojas', query: {'category': _cats[_cat], 'temple_id': widget.templeId}));
      if (mounted) {
        setState(() {
          _items = asMapList(r['items']);
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          AstroHeader(
            title: 'Book',
            titleAccent: 'E-Pooja',
            subtitle: widget.title ?? 'Performed by verified pandits with your name and gotra in the sankalp.',
            actions: const [WalletAction()],
          ),
          const SizedBox(height: 12),
          SegmentTabs(
            labels: _labels,
            index: _cat,
            onChanged: (i) {
              setState(() {
                _cat = i;
                _items = null;
              });
              _load();
            },
          ),
          const SizedBox(height: 12),
          if (items == null)
            LoadingOrError(
                error: _error,
                onRetry: () {
                  setState(() => _error = null);
                  _load();
                })
          else if (items.isEmpty)
            const EmptyView(icon: Icons.local_fire_department, title: 'No poojas here yet', subtitle: 'Try another category.')
          else
            for (final (i, p) in items.indexed) FadeSlideIn(index: i, child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: PoojaTile(pooja: p))),
        ]),
      ),
    );
  }
}

/// Pooja card: picture, name, temple / pandit, duration, "from" price, Book button (same height for every card).
class PoojaTile extends StatelessWidget {
  final Map<String, dynamic> pooja;
  final String currency;

  const PoojaTile({super.key, required this.pooja, this.currency = '₹'});

  static double fromPrice(Map<String, dynamic> p) {
    final prices = asMapList(p['packages']).map((x) => asDouble(x['price'])).where((x) => x > 0).toList();
    return prices.isEmpty ? asDouble(p['price']) : prices.reduce((a, b) => a < b ? a : b);
  }

  @override
  Widget build(BuildContext context) {
    final p = pooja;
    final many = asMapList(p['packages']).length > 1;
    void book() => push(context, BookPoojaScreen(pooja: p));
    return AstroCard(
      onTap: book,
      padding: const EdgeInsets.all(10),
      child: SizedBox(
        height: 96,
        child: Row(children: [
          Stack(children: [
            NetImage(p['image']?.toString(), width: 96, height: 96, radius: 14, placeholderIcon: Icons.local_fire_department),
            if (p['is_featured'] == true) Positioned(left: 6, top: 6, child: Tag('Popular', color: AppColors.orange, solid: true)),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['name']?.toString() ?? '',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.2)),
              const SizedBox(height: 3),
              Text(
                  [
                    p['temple_name'] ?? p['pandit_name'],
                    tr('{n} min', {'n': p['duration_minutes']})
                  ].where((x) => x != null).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              const Spacer(),
              Row(children: [
                Text(many ? tr('from {amount}', {'amount': formatMoney(fromPrice(p))}) : formatMoney(asDouble(p['price'])),
                    style: TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w800, fontSize: 15)),
                const Spacer(),
                SizedBox(
                  height: 34,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    onPressed: book,
                    child: Text(tr('Book')),
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Pooja details + package + sankalp form + payment.
class BookPoojaScreen extends StatefulWidget {
  final Map<String, dynamic> pooja;

  const BookPoojaScreen({super.key, required this.pooja});

  @override
  State<BookPoojaScreen> createState() => _BookPoojaScreenState();
}

class _BookPoojaScreenState extends State<BookPoojaScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  final _gotra = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  late final List<Map<String, dynamic>> _packages = asMapList(widget.pooja['packages']).isEmpty
      ? [
          {'name': 'Standard', 'price': widget.pooja['price']}
        ]
      : asMapList(widget.pooja['packages']);
  late Map<String, dynamic> _package = _packages.first;
  PayMethod _method = PayMethod.online;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final a = context.read<Session>().account;
    _name = TextEditingController(text: a['name']?.toString() ?? '');
    _phone = TextEditingController(text: a['phone']?.toString() ?? '');
    if (AppState.instance.wallet >= asDouble(_package['price']) && AppState.instance.wallet > 0) _method = PayMethod.wallet;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _gotra, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _price => asDouble(_package['price']);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/bookings', {
        'pooja_id': widget.pooja['id'],
        'package': _package['name'],
        'devotee_name': _name.text.trim(),
        'gotra': _gotra.text.trim(),
        'phone': _phone.text.trim(),
        'booking_date': DateFormat('yyyy-MM-dd').format(_date),
        'notes': _notes.text.trim(),
        'payment_method': _method.name,
      }));
      if (!mounted) return;
      await finishPayment(context, r);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PoojaBookingScreen(id: asInt(asMap(r['booking'])['id']), justBooked: true)));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.paymentRequired) setState(() => _method = PayMethod.online);
      showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pooja;
    final benefits = asStrings(p['benefits']);
    final includes = asStrings(p['includes']);
    final wallet = context.watch<AppState>().wallet;
    return Scaffold(
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Stack(children: [
            NetImage(p['image']?.toString(), height: 240, width: double.infinity, radius: 0, placeholderIcon: Icons.local_fire_department),
            Container(height: 240, decoration: const BoxDecoration(gradient: AppColors.darkFade)),
            Positioned(
              top: MediaQuery.of(context).padding.top + 4,
              left: 4,
              child: IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Text(p['name']?.toString() ?? '', style: AppText.display(size: 24, color: Colors.white)),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 6, children: [
                Tag(tr('{n} min', {'n': p['duration_minutes']}), color: AppColors.muted, icon: Icons.schedule),
                if (p['temple_name'] != null) Tag(p['temple_name'].toString(), color: AppColors.green, icon: Icons.temple_hindu),
                if (p['pandit_name'] != null) Tag(p['pandit_name'].toString(), color: AppColors.violet, icon: Icons.person),
              ]),
              if ((p['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(p['description'].toString(), style: const TextStyle(color: AppColors.muted, height: 1.5)),
              ],
              if (benefits.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(tr('Benefits'), style: AppText.display(size: 17)),
                const SizedBox(height: 6),
                for (final b in benefits) _bullet(Icons.auto_awesome, b, AppColors.goldDeep),
              ],
              if (includes.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(tr('What you get'), style: AppText.display(size: 17)),
                const SizedBox(height: 6),
                for (final b in includes) _bullet(Icons.check_circle, b, AppColors.green),
              ],
              if (_packages.length > 1) ...[
                const SizedBox(height: 18),
                Text(tr('Choose a package'), style: AppText.display(size: 17)),
                const SizedBox(height: 8),
                for (final pk in _packages)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Pressable(
                      scale: .98,
                      child: GestureDetector(
                        onTap: () => setState(() => _package = pk),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: _package == pk ? AppColors.cream : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _package == pk ? AppColors.orange : AppColors.line, width: _package == pk ? 1.8 : 1),
                          ),
                          child: Row(children: [
                            Icon(_package == pk ? Icons.radio_button_checked : Icons.radio_button_off, color: _package == pk ? AppColors.orange : AppColors.muted),
                            const SizedBox(width: 10),
                            Expanded(child: Text(tr(pk['name'].toString()), style: const TextStyle(fontWeight: FontWeight.w600))),
                            Text(formatMoney(asDouble(pk['price'])), style: const TextStyle(fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              Text(tr('Sankalp details'), style: AppText.display(size: 17)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: tr('Devotee name *'), prefixIcon: const Icon(Icons.person_outline)),
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _gotra, decoration: InputDecoration(labelText: tr('Gotra'), prefixIcon: const Icon(Icons.family_restroom))),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('Phone *'), prefixIcon: const Icon(Icons.phone_iphone)),
                validator: (v) => (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 8 ? tr('Enter a valid phone') : null,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: InputDecoration(labelText: tr('Pooja date'), prefixIcon: const Icon(Icons.event)),
                  child: Text(DateFormat('EEE, d MMM yyyy').format(_date)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                decoration: InputDecoration(labelText: tr('Sankalp / special request (optional)'), alignLabelWithHint: true),
              ),
              const SizedBox(height: 18),
              PayMethodPicker(value: _method, onChanged: (m) => setState(() => _method = m), amount: _price, balance: wallet),
              const SizedBox(height: 10),
              NoteBox(icon: Icons.notifications_active_outlined, text: tr('We send a reminder the day before and share the pooja video / photos after it is performed.')),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: GradientButton(
            tr('Book for {amount}', {'amount': formatMoney(_price)}),
            icon: Icons.local_fire_department,
            busy: _busy,
            onPressed: _method == PayMethod.wallet && wallet + .001 < _price ? null : _submit,
          ),
        ),
      ),
    );
  }

  Widget _bullet(IconData icon, String text, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(tr(text), style: const TextStyle(height: 1.35))),
        ]),
      );
}

/// One pooja booking: status steps, details, payment, video after the pooja, cancel.
class PoojaBookingScreen extends StatefulWidget {
  final int id;
  final bool justBooked;

  const PoojaBookingScreen({super.key, required this.id, this.justBooked = false});

  @override
  State<PoojaBookingScreen> createState() => _PoojaBookingScreenState();
}

class _PoojaBookingScreenState extends State<PoojaBookingScreen> {
  Map<String, dynamic>? _b;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/bookings/${widget.id}'));
      if (mounted) setState(() => _b = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/bookings/${widget.id}/pay', {'payment_method': 'online'}));
      if (!mounted) return;
      await finishPayment(context, r);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final b = _b!;
    final paid = b['payment_status'] == 'paid';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Cancel this pooja?')),
        content: Text(paid ? tr('{amount} will be added back to your wallet.', {'amount': formatMoney(asDouble(b['amount']))}) : tr('Your booking will be cancelled.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Keep it'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Cancel pooja'), style: const TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final r = asMap(await Api.post('/app/bookings/${widget.id}/cancel'));
      if (!mounted) return;
      AppState.instance.refresh();
      showSnack(context, tr(r['message']?.toString() ?? 'Booking cancelled.'));
      setState(() => _b = asMap(r['booking']));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    if (b == null) return Scaffold(appBar: AppBar(), body: LoadingOrError(error: _error, onRetry: _load));
    final cancelled = b['status'] == 'cancelled';
    final paid = b['payment_status'] == 'paid';
    final date = DateTime.tryParse(b['booking_date']?.toString() ?? '');
    final video = (b['video_url'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(title: Text(b['booking_code']?.toString() ?? tr('Pooja booking'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.justBooked && paid) ...[
            const ResultHero(success: true, title: 'Pooja booked 🙏', message: 'Your pooja is confirmed. We will remind you the day before.'),
            const SizedBox(height: 16),
          ],
          AstroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                NetImage(b['image']?.toString(), width: 56, height: 56, radius: 12, placeholderIcon: Icons.local_fire_department),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b['pooja_name']?.toString() ?? '', style: AppText.display(size: 18)),
                    if (b['package_name'] != null) Text(tr(b['package_name'].toString()), style: const TextStyle(color: AppColors.muted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              if (cancelled) const Tag('Cancelled', color: AppColors.danger, icon: Icons.cancel_outlined) else StatusSteps(steps: asMapList(b['steps'])),
            ]),
          ),
          const SizedBox(height: 12),
          AstroCard(
            child: Column(children: [
              if (date != null) KeyValueRow(label: 'Pooja date', value: DateFormat('EEEE, d MMM yyyy').format(date)),
              KeyValueRow(label: 'Devotee', value: b['devotee_name']?.toString() ?? ''),
              if ((b['gotra'] ?? '').toString().isNotEmpty) KeyValueRow(label: 'Gotra', value: b['gotra'].toString()),
              if (b['temple_name'] != null) KeyValueRow(label: 'Temple', value: b['temple_name'].toString()),
              if (b['pandit_name'] != null) KeyValueRow(label: 'Pandit', value: b['pandit_name'].toString()),
              KeyValueRow(label: 'Amount', value: formatMoney(asDouble(b['amount'])), bold: true),
              KeyValueRow(
                label: 'Payment',
                value: tr(switch (b['payment_status']) {
                  'paid' => b['method'] == 'wallet' ? 'Paid from wallet' : 'Paid',
                  'submitted' => 'Under verification',
                  'refunded' => 'Refunded to wallet',
                  _ => 'Pending',
                }),
                valueColor: paid ? AppColors.green : AppColors.goldDeep,
              ),
              if ((b['notes'] ?? '').toString().isNotEmpty) KeyValueRow(label: 'Sankalp', value: b['notes'].toString()),
            ]),
          ),
          if ((b['admin_note'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            NoteBox(icon: Icons.info_outline, text: b['admin_note'].toString()),
          ],
          const SizedBox(height: 16),
          if (video.isNotEmpty)
            GradientButton('Watch your pooja', icon: Icons.play_circle_outline, onPressed: () => launchUrl(Uri.parse(video), mode: LaunchMode.externalApplication)),
          if (!cancelled && (b['payment_status'] == 'unpaid' || b['payment_status'] == 'failed'))
            GradientButton('Complete payment', icon: Icons.lock_outline, busy: _busy, onPressed: _pay),
          if (b['can_cancel'] == true) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
              onPressed: _cancel,
              icon: const Icon(Icons.event_busy_outlined),
              label: Text(tr('Cancel booking')),
            ),
          ],
        ]),
      ),
    );
  }
}
