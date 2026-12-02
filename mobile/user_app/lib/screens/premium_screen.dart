import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state.dart';
import '../widgets/seva_widgets.dart';

/// Astrovani Premium: membership card (valid till, auto-renew), plans with perks, payment, history.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/premium'));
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

  Future<void> _choose(Map<String, dynamic> plan) async {
    if (!await requireLogin(context) || !mounted) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CheckoutSheet(plan: plan, balance: AppState.instance.wallet, renewing: _d?['current'] != null),
    );
    if (ok == true && mounted) {
      await context.read<Session>().refreshMe();
      await _load();
    }
  }

  Future<void> _autoRenew(bool on) async {
    try {
      final r = asMap(await Api.post('/app/premium/auto-renew', {'on': on}));
      if (!mounted) return;
      showSnack(context, tr(r['message']?.toString() ?? ''));
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final cur = asMap(d?['current']);
    final plans = d == null ? const <Map<String, dynamic>>[] : asMapList(d['plans']);
    final history = d == null ? const <Map<String, dynamic>>[] : asMapList(d['history']);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          const AstroHeader(
            title: 'Astrovani',
            titleAccent: 'Premium',
            subtitle: 'Save on every order and consultation, earn more coins, and get premium care.',
            art: Padding(padding: EdgeInsets.only(right: 16, bottom: 10), child: Text('👑', style: TextStyle(fontSize: 64))),
          ),
          if (d == null)
            LoadingOrError(
                error: _error,
                onRetry: () {
                  setState(() => _error = null);
                  _load();
                })
          else if (d['enabled'] == false)
            const EmptyView(icon: Icons.workspace_premium_outlined, title: 'Premium is not available right now', subtitle: 'Please check again later.')
          else ...[
            if (cur.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: FadeSlideIn(child: _MemberCard(sub: cur, onAutoRenew: _autoRenew))),
            AstroSection(cur.isEmpty ? 'Choose your plan' : 'Extend your membership'),
            for (final (i, p) in plans.indexed)
              FadeSlideIn(index: i, child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: _PlanCard(plan: p, onChoose: () => _choose(p)))),
            if (history.isNotEmpty) ...[
              const AstroSection('Membership history'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AstroCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(children: [
                    for (final h in history)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.workspace_premium, color: h['status'] == 'active' ? AppColors.goldDeep : AppColors.muted),
                        title: Text(h['plan_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${shortDate(asDate(h['starts_at']))} – ${shortDate(asDate(h['ends_at']))}', style: const TextStyle(fontSize: 12)),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(formatMoney(asDouble(h['price'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(tr(switch (h['status']) { 'active' => 'Active', 'expired' => 'Ended', 'cancelled' => 'Cancelled', _ => 'Pending' }),
                              style: TextStyle(fontSize: 11.5, color: h['status'] == 'active' ? AppColors.green : AppColors.muted)),
                        ]),
                      ),
                  ]),
                ),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}

String shortDate(DateTime? d) =>
    d == null ? '' : '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';

/// Gold card: plan, valid till, days left, auto-renew switch, perks.
class _MemberCard extends StatelessWidget {
  final Map<String, dynamic> sub;
  final ValueChanged<bool> onAutoRenew;

  const _MemberCard({required this.sub, required this.onAutoRenew});

  @override
  Widget build(BuildContext context) {
    final days = asInt(sub['days_left']);
    final perks = asStrings(sub['perks']);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.goldLight, AppColors.gold, AppColors.goldDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(100), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.workspace_premium, color: AppColors.night, size: 30),
          const SizedBox(width: 8),
          Expanded(child: Text(sub['plan_name']?.toString() ?? '', style: AppText.display(size: 20, color: AppColors.night))),
          Tag('Active', color: AppColors.night, solid: true),
        ]),
        const SizedBox(height: 10),
        Text(tr('Valid till {date}', {'date': shortDate(asDate(sub['renews_till'] ?? sub['ends_at']))}),
            style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w600)),
        Text(tr('{n} days left', {'n': days}), style: TextStyle(color: AppColors.night.withAlpha(180))),
        if (perks.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final p in perks.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Icon(Icons.check_circle, size: 16, color: AppColors.night),
                const SizedBox(width: 6),
                Expanded(child: Text(tr(p), style: TextStyle(color: AppColors.night, fontSize: 13))),
              ]),
            ),
        ],
        const Divider(height: 20, color: Colors.black12),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Auto-renew from wallet'), style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w700)),
              Text(tr('We remind you before it ends'), style: TextStyle(color: AppColors.night.withAlpha(170), fontSize: 12)),
            ]),
          ),
          Switch(value: sub['auto_renew'] == true, onChanged: onAutoRenew),
        ]),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final Map<String, dynamic> plan;
  final VoidCallback onChoose;

  const _PlanCard({required this.plan, required this.onChoose});

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final badge = (p['badge'] ?? '').toString();
    final mrp = p['mrp'] == null ? null : asDouble(p['mrp']);
    return AstroCard(
      onTap: onChoose,
      borderColor: badge.isNotEmpty ? AppColors.gold : null,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (badge.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: const BorderRadius.vertical(top: Radius.circular(15))),
            child: Text(tr(badge).toUpperCase(),
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 1.2)),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['name']?.toString() ?? '', style: AppText.display(size: 19)),
                  if ((p['subtitle'] ?? '').toString().isNotEmpty) Text(p['subtitle'].toString(), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(formatMoney(asDouble(p['price'])), style: AppText.display(size: 22, color: AppColors.orangeDark)),
                if (mrp != null && mrp > asDouble(p['price']))
                  Text(formatMoney(mrp), style: const TextStyle(color: AppColors.muted, decoration: TextDecoration.lineThrough, fontSize: 12)),
                Text(tr('{n} days', {'n': p['duration_days']}), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
              ]),
            ]),
            const SizedBox(height: 10),
            for (final perk in asStrings(p['perks']))
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(children: [
                  const Icon(Icons.check_circle, size: 16, color: AppColors.green),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr(perk), style: const TextStyle(fontSize: 13))),
                ]),
              ),
            const SizedBox(height: 8),
            GradientButton(tr('Get {plan}', {'plan': p['name']}), height: 46, onPressed: onChoose),
          ]),
        ),
      ]),
    );
  }
}

