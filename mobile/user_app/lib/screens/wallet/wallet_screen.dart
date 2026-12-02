import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../actions.dart';
import '../../state.dart';
import '../../widgets/page.dart';
import '../profile/support_screens.dart';
import 'offers_screen.dart';
import 'recharge_screen.dart';
import 'refunds_screen.dart';

const _kindIcon = {
  'recharge': Icons.add,
  'consultation': Icons.remove,
  'order': Icons.shopping_bag_outlined,
  'bonus': Icons.card_giftcard,
  'refund': Icons.replay,
  'adjustment': Icons.tune,
};

/// One transaction row (green + for credits, red − for debits).
class TxnTile extends StatelessWidget {
  final Map<String, dynamic> t;

  const TxnTile(this.t, {super.key});

  @override
  Widget build(BuildContext context) {
    final credit = t['direction'] == 'credit';
    final kind = t['kind'].toString();
    final color = kind == 'bonus' ? AppColors.orange : (kind == 'refund' ? AppColors.info : (credit ? AppColors.green : AppColors.danger));
    return InkWell(
      onTap: () => push(context, TransactionDetailScreen(id: asInt(t['id']))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          CircleAvatar(radius: 18, backgroundColor: color, child: Icon(_kindIcon[kind] ?? Icons.swap_horiz, color: Colors.white, size: 19)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
              Text('${t['subtitle'] ?? ''}${(t['subtitle'] ?? '').toString().isEmpty ? '' : ' • '}${dateTimeLabel(asDate(t['created_at']))}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${credit ? '+' : '−'} ${money2(asDouble(t['amount']))}',
                style: TextStyle(color: credit ? AppColors.green : AppColors.danger, fontWeight: FontWeight.w700)),
            Text(tr(t['status'] == 'success' ? 'Success' : t['status'].toString()), style: const TextStyle(color: AppColors.green, fontSize: 11)),
          ]),
          const Icon(Icons.chevron_right, color: AppColors.muted, size: 20),
        ]),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final Map<String, dynamic> d;

  const _BalanceCard(this.d);

  @override
  Widget build(BuildContext context) {
    return AstroCard(
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(gradient: AppColors.heroGradient, shape: BoxShape.circle),
          child: const Icon(Icons.account_balance_wallet, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Current Balance'), style: const TextStyle(color: AppColors.muted)),
            Text(money2(asDouble(d['balance'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26)),
          ]),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 14)),
          onPressed: () => push(context, const RechargeScreen()),
          icon: const Icon(Icons.add, size: 18),
          label: Text(tr('Add Money')),
        ),
      ]),
    );
  }
}

/// "My Wallet": balance, totals, bonus banner, shortcuts and recent transactions.
class WalletScreen extends StatefulWidget {
  final bool embedded;

  const WalletScreen({super.key, this.embedded = false});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/wallet'));
      AppState.instance.setWallet(asDouble(r['balance']));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_d == null) {
        setState(() => _error = e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    }
  }

  Future<void> _open(Widget w) async {
    await push(context, w);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          AstroHeader(showBack: !widget.embedded, title: 'My Wallet', subtitle: 'Manage your balance and recharge to consult astrologers.'),
          if (d == null)
            LoadingOrError(error: _error, onRetry: _retry)
          else ...[
            Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: _BalanceCard(d)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: AstroCard(
                child: Row(children: [
                  _total(Icons.north_east, AppColors.green, 'Total Added', asDouble(d['total_added'])),
                  _total(Icons.south_east, AppColors.danger, 'Total Used', asDouble(d['total_used'])),
                  _total(Icons.card_giftcard, AppColors.orange, 'Bonus Balance', asDouble(d['bonus_balance'])),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: AstroCard(
                color: const Color(0xFFFFF4EA),
                onTap: () => _open(const OffersScreen()),
                child: Row(children: [
                  Icon(Icons.redeem, color: AppColors.orange, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Get Bonus on Recharge'), style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
                      Text(tr('Add money to your wallet and get extra bonus balance for free consultations.'),
                          style: const TextStyle(fontSize: 12, color: AppColors.ink)),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: AppColors.orange),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
              child: Row(children: [
                for (final (icon, label, color, page) in [
                  (Icons.receipt_long_outlined, 'Transaction History', AppColors.info, const TransactionsScreen() as Widget),
                  (Icons.local_offer_outlined, 'Offers & Coupons', AppColors.orange, const OffersScreen() as Widget),
                  (Icons.replay_circle_filled_outlined, 'Refund Status', AppColors.violet, const RefundsScreen() as Widget),
                  (Icons.support_agent, 'Help & Support', AppColors.green, const HelpSupportScreen() as Widget),
                ])
                  Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FeatureTile(icon: icon, label: label, color: color, onTap: () => _open(page)))),
              ]),
            ),
            AstroSection('Recent Transactions', onTap: () => _open(const TransactionsScreen())),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AstroCard(
                padding: EdgeInsets.zero,
                child: asMapList(d['recent']).isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(tr('No transactions yet'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)))
                    : Column(children: asMapList(d['recent']).map((t) => TxnTile(t)).toList()),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _total(IconData icon, Color color, String label, double v) => Expanded(
        child: Row(children: [
          CircleAvatar(radius: 16, backgroundColor: color.withAlpha(28), child: Icon(icon, color: color, size: 17)),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
              Text(money2(v), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
        ]),
      );
}

/// "Transaction History": balance, type filter, date range.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  static const _kinds = ['', 'added', 'used', 'bonus', 'refund'];
  int _kind = 0;
  DateTimeRange? _range;
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    final f = DateFormat('yyyy-MM-dd');
    try {
      final r = asMap(await Api.get('/app/wallet/transactions', query: {
        'kind': _kinds[_kind],
        'from': _range == null ? null : f.format(_range!.start),
        'to': _range == null ? null : f.format(_range!.end),
      }));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_d == null) {
        setState(() => _error = e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final f = DateFormat('d MMM yyyy');
    return AstroPage(
      title: 'Transaction History',
      subtitle: 'View all your wallet transactions and payment details.',
      actions: const [],
      onRefresh: _load,
      content: [
        if (d != null) Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: _BalanceCard(d)),
        const SizedBox(height: 12),
        SegmentTabs(
          labels: const ['All', 'Added', 'Used', 'Bonus', 'Refund'],
          icons: const [null, Icons.north_east, Icons.south_east, Icons.card_giftcard, Icons.replay],
          index: _kind,
          onChanged: (i) {
            setState(() => _kind = i);
            _load();
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.ink, side: const BorderSide(color: AppColors.line), minimumSize: const Size(0, 44)),
                onPressed: () async {
                  final r = await showDateRangePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now(), initialDateRange: _range);
                  if (r == null) return;
                  setState(() => _range = r);
                  _load();
                },
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(_range == null ? tr('All dates') : '${f.format(_range!.start)} – ${f.format(_range!.end)}', style: const TextStyle(fontSize: 12.5)),
              ),
            ),
            if (_range != null)
              IconButton(
                onPressed: () {
                  setState(() => _range = null);
                  _load();
                },
                icon: const Icon(Icons.close),
              ),
          ]),
        ),
        if (d == null)
          LoadingOrError(error: _error, onRetry: _retry)
        else if (asMapList(d['items']).isEmpty)
          const EmptyView(icon: Icons.receipt_long_outlined, title: 'No transactions', subtitle: 'Nothing found for this filter.')
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AstroCard(padding: EdgeInsets.zero, child: Column(children: asMapList(d['items']).map((t) => TxnTile(t)).toList())),
          ),
      ],
    );
  }
}

