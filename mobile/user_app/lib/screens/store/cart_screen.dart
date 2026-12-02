import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../actions.dart';
import '../../state.dart';
import '../../widgets/page.dart';
import '../wallet/payment_flow.dart';
import 'orders_screen.dart';
import 'product_screens.dart';
import 'store_widgets.dart';

/// Order totals card (subtotal, discount, shipping, you save, total).
class TotalsCard extends StatelessWidget {
  final Map<String, dynamic> s;

  const TotalsCard(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final coupon = asMap(s['coupon']);
    return AstroCard(
      child: Column(children: [
        KeyValueRow(label: tr('Subtotal ({n} items)', {'n': s['count'] ?? s['items_count'] ?? ''}), value: formatMoney(asDouble(s['subtotal']))),
        KeyValueRow(
            label: coupon.isNotEmpty ? '${tr('Discount')} (${coupon['code']})' : 'Discount',
            value: '− ${formatMoney(asDouble(s['discount']) - asDouble(s['premium_discount']))}',
            valueColor: AppColors.green),
        if (asDouble(s['premium_discount']) > 0)
          KeyValueRow(label: '👑 ${tr('Premium discount')}', value: '− ${formatMoney(asDouble(s['premium_discount']))}', valueColor: AppColors.goldDeep),
        KeyValueRow(
            label: s['premium_free_shipping'] == true ? '👑 ${tr('Shipping Charges')}' : 'Shipping Charges',
            value: asDouble(s['shipping']) == 0 ? tr('FREE') : formatMoney(asDouble(s['shipping']))),
        if (asDouble(s['you_save']) > 0) KeyValueRow(label: 'You Save', value: formatMoney(asDouble(s['you_save'])), valueColor: AppColors.green),
        const Divider(),
        KeyValueRow(label: 'Total Amount', value: formatMoney(asDouble(s['total'])), bold: true),
      ]),
    );
  }
}