class _CheckoutSheet extends StatefulWidget {
  final Map<String, dynamic> plan;
  final double balance;
  final bool renewing;

  const _CheckoutSheet({required this.plan, required this.balance, required this.renewing});

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  late PayMethod _method = widget.balance >= asDouble(widget.plan['price']) ? PayMethod.wallet : PayMethod.online;
  bool _auto = true;
  bool _busy = false;

  double get _price => asDouble(widget.plan['price']);

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/premium/subscribe', {'plan_id': widget.plan['id'], 'payment_method': _method.name, 'auto_renew': _auto}));
      if (!mounted) return;
      final status = await finishPayment(context, r);
      if (!mounted) return;
      if (status == 'wallet' || status == 'success') {
        HapticFeedback.heavyImpact();
        showSnack(context, tr('Welcome to {plan} 👑', {'plan': widget.plan['name']}));
        Navigator.pop(context, true);
      } else if (status == 'submitted') {
        showSnack(context, tr('We will start your membership as soon as the payment is verified.'));
        Navigator.pop(context, true);
      }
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
    final wallet = context.watch<AppState>().wallet;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.plan['name']?.toString() ?? '', style: AppText.display(size: 21)),
          Text(
              widget.renewing
                  ? tr('Adds {n} days after your current membership ends.', {'n': widget.plan['duration_days']})
                  : tr('{n} days of premium benefits, starting today.', {'n': widget.plan['duration_days']}),
              style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          PayMethodPicker(value: _method, onChanged: (m) => setState(() => _method = m), amount: _price, balance: wallet),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _auto,
            onChanged: (v) => setState(() => _auto = v),
            title: Text(tr('Auto-renew from wallet')),
            subtitle: Text(tr('Renews when it ends if your wallet has enough balance. Turn off any time.')),
          ),
          const SizedBox(height: 6),
          GradientButton(tr('Pay {amount}', {'amount': formatMoney(_price)}),
              icon: Icons.workspace_premium, busy: _busy, onPressed: _method == PayMethod.wallet && wallet + .001 < _price ? null : _pay),
        ]),
      ),
    );
  }
}