/// "Transaction Details" with payment information.
class TransactionDetailScreen extends StatelessWidget {
  final int id;

  const TransactionDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/wallet/transactions/$id'),
      builder: (context, t, _) {
        final credit = t['direction'] == 'credit';
        final p = asMap(t['payment']);
        return AstroPage(
          title: 'Transaction Details',
          subtitle: 'Complete details of your wallet transaction.',
          actions: const [],
          content: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: AstroCard(
                child: Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: credit ? AppColors.green : AppColors.danger,
                    child: Icon(credit ? Icons.add : Icons.remove, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t['title'].toString(), style: AppText.display(size: 17)),
                      Text('${credit ? '+' : '−'} ${money2(asDouble(t['amount']))}',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24, color: credit ? AppColors.green : AppColors.danger)),
                      Text(dateTimeLabel(asDate(t['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  StatusPill(t['status'].toString()),
                ]),
              ),
            ),
            const AstroSection('Payment Details'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AstroCard(
                child: Column(children: [
                  KeyValueRow(icon: Icons.tag, label: 'Transaction ID', value: t['code'].toString()),
                  if ((t['subtitle'] ?? '').toString().isNotEmpty) KeyValueRow(icon: Icons.notes, label: 'Details', value: t['subtitle'].toString()),
                  if (p.isNotEmpty) ...[
                    KeyValueRow(icon: Icons.payment, label: 'Payment Method', value: '${(p['method'] ?? '').toString().toUpperCase()} (${p['gateway']})'),
                    if ((p['utr'] ?? p['gateway_ref']) != null) KeyValueRow(icon: Icons.numbers, label: 'Reference ID', value: (p['utr'] ?? p['gateway_ref']).toString()),
                  ],
                  KeyValueRow(icon: Icons.verified_outlined, label: 'Status', value: tr('Success'), valueColor: AppColors.green),
                  KeyValueRow(icon: Icons.event, label: 'Date & Time', value: dateTimeLabel(asDate(t['created_at']))),
                  KeyValueRow(icon: Icons.account_balance_wallet_outlined, label: 'Amount', value: money2(asDouble(t['main_amount']))),
                  if (asDouble(t['bonus_amount']) > 0)
                    KeyValueRow(icon: Icons.card_giftcard, label: 'Bonus Amount', value: money2(asDouble(t['bonus_amount'])), valueColor: AppColors.green),
                  KeyValueRow(icon: Icons.savings_outlined, label: 'Total', value: money2(asDouble(t['amount'])), bold: true),
                  if (t['balance_after'] != null) KeyValueRow(icon: Icons.account_balance, label: 'Balance After', value: money2(asDouble(t['balance_after']))),
                ]),
              ),
            ),
            if (asDouble(t['bonus_amount']) > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: NoteBox(
                    kind: 'success',
                    icon: Icons.redeem,
                    title: 'You received ${money2(asDouble(t['bonus_amount']))} bonus!',
                    text: 'Use your bonus balance for consultations with astrologers.'),
              ),
          ],
        );
      },
    );
  }
}
