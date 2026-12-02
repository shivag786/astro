import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets.dart';

/// "Earnings Dashboard": totals, last 7 days chart, recent earnings.
class EarningsScreen extends StatelessWidget {
  final bool embedded;

  const EarningsScreen({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/pandit/earnings'),
      builder: (context, d, reload) {
        final daily = asMapList(d['daily']);
        final max = daily.fold<double>(1, (m, x) => asDouble(x['amount']) > m ? asDouble(x['amount']) : m);
        Widget period(String label, String key, String? countKey) => Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(12)),
                child: Column(children: [
                  Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                  Text(money2(asDouble(d[key])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  if (countKey != null) Text(tr('{n} sessions', {'n': d[countKey]}), style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
                ]),
              ),
            );
        return PanditPage(
          title: 'Earnings',
          titleAccent: 'Dashboard',
          showBack: !embedded,
          onRefresh: reload,
          content: [
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(children: [
                Row(children: [
                  const CircleAvatar(radius: 24, backgroundColor: Color(0xFFE6F6EC), child: Icon(Icons.account_balance_wallet, color: AppColors.green)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Total Earnings'), style: const TextStyle(color: AppColors.muted)),
                      Text(money2(asDouble(d['total_earnings'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 25)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(tr('Available'), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                    Text(money2(asDouble(d['available'])), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.green)),
                  ]),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  period('Today', 'today', 'today_count'),
                  const SizedBox(width: 6),
                  period('This Week', 'week', 'week_count'),
                  const SizedBox(width: 6),
                  period('This Month', 'month', 'month_count'),
                  const SizedBox(width: 6),
                  period('This Year', 'year', null),
                ]),
                if (asDouble(d['gifts_month']) > 0) ...[
                  const SizedBox(height: 10),
                  Text(tr('🎁 {amount} from gifts this month', {'amount': money2(asDouble(d['gifts_month']))}),
                      style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Last 7 Days'), style: AppText.display(size: 16)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 140,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final x in daily)
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          if (asDouble(x['amount']) > 0) Text('₹${asDouble(x['amount']).round()}', style: const TextStyle(fontSize: 9, color: AppColors.muted)),
                          const SizedBox(height: 2),
                          Container(
                            width: 18,
                            height: 4 + 100 * asDouble(x['amount']) / max,
                            decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(6)),
                          ),
                          const SizedBox(height: 4),
                          Text(DateFormat('E').format(DateTime.parse(x['date'])), style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                Expanded(
                    child:
                        OutlinedButton.icon(onPressed: () => push(context, const PayoutDetailsScreen()), icon: const Icon(Icons.percent), label: Text(tr('Commission')))),
                const SizedBox(width: 10),
                Expanded(
                    child: ElevatedButton.icon(
                        onPressed: () async {
                          await push(context, const WithdrawScreen());
                          reload();
                        },
                        icon: const Icon(Icons.account_balance),
                        label: Text(tr('Withdraw')))),
              ]),
            ),
            const AstroSection('Recent Earnings'),
            if (asMapList(d['recent']).isEmpty)
              const EmptyView(icon: Icons.receipt_long_outlined, title: 'No earnings yet', subtitle: 'Completed paid consultations appear here.'),
            for (final c in asMapList(d['recent']))
              AstroCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(children: [
                  CircleAvatar(
                    backgroundColor: AppColors.soft,
                    child:
                        Icon(c['type'] == 'chat' ? Icons.chat_bubble_outline : (c['type'] == 'audio' ? Icons.call : Icons.videocam), color: AppColors.orange, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${c['user_name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${formatDuration(asInt(c['duration_seconds']))} • ${dateTimeLabel(asDate(c['created_at']))}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('+ ${money2(asDouble(c['earning']))}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.green)),
                    Text('${tr('of')} ${money2(asDouble(c['amount']))}', style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
                  ]),
                ]),
              ),
          ],
        );
      },
    );
  }
}

/// "Commission & Payout Details".
class PayoutDetailsScreen extends StatelessWidget {
  const PayoutDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/pandit/earnings'),
      builder: (context, d, _) {
        final gross = asDouble(d['gross_month']);
        final pct = asDouble(d['commission_percent']);
        return PanditPage(
          title: 'Commission &',
          titleAccent: 'Payout',
          content: [
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(children: [
                KeyValueRow(label: 'Total consultation value (this month)', value: money2(gross)),
                KeyValueRow(label: 'Platform commission ($pct%)', value: '− ${money2(gross * pct / 100)}', valueColor: AppColors.danger),
                if (asDouble(d['gifts_month']) > 0)
                  KeyValueRow(label: 'Gifts received (after commission)', value: '+ ${money2(asDouble(d['gifts_month']))}', valueColor: AppColors.green),
                const Divider(),
                KeyValueRow(label: 'Net payout (this month)', value: money2(asDouble(d['month'])), bold: true, valueColor: AppColors.green),
              ]),
            ),
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(children: [
                KeyValueRow(label: 'Total earnings', value: money2(asDouble(d['total_earnings']))),
                if (asDouble(d['gifts_total']) > 0) KeyValueRow(label: '  of which gifts 🎁', value: money2(asDouble(d['gifts_total']))),
                KeyValueRow(label: 'Paid out', value: money2(asDouble(d['total_paid']))),
                KeyValueRow(label: 'Payout in process', value: money2(asDouble(d['pending_payout']))),
                KeyValueRow(label: 'Available to withdraw', value: money2(asDouble(d['available'])), bold: true),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: NoteBox(bullets: [
                tr('You earn {p}% of every paid consultation minute.', {'p': (100 - pct).toStringAsFixed(0)}),
                tr('Minimum withdrawal is {a}.', {'a': money2(asDouble(d['min_withdrawal']))}),
                tr('Payouts are transferred to your bank account within 2-3 working days.'),
              ]),
            ),
          ],
        );
      },
    );
  }
}

/// "Request Withdrawal": available balance, bank account, amount, history.
class WithdrawScreen extends StatefulWidget {
  const WithdrawScreen({super.key});

  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> {
  Map<String, dynamic>? _e;
  Map<String, dynamic>? _w;
  final _amount = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Api.get('/app/pandit/earnings'), Api.get('/app/pandit/withdrawals')]);
      if (mounted) {
        setState(() {
          _e = asMap(r[0]);
          _w = asMap(r[1]);
        });
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _request() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/pandit/withdrawals', {'amount': double.tryParse(_amount.text.trim()) ?? 0}));
      if (!mounted) return;
      setState(() => _w = r);
      _amount.clear();
      showSnack(context, tr('Withdrawal requested. You will be notified once it is paid.'));
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bank() async {
    final b = asMap(_e?['bank']);
    final c = {
      'bank_holder': TextEditingController(text: b['bank_holder']?.toString()),
      'bank_name': TextEditingController(text: b['bank_name']?.toString()),
      'bank_account': TextEditingController(),
      'bank_ifsc': TextEditingController(text: b['bank_ifsc']?.toString()),
      'upi_id': TextEditingController(text: b['upi_id']?.toString()),
    };
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (s) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(s).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Bank Details'), style: AppText.display(size: 20)),
          const SizedBox(height: 10),
          for (final (k, label) in [
            ('bank_holder', 'Account Holder Name'),
            ('bank_name', 'Bank Name'),
            ('bank_account', 'Account Number'),
            ('bank_ifsc', 'IFSC Code'),
            ('upi_id', 'UPI ID (optional)')
          ])
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                    controller: c[k],
                    decoration: InputDecoration(labelText: tr(label), hintText: k == 'bank_account' && b['bank_account'] != null ? b['bank_account'].toString() : null))),
          GradientButton('Save', onPressed: () => Navigator.pop(s, true)),
        ]),
      ),
    );
    if (ok != true) return;
    try {
      final data = {for (final e in c.entries) e.key: e.value.text.trim()};
      if (data['bank_account']!.isEmpty && b['bank_account'] != null) {
        if (!mounted) return;
        showSnack(context, tr('Enter the full account number to update bank details'), error: true);
        return;
      }
      final r = asMap(await Api.post('/app/pandit/bank', data));
      if (mounted) setState(() => _e = r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final w = _w;
    final bank = asMap(e?['bank']);
    return PanditPage(
      title: 'Request',
      titleAccent: 'Withdrawal',
      onRefresh: _load,
      content: e == null
          ? [const SkeletonList()]
          : [
              AstroCard(
                margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Available Balance'), style: const TextStyle(color: AppColors.muted)),
                      Text(money2(asDouble(e['available'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26, color: AppColors.green)),
                    ]),
                  ),
                  Text('${tr('Min')} ${money2(asDouble(e['min_withdrawal']))}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              AstroCard(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                onTap: _bank,
                child: Row(children: [
                  CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.account_balance, color: AppColors.orange)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: bank['bank_account'] == null && bank['upi_id'] == null
                        ? Text(tr('Add bank account / UPI'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.orange))
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${bank['bank_name'] ?? tr('Bank')} ${bank['bank_account'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text([bank['bank_holder'], bank['bank_ifsc'], bank['upi_id']].where((x) => x != null && '$x'.isNotEmpty).join(' • '),
                                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                          ]),
                  ),
                  const Icon(Icons.edit_outlined, color: AppColors.muted),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: TextField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr('Withdrawal Amount'), prefixIcon: const Icon(Icons.currency_rupee))),
              ),
              const AstroSection('Withdrawal History'),
              if (asMapList(w?['items']).isEmpty)
                Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(tr('No withdrawals yet.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))),
              for (final x in asMapList(w?['items']))
                AstroCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(money2(asDouble(x['amount'])), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${x['method'] ?? ''} • ${dateTimeLabel(asDate(x['created_at']))}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                        if ((x['paid_ref'] ?? '').toString().isNotEmpty) Text('${tr('Ref')}: ${x['paid_ref']}', style: const TextStyle(fontSize: 11.5)),
                      ]),
                    ),
                    StatusPill(switch (x['status']) { 'paid' => 'completed', 'rejected' => 'rejected', _ => 'pending' }, label: x['status'].toString()),
                  ]),
                ),
            ],
      bottom: GradientButton('Request Withdrawal', icon: Icons.send, busy: _busy, onPressed: e == null ? null : _request),
    );
  }
}
