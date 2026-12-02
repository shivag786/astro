import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../actions.dart';
import '../../state.dart';
import '../../widgets/page.dart';
import '../profile/support_screens.dart';
import 'cart_screen.dart';
import 'product_screens.dart';
import 'store_widgets.dart';

const _stepLabels = {
  'placed': 'Order Placed',
  'confirmed': 'Payment Confirmed',
  'processing': 'Processing',
  'shipped': 'Shipped',
  'out_for_delivery': 'Out for Delivery',
  'delivered': 'Delivered',
};

/// "My Orders".
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/orders'),
      builder: (context, d, reload) {
        final items = asMapList(d['items']);
        return AstroPage(
          title: 'My Orders',
          subtitle: 'Track, cancel or reorder your purchases.',
          actions: const [CartAction()],
          onRefresh: reload,
          content: [
            const SizedBox(height: 12),
            if (items.isEmpty)
              EmptyView(
                icon: Icons.shopping_bag_outlined,
                title: 'No orders yet',
                subtitle: 'Your store orders will appear here.',
                action: SizedBox(width: 200, child: ElevatedButton(onPressed: () => push(context, const StoreHomeScreen()), child: Text(tr('Shop Now')))),
              )
            else
              for (final o in items)
                AstroCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  onTap: () async {
                    await push(context, OrderDetailScreen(id: asInt(o['id'])));
                    reload();
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(o['code'].toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
                      StatusPill(o['status'].toString()),
                    ]),
                    Text(dateTimeLabel(asDate(o['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final i in asMapList(o['items']).take(4))
                        Padding(padding: const EdgeInsets.only(right: 6), child: NetImage(i['image']?.toString(), width: 46, height: 46, radius: 10)),
                      const Spacer(),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(tr('{n} items', {'n': o['items_count']}), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        Text(formatMoney(asDouble(o['total'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ]),
                    ]),
                  ]),
                ),
          ],
        );
      },
    );
  }
}

/// "Order Details": status timeline, tracking, items (buy again), address, payment, summary, help.
class OrderDetailScreen extends StatelessWidget {
  final int id;