/// "Shopping Cart": items with quantity, coupon, free-shipping progress, totals.
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  Map<String, dynamic>? _s;
  String? _coupon;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _apply(Map<String, dynamic> r) {
    AppState.instance.setCart(asInt(r['count']));
    if (r['coupon_error'] != null && _coupon != null) {
      showSnack(context, r['coupon_error'].toString(), error: true);
      _coupon = null;
    }
    setState(() => _s = r);
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/cart', query: {'coupon': _coupon}));
      if (mounted) _apply(r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _setQty(Map<String, dynamic> p, int qty) async {
    try {
      final r = asMap(await Api.post('/app/cart', {'product_id': p['id'], 'qty': qty, 'coupon': _coupon}));
      if (mounted) _apply(r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _applyCode(String code) async {
    if (code.trim().isEmpty) return;
    try {
      final r = asMap(await Api.post('/app/cart/coupon', {'code': code.trim()}));
      _coupon = code.trim().toUpperCase();
      if (mounted) {
        _apply(r);
        showSnack(context, tr('Coupon {code} applied!', {'code': _coupon}));
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final items = asMapList(s?['items']);
    final coupon = asMap(s?['coupon']);
    return AstroPage(
      title: 'Shopping Cart',
      subtitle: s == null ? null : tr('{n} items • Review your items before checkout.', {'n': s['count']}),
      actions: [Padding(padding: const EdgeInsets.only(right: 8), child: Icon(Icons.verified_user, color: AppColors.gold))],
      onRefresh: _load,
      content: s == null
          ? [const SkeletonList()]
          : items.isEmpty
              ? [
                  const SizedBox(height: 30),
                  EmptyView(
                    icon: Icons.shopping_cart_outlined,
                    title: 'Your cart is empty',
                    subtitle: 'Explore authentic gemstones, rudraksha and puja items.',
                    action: SizedBox(width: 200, child: ElevatedButton(onPressed: () => push(context, const StoreHomeScreen()), child: Text(tr('Shop Now')))),
                  ),
                ]
              : [
                  const SizedBox(height: 12),
                  for (final p in items) _item(p),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: coupon.isNotEmpty
                        ? NoteBox(
                            kind: 'success',
                            title: tr('Coupon {code} applied!', {'code': coupon['code']}),
                            text: tr('You got {amount} off', {'amount': formatMoney(asDouble(s['discount']))}),
                            trailing: TextButton(
                              onPressed: () {
                                _coupon = null;
                                _load();
                              },
                              child: Text(tr('Remove')),
                            ),
                          )
                        : AstroCard(
                            borderColor: AppColors.orange.withAlpha(120),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Icon(Icons.local_offer, color: AppColors.orange),
                                const SizedBox(width: 8),
                                Expanded(child: Text(tr('Apply Coupon Code'), style: const TextStyle(fontWeight: FontWeight.w700))),
                                TextButton(
                                  onPressed: () async {
                                    final code = await push<String>(context, const CouponsScreen());
                                    if (code != null) _applyCode(code);
                                  },
                                  child: Text(tr('View All')),
                                ),
                              ]),
                              Row(children: [
                                Expanded(
                                    child: TextField(
                                        controller: _code,
                                        textCapitalization: TextCapitalization.characters,
                                        decoration: InputDecoration(hintText: tr('Enter coupon code'), isDense: true))),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                    style: ElevatedButton.styleFrom(minimumSize: const Size(80, 46)), onPressed: () => _applyCode(_code.text), child: Text(tr('Apply'))),
                              ]),
                            ]),
                          ),
                  ),
                  if (asDouble(s['free_shipping_gap']) > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: AstroCard(
                        color: AppColors.cream,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(Icons.card_giftcard, color: AppColors.orange),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(tr('Add items worth {amount} more to get FREE Shipping!', {'amount': formatMoney(asDouble(s['free_shipping_gap']))}),
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5))),
                          ]),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                                value: asDouble(s['subtotal']) / asDouble(s['free_shipping_above']), minHeight: 6, backgroundColor: AppColors.line),
                          ),
                        ]),
                      ),
                    ),
                  Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: TotalsCard(s)),
                  const Padding(
                      padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: NoteBox(kind: 'success', title: '100% Secure Checkout', text: 'Your payment information is protected with bank-level security.')),
                ],
      bottom: s == null || items.isEmpty ? null : GradientButton('Proceed to Checkout', onPressed: () => push(context, AddressScreen(checkout: true, coupon: _coupon))),
    );
  }

  Widget _item(Map<String, dynamic> p) => AstroCard(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.all(10),
        onTap: () => push(context, ProductDetailScreen(id: asInt(p['id']))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NetImage(p['image']?.toString(), width: 80, height: 80, radius: 12),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['name'].toString(), style: AppText.display(size: 14.5)),
              Text((p['subtitle'] ?? '').toString(), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
              const SizedBox(height: 3),
              ProductBadges(asStrings(p['badges'])),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: PriceRow(p, size: 14)),
                _miniStepper(p),
              ]),
            ]),
          ),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => _setQty(p, 0), icon: const Icon(Icons.delete_outline, color: AppColors.muted, size: 20)),
        ]),
      );

  Widget _miniStepper(Map<String, dynamic> p) {
    final q = asInt(p['qty']);
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        InkWell(onTap: () => _setQty(p, q - 1), child: const Padding(padding: EdgeInsets.all(5), child: Icon(Icons.remove, size: 16))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('$q', style: const TextStyle(fontWeight: FontWeight.w700))),
        InkWell(onTap: q < 10 ? () => _setQty(p, q + 1) : null, child: const Padding(padding: EdgeInsets.all(5), child: Icon(Icons.add, size: 16))),
      ]),
    );
  }
}

