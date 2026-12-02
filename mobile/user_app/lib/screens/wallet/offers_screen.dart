import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../actions.dart';
import '../../widgets/page.dart';
import 'recharge_screen.dart';

/// "Bonus Credits & Offers": recharge offers, festival offers, referral and store coupons.
class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key});

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/offers'),
      builder: (context, d, reload) {
        final offers = asMapList(d['offers']);
        final coupons = asMapList(d['coupons']);
        final w = asMap(d['wallet']);
        List<Map<String, dynamic>> of(String k) => offers.where((o) => o['kind'] == k).toList();
        final show = [
          [...of('recharge'), ...of('festival'), ...of('referral')],
          of('recharge'),
          of('festival'),
          of('referral'),
        ];
        return AstroPage(
          title: 'Bonus Credits & Offers',
          subtitle: 'Get extra credits, special offers and save on consultations.',
          actions: const [],
          onRefresh: reload,
          content: [
            if (w.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(children: [
                  Expanded(child: _balance(Icons.account_balance_wallet, 'Current Wallet Balance', asDouble(w['balance']))),
                  const SizedBox(width: 10),
                  Expanded(child: _balance(Icons.card_giftcard, 'Bonus Balance', asDouble(w['bonus_balance']))),
                ]),
              ),
            const SizedBox(height: 12),
            SegmentTabs(
                labels: const ['All Offers', 'Recharge Offers', 'Festival Offers', 'Referral', 'Coupons'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            const SizedBox(height: 8),
            if (_tab == 4)
              ...coupons.map((c) => _couponTile(context, c))
            else ...[
              if (show[_tab].isEmpty) const EmptyView(icon: Icons.local_offer_outlined, title: 'No offers right now', subtitle: 'Check back soon for new offers.'),
              for (final o in show[_tab]) _offerTile(context, o, asMap(d)),
            ],
          ],
        );
      },
    );
  }

  Widget _balance(IconData icon, String label, double v) => AstroCard(
        child: Row(children: [
          Icon(icon, color: AppColors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
              Text(money2(v), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ]),
          ),
        ]),
      );

  Widget _offerTile(BuildContext context, Map<String, dynamic> o, Map<String, dynamic> d) {
    final festival = o['kind'] == 'festival';
    final referral = o['kind'] == 'referral';
    return AstroCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      color: festival ? const Color(0xFFFFF4E6) : Colors.white,
      onTap: () => push(context, OfferDetailScreen(offer: o, referralCode: d['referral_code']?.toString())),
      child: Row(children: [
        o['image'] != null
            ? NetImage(o['image'].toString(), width: 56, height: 56, radius: 12)
            : Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: (referral ? AppColors.info : AppColors.orange).withAlpha(24), borderRadius: BorderRadius.circular(12)),
                child: Icon(referral ? Icons.group_add_outlined : (festival ? Icons.celebration_outlined : Icons.redeem),
                    color: referral ? AppColors.info : AppColors.orange, size: 30),
              ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o['title'].toString(), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.orangeDark)),
            Text((o['subtitle'] ?? '').toString(), style: const TextStyle(fontSize: 12, color: AppColors.ink)),
            if (o['valid_till'] != null) Text('${tr('Valid till')} ${o['valid_till']}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
        ),
        if ((o['badge'] ?? '').toString().isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(8)),
            child: Text(o['badge'].toString(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
          ),
        const Icon(Icons.chevron_right, color: AppColors.muted),
      ]),
    );
  }

  Widget _couponTile(BuildContext context, Map<String, dynamic> c) => AstroCard(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration:
                BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.orange, style: BorderStyle.solid)),
            child: Text(c['code'].toString(), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.orange, letterSpacing: 1)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text((c['description'] ?? '').toString(), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: c['code'].toString()));
              showSnack(context, tr('Coupon code copied'));
            },
            icon: Icon(Icons.copy, color: AppColors.orange),
          ),
        ]),
      );
}

/// Offer details: how it works + pick an amount and continue to payment.
class OfferDetailScreen extends StatelessWidget {
  final Map<String, dynamic> offer;
  final String? referralCode;

  const OfferDetailScreen({super.key, required this.offer, this.referralCode});

  @override
  Widget build(BuildContext context) {
    final referral = offer['kind'] == 'referral';
    return AstroPage(
      title: 'Offer Details',
      subtitle: offer['subtitle']?.toString(),
      actions: const [],
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: AstroCard(
            child: Row(children: [
              Icon(Icons.redeem, color: AppColors.orange, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(offer['title'].toString(), style: AppText.display(size: 18)),
                  Text((offer['subtitle'] ?? '').toString(), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ]),
              ),
              if ((offer['badge'] ?? '').toString().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(8)),
                  child: Text(offer['badge'].toString(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
        ),
        const AstroSection('How It Works'),
        if (referral) ...[
          _step(1, 'Share your referral code', 'Invite friends to Astrovani with your code.'),
          _step(2, 'Friend joins and recharges', 'Your friend signs up and makes the first recharge.'),
          _step(3, 'Both get bonus credits', 'Bonus is added to both wallets instantly.'),
          if (referralCode != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AstroCard(
                color: AppColors.soft,
                child: Row(children: [
                  Expanded(child: Text('${tr('Your code')}: $referralCode', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 1))),
                  IconButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: referralCode!));
                      showSnack(context, tr('Referral code copied'));
                    },
                    icon: Icon(Icons.copy, color: AppColors.orange),
                  ),
                ]),
              ),
            ),
        ] else ...[
          _step(1, 'Select a recharge amount', 'Choose from predefined plans or enter a custom amount.'),
          _step(2, 'Get bonus credits instantly', 'You will receive extra bonus credits as per the offer.'),
          _step(3, 'Use credits for consultations', 'Use your wallet balance and bonus credits to consult top astrologers.'),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: NoteBox(kind: 'note', title: 'Offer Details', bullets: [
              'Bonus credits are added instantly after a successful payment.',
              'Bonus credits can be used for consultations only.',
              'This offer is valid for a limited time.',
              'Bonus credits are non-refundable.',
            ]),
          ),
        ],
      ],
      bottom: referral ? null : GradientButton('Proceed to Payment', onPressed: () => push(context, RechargeScreen(offerId: asInt(offer['id'])))),
    );
  }

  Widget _step(int n, String title, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              radius: 13, backgroundColor: AppColors.orange, child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(tr(text), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
        ]),
      );
}