  const OrderDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/orders/$id'),
      builder: (context, o, reload) {
        final addr = asMap(o['address']);
        final steps = asMapList(o['steps']);
        final pay = asMap(o['payment']);
        final cancelled = o['status'] == 'cancelled';
        return AstroPage(
          title: 'Order Details',
          subtitle: 'View your order information, tracking details and more.',
          actions: const [CartAction()],
          onRefresh: reload,
          content: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: AstroCard(
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Order Number'), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        Row(children: [
                          Text(o['code'].toString(), style: AppText.display(size: 17)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: o['code'].toString()));
                              showSnack(context, tr('Order number copied'));
                            },
                            icon: const Icon(Icons.copy, size: 16),
                          ),
                        ]),
                        Text('${tr('Placed on')} ${dateTimeLabel(asDate(o['created_at']))}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      StatusPill(o['status'].toString()),
                      if (!cancelled && o['expected_from'] != null) ...[
                        const SizedBox(height: 6),
                        Text(tr('Expected Delivery'), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                        Text('${o['expected_from']}\n${o['expected_to']}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ],
                    ]),
                  ]),
                  if (!cancelled) ...[
                    const SizedBox(height: 14),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var i = 0; i < steps.length; i++)
                        Expanded(
                          child: Column(children: [
                            Row(children: [
                              Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent : (steps[i]['done'] == true ? AppColors.green : AppColors.line))),
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: steps[i]['done'] == true ? AppColors.green : AppColors.line,
                                child: Icon(steps[i]['done'] == true ? Icons.check : Icons.circle, size: steps[i]['done'] == true ? 14 : 6, color: Colors.white),
                              ),
                              Expanded(
                                  child: Container(
                                      height: 2, color: i == steps.length - 1 ? Colors.transparent : (steps[i + 1]['done'] == true ? AppColors.green : AppColors.line))),
                            ]),
                            const SizedBox(height: 4),
                            Text(tr(_stepLabels[steps[i]['status']] ?? ''),
                                textAlign: TextAlign.center, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600)),
                            if (steps[i]['at'] != null)
                              Text(dateTimeLabel(asDate(steps[i]['at'])).split(',').first, style: const TextStyle(fontSize: 8.5, color: AppColors.muted)),
                          ]),
                        ),
                    ]),
                  ],
                  if ((o['tracking_id'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    NoteBox(
                        kind: 'success',
                        icon: Icons.local_shipping,
                        title: tr('Your order has been shipped via {c}.', {'c': o['courier'] ?? ''}),
                        text: '${tr('Tracking ID')}: ${o['tracking_id']}'),
                  ],
                  if (cancelled && (o['cancel_reason'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    NoteBox(kind: 'danger', title: 'Order Cancelled', text: o['cancel_reason'].toString()),
                  ],
                ]),
              ),
            ),
            AstroSection('Order Items (${asMapList(o['items']).length})', trailing: 'Reorder All', onTap: () async {
              try {
                final r = await Api.post('/app/orders/${o['id']}/reorder');
                AppState.instance.setCart(asInt(r['cart_count']));
                if (context.mounted) push(context, const CartScreen());
              } on ApiException catch (e) {
                if (context.mounted) showSnack(context, e.message, error: true);
              }
            }),
            for (final i in asMapList(o['items']))
              AstroCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                padding: const EdgeInsets.all(10),
                onTap: i['product_id'] == null ? null : () => push(context, ProductDetailScreen(id: asInt(i['product_id']))),
                child: Row(children: [
                  NetImage(i['image']?.toString(), width: 64, height: 64, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text((i['subtitle'] ?? '').toString(), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                      ProductBadges(asStrings(i['badges'])),
                      Text('${tr('Qty')}: ${i['qty']}', style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(formatMoney(asDouble(i['price'])), style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (i['product_id'] != null)
                      TextButton(
                        onPressed: () => addToCart(context, {'id': i['product_id'], 'name': i['name']}),
                        child: Text(tr('Buy Again'), style: const TextStyle(fontSize: 12)),
                      ),
                  ]),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: AstroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('Delivery Address'), style: AppText.display(size: 15)),
                  const SizedBox(height: 4),
                  Text(addr['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${addr['line1']}, ${addr['locality'] ?? ''}, ${addr['city']}, ${addr['state']} - ${addr['pincode']}', style: const TextStyle(fontSize: 12.5)),
                  Text('+91 ${addr['phone']}', style: const TextStyle(fontSize: 12.5)),
                  const Divider(height: 22),
                  Text(tr('Payment Method'), style: AppText.display(size: 15)),
                  const SizedBox(height: 4),
                  Text('${o['payment_method'].toString().toUpperCase()}${pay['utr'] != null ? ' • ${pay['utr']}' : ''}'),
                  StatusPill(o['payment_status'] == 'paid' ? 'success' : o['payment_status'].toString(), label: tr('Payment: {s}', {'s': o['payment_status']})),
                ]),
              ),
            ),
            const AstroSection('Order Summary'),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TotalsCard(o)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AstroCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  MenuRow(
                      icon: Icons.support_agent, title: 'Need Help? Contact Support', onTap: () => push(context, RaiseComplaintScreen(subject: 'Order ${o['code']}'))),
                  if (o['can_cancel'] == true)
                    MenuRow(
                      icon: Icons.cancel_outlined,
                      color: AppColors.danger,
                      title: 'Cancel Order',
                      onTap: () async {
                        final done = await push<bool>(context, CancelOrderScreen(order: o));
                        if (done == true) reload();
                      },
                    ),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "Cancel Order": reason, comments, refund information.
class CancelOrderScreen extends StatefulWidget {
  final Map<String, dynamic> order;

  const CancelOrderScreen({super.key, required this.order});

  @override
  State<CancelOrderScreen> createState() => _CancelOrderScreenState();
}