/// "Apply Coupon": available coupons; returns the chosen code.
class CouponsScreen extends StatelessWidget {
  const CouponsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final code = TextEditingController();
    return Loader(
      load: () => Api.get('/app/coupons'),
      builder: (context, d, _) => AstroPage(
        title: 'Apply Coupon',
        subtitle: 'Use coupon codes to get extra discounts.',
        actions: const [],
        content: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(children: [
              Expanded(
                  child: TextField(controller: code, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(hintText: tr('Enter coupon code')))),
              const SizedBox(width: 8),
              ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(84, 50)), onPressed: () => Navigator.pop(context, code.text.trim()), child: Text(tr('Apply'))),
            ]),
          ),
          const AstroSection('Available Coupons'),
          for (final c in asMapList(d['items']))
            Opacity(
              opacity: c['applicable'] == true ? 1 : .55,
              child: AstroCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                borderColor: (c['badge'] ?? '').toString().isNotEmpty ? AppColors.orange : null,
                child: Row(children: [
                  CircleAvatar(
                    backgroundColor: AppColors.soft,
                    child: Icon(c['kind'] == 'free_shipping' ? Icons.local_shipping_outlined : Icons.percent, color: AppColors.orange),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(c['code'].toString(), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.orange, letterSpacing: .8)),
                        if ((c['badge'] ?? '').toString().isNotEmpty) ...[const SizedBox(width: 6), StatusPill('confirmed', label: c['badge'].toString())],
                      ]),
                      Text(c['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text((c['description'] ?? '').toString(), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      if (c['valid_till'] != null) Text('${tr('Valid till')} ${c['valid_till']}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                    ]),
                  ),
                  TextButton(onPressed: c['applicable'] == true ? () => Navigator.pop(context, c['code'].toString()) : null, child: Text(tr('Apply'))),
                ]),
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: NoteBox(title: 'How to Use a Coupon?', bullets: [
              'Enter the coupon code or select from available offers.',
              'Coupons are valid for a limited time.',
              'Only one coupon can be applied per order.'
            ]),
          ),
        ],
      ),
    );
  }
}

/// "Add / Select Delivery Address". In checkout mode continues to payment.
class AddressScreen extends StatefulWidget {
  final bool checkout;
  final String? coupon;

  const AddressScreen({super.key, this.checkout = false, this.coupon});

  @override
  State<AddressScreen> createState() => _AddressScreenState();
}

class _AddressScreenState extends State<AddressScreen> {
  List<Map<String, dynamic>>? _items;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/addresses');
      if (!mounted) return;
      setState(() {
        _items = asMapList(r['items']);
        _selected ??= _items!.where((a) => a['is_default'] == true).map((a) => asInt(a['id'])).firstOrNull ?? (_items!.isEmpty ? null : asInt(_items!.first['id']));
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _edit([Map<String, dynamic>? a]) async {
    final saved = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, builder: (_) => _AddressForm(address: a));
    if (saved == null) return;
    _selected = asInt(saved['id']);
    _load();
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    try {
      await Api.post('/app/addresses/${a['id']}/delete');
      if (_selected == asInt(a['id'])) _selected = null;
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AstroPage(
      title: 'Delivery Address',
      subtitle: 'Choose a delivery address for your order',
      actions: const [],
      content: [
        const SizedBox(height: 12),
        if (items == null)
          const SkeletonList()
        else
          for (final a in items)
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              color: _selected == asInt(a['id']) ? AppColors.cream : Colors.white,
              borderColor: _selected == asInt(a['id']) ? AppColors.orange : null,
              onTap: () => setState(() => _selected = asInt(a['id'])),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_selected == asInt(a['id']) ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: _selected == asInt(a['id']) ? AppColors.orange : AppColors.muted),
                const SizedBox(width: 10),
                Icon(switch (a['label']) { 'Office' => Icons.apartment, 'Other' => Icons.place, _ => Icons.home }, color: AppColors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(tr(a['label'].toString()), style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (a['is_default'] == true) ...[const SizedBox(width: 6), const StatusPill('pending', label: 'Default')],
                    ]),
                    Text(a['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text('${a['line1']}${(a['locality'] ?? '').toString().isEmpty ? '' : ', ${a['locality']}'}, ${a['city']}, ${a['state']} - ${a['pincode']}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    Text('+91 ${a['phone']}', style: const TextStyle(fontSize: 12.5)),
                  ]),
                ),
                Column(children: [
                  IconButton(visualDensity: VisualDensity.compact, onPressed: () => _edit(a), icon: const Icon(Icons.edit_outlined, size: 19)),
                  IconButton(visualDensity: VisualDensity.compact, onPressed: () => _delete(a), icon: const Icon(Icons.delete_outline, size: 19)),
                ]),
              ]),
            ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add_circle_outline), label: Text(tr('Add New Address'))),
        ),
      ],
      bottom: widget.checkout
          ? GradientButton('Deliver Here',
              icon: Icons.location_on, onPressed: _selected == null ? null : () => push(context, CheckoutPaymentScreen(addressId: _selected!, coupon: widget.coupon)))
          : null,
    );
  }
}

