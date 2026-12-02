import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../actions.dart';
import '../../state.dart';
import 'product_screens.dart';

Future<void> addToCart(BuildContext context, Map<String, dynamic> p, {int qty = 1}) async {
  if (!await requireLogin(context) || !context.mounted) return;
  try {
    final r = await Api.post('/app/cart', {'product_id': p['id'], 'qty': qty, 'add': true});
    AppState.instance.setCart(asInt(r['count']));
    if (context.mounted) showSnack(context, tr('{name} added to cart', {'name': p['name']}));
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  }
}

Future<bool?> toggleWishlist(BuildContext context, Map<String, dynamic> p) async {
  if (!await requireLogin(context) || !context.mounted) return null;
  try {
    final r = await Api.post('/app/wishlist', {'product_id': p['id']});
    return r['wishlisted'] == true;
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
    return null;
  }
}

/// Green "✓ IGI Certified" style badges.
class ProductBadges extends StatelessWidget {
  final List<String> badges;
  final int max;

  const ProductBadges(this.badges, {super.key, this.max = 2});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 2, children: [
      for (final b in badges.take(max))
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(b.toLowerCase().contains('energ') ? Icons.bolt : Icons.verified, size: 13, color: b.toLowerCase().contains('energ') ? AppColors.info : AppColors.green),
          const SizedBox(width: 2),
          Text(tr(b), style: const TextStyle(fontSize: 10.5, color: AppColors.ink)),
        ]),
    ]);
  }
}

/// "₹5,500  ₹7,000  21% OFF"
class PriceRow extends StatelessWidget {
  final Map<String, dynamic> p;
  final double size;

  const PriceRow(this.p, {super.key, this.size = 15});

  @override
  Widget build(BuildContext context) {
    final mrp = p['mrp'] == null ? 0.0 : asDouble(p['mrp']);
    final off = asInt(p['discount_percent']);
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
      Text(formatMoney(asDouble(p['price'])), style: TextStyle(fontWeight: FontWeight.w800, fontSize: size)),
      if (mrp > asDouble(p['price'])) Text(formatMoney(mrp), style: TextStyle(fontSize: size * .72, color: AppColors.muted, decoration: TextDecoration.lineThrough)),
      if (off > 0)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(color: AppColors.danger.withAlpha(20), borderRadius: BorderRadius.circular(5)),
          child: Text('$off% OFF', style: TextStyle(fontSize: size * .62, color: AppColors.danger, fontWeight: FontWeight.w700)),
        ),
    ]);
  }
}

/// Grid product card: image, wishlist heart, name, rating, price, Add to Cart.
class ProductCard extends StatefulWidget {
  final Map<String, dynamic> product;

  const ProductCard(this.product, {super.key});

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  late bool _wish = widget.product['wishlisted'] == true;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return AstroCard(
      padding: EdgeInsets.zero,
      onTap: () => push(context, ProductDetailScreen(id: asInt(p['id']))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          LayoutBuilder(builder: (_, c) => NetImage(p['image']?.toString(), width: c.maxWidth, height: 120, radius: 15, placeholderIcon: Icons.diamond_outlined)),
          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: () async {
                final v = await toggleWishlist(context, p);
                if (v != null && mounted) setState(() => _wish = v);
              },
              child: CircleAvatar(
                radius: 14,
                backgroundColor: Colors.white,
                child: Icon(_wish ? Icons.favorite : Icons.favorite_border, size: 16, color: _wish ? AppColors.danger : AppColors.muted),
              ),
            ),
          ),
          if (asInt(p['discount_percent']) > 0)
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(6)),
                child: Text('${p['discount_percent']}% OFF', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            Row(children: [
              RatingStars(asDouble(p['rating']), size: 11),
              const SizedBox(width: 3),
              Text('${asDouble(p['rating']).toStringAsFixed(1)} (${p['rating_count']})', style: const TextStyle(fontSize: 9.5, color: AppColors.muted)),
            ]),
            const SizedBox(height: 3),
            PriceRow(p, size: 13.5),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              height: 30,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 30), padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: p['in_stock'] == false ? null : () => addToCart(context, p),
                icon: const Icon(Icons.add_shopping_cart, size: 14),
                label: Text(tr(p['in_stock'] == false ? 'Out of stock' : 'Add to Cart'), style: const TextStyle(fontSize: 11.5)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Two-column product grid.
class ProductGrid extends StatelessWidget {
  final List<Map<String, dynamic>> products;
  final int columns;

  const ProductGrid(this.products, {super.key, this.columns = 2});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 262),
      itemCount: products.length,
      itemBuilder: (_, i) => ProductCard(products[i]),
    );
  }
}

/// "100% Original & Certified · Energized by Experts · Lab Test Available · Free Shipping".
class TrustRow extends StatelessWidget {
  const TrustRow({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.verified_user_outlined, '100% Original\n& Certified'),
      (Icons.auto_awesome, 'Energized\nby Experts'),
      (Icons.science_outlined, 'Lab Test\nAvailable'),
      (Icons.local_shipping_outlined, 'Free Shipping\non big orders'),
    ];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Row(children: [
        for (final (icon, label) in items)
          Expanded(
            child: Column(children: [
              Icon(icon, color: AppColors.orange, size: 22),
              const SizedBox(height: 3),
              Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(fontSize: 9.5, height: 1.2)),
            ]),
          ),
      ]),
    );
  }
}

/// "100% Secure Shopping · Original & Certified · Easy Returns · 24/7 Support" footer.
class ShopAssurance extends StatelessWidget {
  const ShopAssurance({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.verified_user, '100% Secure\nShopping'),
      (Icons.workspace_premium, 'Original &\nCertified'),
      (Icons.inventory_2_outlined, 'Easy\nReturns'),
      (Icons.headset_mic_outlined, '24/7 Customer\nSupport'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(children: [
        for (final (icon, label) in items)
          Expanded(
            child: Row(children: [
              Icon(icon, color: AppColors.orange, size: 20),
              const SizedBox(width: 4),
              Flexible(child: Text(tr(label), style: const TextStyle(fontSize: 9.5, height: 1.2))),
            ]),
          ),
      ]),
    );
  }
}
