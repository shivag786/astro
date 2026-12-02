import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../state.dart';
import '../../widgets/page.dart';
import 'payment_flow.dart';

/// "Select Recharge Amount" / "Top Up Wallet": plans with bonus, custom amount, payment method.
class RechargeScreen extends StatefulWidget {
  /// Astrologer name when topping up during a consultation ("Add money to continue with ...").
  final String? forName;
  final int? offerId;

  const RechargeScreen({super.key, this.forName, this.offerId});

  @override
  State<RechargeScreen> createState() => _RechargeScreenState();
}

class _RechargeScreenState extends State<RechargeScreen> {
  Map<String, dynamic>? _d;
  double? _amount;
  final _custom = TextEditingController();
  String _method = 'upi';
  late int? _offerId = widget.offerId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/recharge'));
      if (!mounted) return;
      setState(() {
        _d = r;
        final plans = asMapList(r['plans']);
        final popular = plans.where((p) => (p['tag'] ?? '').toString().toLowerCase().contains('most')).toList();
        _amount ??= popular.isNotEmpty ? asDouble(popular.first['amount']) : (plans.isNotEmpty ? asDouble(plans.first['amount']) : null);
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  double get _value => _custom.text.trim().isNotEmpty ? (double.tryParse(_custom.text.trim()) ?? 0) : (_amount ?? 0);

  double get _bonus {
    final d = _d;
    if (d == null) return 0;
    var bonus = 0.0;
    for (final p in asMapList(d['plans'])) {
      if (asDouble(p['amount']) == _value) bonus = asDouble(p['bonus']);
    }
    for (final o in asMapList(d['offers'])) {
      if (_offerId != null && asInt(o['id']) != _offerId) continue;
      if (_offerId == null) continue;
      if (_value >= asDouble(o['min_amount'])) {
        final b = _value * asDouble(o['bonus_percent']) / 100 + asDouble(o['flat_bonus']);
        if (b > bonus) bonus = b;
      }
    }
    return bonus;
  }

  Future<void> _pay() async {
    final min = asDouble(_d?['min_amount'] ?? 100);
    if (_value < min) {
      showSnack(context, tr('Minimum recharge amount is {amount}', {'amount': formatMoney(min)}), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      var p = asMap(await Api.post('/app/recharge', {'amount': _value, 'method': _method, 'offer_id': _offerId}));
      if (!mounted) return;
      p = await completePayment(context, p);
      if (!mounted) return;
      await AppState.instance.refresh();
      if (!mounted) return;
      final done = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentResultScreen(
            payment: p,
            title: 'Wallet Recharged!',
            doneLabel: widget.forName != null ? 'Continue Consultation' : 'Done',
            details: [
              AstroCard(
                child: Column(children: [
                  KeyValueRow(label: 'Recharge Amount', value: money2(asDouble(p['amount']))),
                  KeyValueRow(label: 'Bonus Amount', value: money2(asDouble(p['bonus'])), valueColor: AppColors.green),
                  KeyValueRow(label: 'Total Credit', value: money2(asDouble(p['amount']) + asDouble(p['bonus'])), bold: true),
                  KeyValueRow(label: 'New Wallet Balance', value: money2(AppState.instance.wallet), bold: true, valueColor: AppColors.orange),
                ]),
              ),
            ],
          ),
        ),
      );
      if (done == true && mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final plans = asMapList(d?['plans']);
    final balance = asDouble(d?['balance']);
    final low = widget.forName != null;
    final methods = asMapList(d?['methods']);
    final offers = asMapList(d?['offers']);

    return AstroPage(
      title: low ? 'Top Up Wallet' : 'Select Recharge Amount',
      subtitle: low ? 'Add money to continue your conversation with ${widget.forName}' : 'Add money to your wallet and get bonus balance.',
      actions: const [],
      art: Padding(padding: const EdgeInsets.only(right: 10, bottom: 20), child: Icon(Icons.account_balance_wallet, color: AppColors.gold, size: 72)),
      content: d == null
          ? [const SkeletonList()]
          : [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: AstroCard(
                  color: low ? const Color(0xFFFFF5F5) : Colors.white,
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Current Wallet Balance'), style: const TextStyle(color: AppColors.muted)),
                        Text(money2(balance), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 26, color: low ? AppColors.danger : AppColors.ink)),
                      ]),
                    ),
                    if (low)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: AppColors.danger.withAlpha(20), borderRadius: BorderRadius.circular(10)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.error, color: AppColors.danger, size: 16),
                          const SizedBox(width: 4),
                          Text(tr('Low Balance'), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600, fontSize: 12)),
                        ]),
                      ),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: Row(children: [
                  Expanded(child: Text(tr(low ? 'Quick Add Amount' : 'Popular Plans'), style: AppText.display(size: 17))),
                  if (!low) Text('🎁 ${tr('Get up to 25% extra bonus')}', style: const TextStyle(color: AppColors.green, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: low ? 1.8 : 1.05,
                  children: [for (final p in plans) _plan(p, low)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: TextField(
                  controller: _custom,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: tr('Custom Amount'),
                    hintText: tr('Enter amount ({min} – ₹50,000)', {'min': formatMoney(asDouble(d['min_amount']))}),
                    prefixIcon: const Icon(Icons.currency_rupee),
                  ),
                ),
              ),
              if (offers.isNotEmpty) ...[
                const AstroSection('Apply Offer', padding: EdgeInsets.fromLTRB(16, 18, 16, 8)),
                SizedBox(
                  height: 64,
                  child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                    for (final o in offers)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(o['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                            Text(tr('Min {amount}', {'amount': formatMoney(asDouble(o['min_amount']))}), style: const TextStyle(fontSize: 10.5)),
                          ]),
                          selected: _offerId == asInt(o['id']),
                          onSelected: (on) => setState(() => _offerId = on ? asInt(o['id']) : null),
                        ),
                      ),
                  ]),
                ),
              ],
              AstroSection(low ? 'Payment Method' : 'Payment Gateway', padding: const EdgeInsets.fromLTRB(16, 18, 16, 8)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AstroCard(
                  padding: EdgeInsets.zero,
                  child: RadioGroup<String>(
                    groupValue: _method,
                    onChanged: (v) => setState(() => _method = v ?? _method),
                    child: Column(children: [
                      for (final m in methods)
                        RadioListTile<String>(
                          value: m['key'].toString(),
                          title: Text(tr(m['label'].toString()), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Text(tr(m['subtitle'].toString()), style: const TextStyle(fontSize: 11.5)),
                          secondary: Icon(
                            switch (m['key']) {
                              'card' => Icons.credit_card,
                              'netbanking' => Icons.account_balance,
                              'wallets' => Icons.account_balance_wallet_outlined,
                              _ => Icons.qr_code_2
                            },
                            color: AppColors.violet,
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
              if (d['gateway'] == 'test')
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: NoteBox(kind: 'note', text: 'Test mode: payments are completed instantly without real money. Switch the gateway in Admin → App Settings.'),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: AstroCard(
                  color: AppColors.cream,
                  child: Row(children: [
                    _sum('Recharge Amount', money2(_value)),
                    _sum('Bonus Amount', money2(_bonus), color: AppColors.green),
                    _sum('Total Credit', money2(_value + _bonus), bold: true),
                  ]),
                ),
              ),
            ],
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        GradientButton(low ? 'Add Money & Continue' : 'Proceed to Pay  ${money2(_value)}', busy: _busy, onPressed: d == null ? null : _pay),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.lock, size: 13, color: AppColors.green),
          const SizedBox(width: 4),
          Text(tr('Secure Payment • 100% Safe & Encrypted'), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
        ]),
      ]),
    );
  }

  Widget _plan(Map<String, dynamic> p, bool compact) {
    final amount = asDouble(p['amount']);
    final on = _custom.text.trim().isEmpty && _amount == amount;
    final tag = (p['tag'] ?? '').toString();
    return GestureDetector(
      onTap: () => setState(() {
        _amount = amount;
        _custom.clear();
      }),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: on ? const Color(0xFFFFF4E8) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? AppColors.orange : AppColors.line, width: on ? 1.6 : 1),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(formatMoney(amount), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: on ? AppColors.orange : AppColors.ink)),
            if (!compact && asDouble(p['bonus']) > 0)
              Text('+ ${formatMoney(asDouble(p['bonus']))} ${tr('Bonus')}', style: const TextStyle(color: AppColors.green, fontSize: 11.5)),
            if (!compact) ...[
              const SizedBox(height: 6),
              Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, size: 18, color: on ? AppColors.orange : AppColors.line),
            ],
          ]),
        ),
        if (tag.isNotEmpty)
          Positioned(
            top: -9,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: tag.toLowerCase().contains('best') ? AppColors.green : AppColors.orange, borderRadius: BorderRadius.circular(8)),
              child: Text(tr(tag), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
            ),
          ),
      ]),
    );
  }

  Widget _sum(String label, String value, {Color? color, bool bold = false}) => Expanded(
        child: Column(children: [
          Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w700, fontSize: bold ? 17 : 15, color: color)),
        ]),
      );
}