class _AddressForm extends StatefulWidget {
  final Map<String, dynamic>? address;

  const _AddressForm({this.address});

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  late final Map<String, TextEditingController> _c = {
    for (final k in ['name', 'phone', 'pincode', 'line1', 'locality', 'city', 'state']) k: TextEditingController(text: widget.address?[k]?.toString() ?? ''),
  };
  late String _label = widget.address?['label']?.toString() ?? 'Home';
  late bool _default = widget.address?['is_default'] == true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final r = await Api.post('/app/addresses', {
        if (widget.address != null) 'id': widget.address!['id'],
        for (final e in _c.entries) e.key: e.value.text.trim(),
        'label': _label,
        'is_default': _default,
      });
      if (mounted) Navigator.pop(context, asMap(r));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _f(String k, String label, {TextInputType? type, int flex = 1}) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: TextField(controller: _c[k], keyboardType: type, decoration: InputDecoration(labelText: tr(label), isDense: true)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr(widget.address == null ? 'Add New Address' : 'Edit Address'), style: AppText.display(size: 20)),
          const SizedBox(height: 10),
          Row(children: [_f('name', 'Full Name *', flex: 3), _f('phone', 'Mobile Number *', type: TextInputType.phone, flex: 3)]),
          Row(children: [_f('pincode', 'Pincode *', type: TextInputType.number, flex: 2), _f('city', 'City *', flex: 3)]),
          Row(children: [_f('line1', 'Address (House No., Building, Street) *')]),
          Row(children: [_f('locality', 'Locality / Area'), _f('state', 'State *')]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final l in ['Home', 'Office', 'Other']) ChoiceChip(label: Text(tr(l)), selected: _label == l, onSelected: (_) => setState(() => _label = l)),
          ]),
          CheckboxListTile(
              contentPadding: EdgeInsets.zero, value: _default, onChanged: (v) => setState(() => _default = v ?? false), title: Text(tr('Set as default address'))),
          GradientButton('Save Address', icon: Icons.location_on, busy: _busy, onPressed: _save),
        ]),
      ),
    );
  }
}

/// "Select Payment Method" (Address ✓ → Payment → Review → Complete) and place the order.
class CheckoutPaymentScreen extends StatefulWidget {
  final int addressId;
  final String? coupon;

  const CheckoutPaymentScreen({super.key, required this.addressId, this.coupon});

  @override
  State<CheckoutPaymentScreen> createState() => _CheckoutPaymentScreenState();
}

class _CheckoutPaymentScreenState extends State<CheckoutPaymentScreen> {
  Map<String, dynamic>? _s;
  String _method = 'upi';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.get('/app/cart', query: {'coupon': widget.coupon}).then((r) {
      if (mounted) setState(() => _s = asMap(r));
    }).catchError((_) {});
  }

  Future<void> _place() async {
    setState(() => _busy = true);
    try {
      var order = asMap(await Api.post('/app/orders', {'address_id': widget.addressId, 'coupon': widget.coupon, 'payment_method': _method}));
      AppState.instance.setCart(0);
      var payment = asMap(order['new_payment']);
      if (payment.isNotEmpty && mounted) {
        payment = await completePayment(context, payment);
        order = asMap(await Api.get('/app/orders/${order['id']}'));
      }
      AppState.instance.refresh();
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      push(context, OrderSuccessScreen(order: order));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final wallet = AppState.instance.wallet;
    final methods = [
      ('upi', Icons.qr_code_2, 'UPI (Recommended)', 'Pay instantly using any UPI app'),
      ('card', Icons.credit_card, 'Credit / Debit Card', 'Visa, MasterCard, RuPay & More'),
      ('netbanking', Icons.account_balance, 'Net Banking', 'All major banks supported'),
      ('wallets', Icons.account_balance_wallet_outlined, 'Wallets', 'Paytm, Amazon Pay & more'),
      ('wallet', Icons.savings_outlined, 'Astrovani Wallet', '${tr('Balance')}: ${money2(wallet)}'),
      if (s == null || s['cod_available'] == true) ('cod', Icons.payments_outlined, 'Cash on Delivery (COD)', 'Pay when you receive your order'),
    ];
    return AstroPage(
      title: 'Select Payment Method',
      subtitle: 'Choose a secure payment method to complete your order',
      actions: const [],
      content: [
        const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 0), child: _Steps(current: 1)),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AstroCard(
            padding: EdgeInsets.zero,
            child: RadioGroup<String>(
              groupValue: _method,
              onChanged: (v) => setState(() => _method = v ?? _method),
              child: Column(children: [
                for (final (key, icon, label, sub) in methods)
                  RadioListTile<String>(
                    value: key,
                    secondary: Icon(icon, color: AppColors.violet),
                    title: Text(tr(label), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Text(tr(sub), style: const TextStyle(fontSize: 11.5)),
                  ),
              ]),
            ),
          ),
        ),
        const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: NoteBox(kind: 'success', title: '100% Secure Payment', text: 'Your payment information is protected with bank-level security.')),
        if (s != null) ...[const AstroSection('Order Summary'), Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TotalsCard(s))],
      ],
      bottom: GradientButton(s == null ? 'Pay Now' : '${_method == 'cod' ? tr('Place Order') : tr('Pay Now')}  ${formatMoney(asDouble(s['total']))}',
          icon: Icons.lock, busy: _busy, onPressed: s == null ? null : _place),
    );
  }
}