class _CancelOrderScreenState extends State<CancelOrderScreen> {
  static const _reasons = [
    ('Changed my mind', 'I no longer want this product', Icons.inventory_2_outlined),
    ('Found a better price elsewhere', 'Found the same product at a lower price', Icons.currency_rupee),
    ('Wrong item ordered', 'I ordered the wrong product', Icons.undo),
    ('Product not needed anymore', 'No longer required', Icons.block),
    ('Delivery taking too long', 'Need it earlier', Icons.local_shipping_outlined),
    ('Other reason', 'Please specify your reason', Icons.more_horiz),
  ];
  String _reason = _reasons.first.$1;
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    setState(() => _busy = true);
    try {
      await Api.post('/app/orders/${widget.order['id']}/cancel', {'reason': _reason, 'comment': _comment.text.trim()});
      if (mounted) {
        showSnack(context, tr('Your order has been cancelled'));
        Navigator.pop(context, true);
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    return AstroPage(
      title: 'Cancel Order',
      subtitle: 'Let us know the reason for cancellation',
      actions: const [],
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: AstroCard(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o['code'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(dateTimeLabel(asDate(o['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 4),
                  StatusPill(o['status'].toString()),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(tr('{n} items', {'n': o['items_count']})),
                Text(formatMoney(asDouble(o['total'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
            ]),
          ),
        ),
        const AstroSection('Select Cancellation Reason'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v ?? _reason),
            child: Column(children: [
              for (final (title, sub, icon) in _reasons)
                AstroCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: EdgeInsets.zero,
                  borderColor: _reason == title ? AppColors.orange : null,
                  color: _reason == title ? AppColors.cream : Colors.white,
                  child: RadioListTile<String>(
                    value: title,
                    secondary: Icon(icon, color: AppColors.orange),
                    title: Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: Text(tr(sub), style: const TextStyle(fontSize: 11.5)),
                  ),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
              controller: _comment, maxLength: 200, maxLines: 3, decoration: InputDecoration(labelText: tr('Additional Comments (Optional)'), alignLabelWithHint: true)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: NoteBox(
            kind: 'success',
            title: 'Refund Information',
            text: o['payment_method'] == 'wallet'
                ? 'The amount will be refunded to your Astrovani wallet instantly.'
                : 'If you have already paid, your refund will be processed within 3-5 business days to your original payment method.',
          ),
        ),
      ],
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        GradientButton('Cancel Order',
            icon: Icons.cancel_outlined, busy: _busy, onPressed: _cancel, gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEA580C)])),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(tr('Keep Order'))),
      ]),
    );
  }
}

/// "My Wishlist" with category tabs and Move All to Cart.
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  List<Map<String, dynamic>>? _items;
  String? _cat;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/wishlist');
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final cats = <String>{
      for (final p in items ?? <Map<String, dynamic>>[])
        if (p['category'] != null) p['category'].toString()
    }.toList();
    final shown = items?.where((p) => _cat == null || p['category'] == _cat).toList();
    return AstroPage(
      title: 'My Wishlist',
      subtitle: items == null ? null : tr('{n} saved products', {'n': items.length}),
      actions: const [CartAction()],
      onRefresh: _load,
      content: [
        if (items != null && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: OutlinedButton.icon(
              onPressed: () async {
                final r = await Api.post('/app/wishlist/to-cart');
                AppState.instance.setCart(asInt(r['cart_count']));
                if (context.mounted) push(context, const CartScreen());
              },
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(tr('Move All to Cart')),
            ),
          ),
        if (cats.length > 1) ...[
          const SizedBox(height: 12),
          SegmentTabs(
            labels: ['All Items (${items!.length})', ...cats.map((c) => '$c (${items.where((p) => p['category'] == c).length})')],
            index: _cat == null ? 0 : cats.indexOf(_cat!) + 1,
            onChanged: (i) => setState(() => _cat = i == 0 ? null : cats[i - 1]),
          ),
        ],
        const SizedBox(height: 12),
        if (shown == null)
          const SkeletonList()
        else if (shown.isEmpty)
          const EmptyView(icon: Icons.favorite_border, title: 'Your wishlist is empty', subtitle: 'Tap ♡ on any product to save it here.')
        else
          for (final p in shown)
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              padding: const EdgeInsets.all(10),
              onTap: () => push(context, ProductDetailScreen(id: asInt(p['id']))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NetImage(p['image']?.toString(), width: 86, height: 86, radius: 12),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p['name'].toString(), style: AppText.display(size: 14.5)),
                    Text((p['subtitle'] ?? '').toString(), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                    Row(children: [RatingStars(asDouble(p['rating']), size: 12), Text(' ${p['rating']} (${p['rating_count']})', style: const TextStyle(fontSize: 11))]),
                    ProductBadges(asStrings(p['badges'])),
                    const SizedBox(height: 4),
                    PriceRow(p, size: 14),
                    const SizedBox(height: 6),
                    Row(children: [
                      TextButton.icon(
                        onPressed: () async {
                          await toggleWishlist(context, p);
                          _load();
                        },
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: Text(tr('Remove')),
                      ),
                      const Spacer(),
                      SizedBox(
                        height: 34,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 12)),
                          onPressed: () => addToCart(context, p),
                          icon: const Icon(Icons.add_shopping_cart, size: 15),
                          label: Text(tr('Add to Cart'), style: const TextStyle(fontSize: 12)),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ]),
            ),
        const ShopAssurance(),
      ],
    );
  }
}