class _Steps extends StatelessWidget {
  final int current;

  const _Steps({required this.current});

  @override
  Widget build(BuildContext context) {
    const labels = ['Address', 'Payment', 'Review', 'Complete'];
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        Column(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: i <= current ? AppColors.orange : AppColors.line,
            child: i < current
                ? const Icon(Icons.check, size: 15, color: Colors.white)
                : Text('${i + 1}', style: TextStyle(fontSize: 12, color: i <= current ? Colors.white : AppColors.muted)),
          ),
          const SizedBox(height: 3),
          Text(tr(labels[i]), style: TextStyle(fontSize: 10.5, color: i <= current ? AppColors.orange : AppColors.muted)),
        ]),
        if (i < labels.length - 1)
          Expanded(child: Container(height: 2, margin: const EdgeInsets.only(bottom: 16), color: i < current ? AppColors.orange : AppColors.line)),
      ],
    ]);
  }
}

/// "Order Placed Successfully!"
class OrderSuccessScreen extends StatelessWidget {
  final Map<String, dynamic> order;

  const OrderSuccessScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final pending = order['payment_status'] == 'pending';
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const SizedBox(height: 20),
          ResultHero(
            success: true,
            icon: pending ? Icons.hourglass_top_rounded : null,
            title: pending ? 'Order received – payment pending' : 'Order Placed Successfully!',
            message: pending
                ? 'We will start processing as soon as your payment is verified.'
                : 'Thank you for shopping with Astrovani. Your order has been confirmed and is being processed.',
          ),
          const SizedBox(height: 18),
          AstroCard(
            child: Column(children: [
              KeyValueRow(label: 'Order Number', value: order['code'].toString(), bold: true),
              KeyValueRow(label: 'Placed on', value: dateTimeLabel(asDate(order['created_at']))),
              KeyValueRow(label: 'Payment', value: order['payment_method'].toString().toUpperCase()),
              KeyValueRow(label: 'Total Amount', value: formatMoney(asDouble(order['total'])), bold: true),
              if (order['expected_from'] != null) KeyValueRow(label: 'Expected Delivery', value: '${order['expected_from']} – ${order['expected_to']}'),
            ]),
          ),
          const SizedBox(height: 10),
          for (final i in asMapList(order['items']))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: NetImage(i['image']?.toString(), width: 50, height: 50, radius: 10),
              title: Text(i['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${tr('Qty')}: ${i['qty']}'),
              trailing: Text(formatMoney(asDouble(i['price']) * asInt(i['qty'])), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          const ShopAssurance(),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(children: [
            Expanded(
                child: GradientButton('Track Order',
                    icon: Icons.local_shipping_outlined,
                    onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(id: asInt(order['id'])))))),
            const SizedBox(width: 10),
            Expanded(
                child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)), onPressed: () => Navigator.pop(context), child: Text(tr('Continue Shopping')))),
          ]),
        ),
      ),
    );
  }
}
