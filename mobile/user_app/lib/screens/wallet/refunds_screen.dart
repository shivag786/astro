import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../actions.dart';
import '../../widgets/page.dart';
import 'recharge_screen.dart';

/// "Refund Status": balance + filterable list of refunds.
class RefundsScreen extends StatefulWidget {
  const RefundsScreen({super.key});

  @override
  State<RefundsScreen> createState() => _RefundsScreenState();
}

class _RefundsScreenState extends State<RefundsScreen> {
  static const _filters = ['', 'completed', 'processing', 'failed', 'cancelled'];
  int _f = 0;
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
      final r = asMap(await Api.get('/app/refunds', query: {'status': _filters[_f]}));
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
    return AstroPage(
      title: 'Refund Status',
      subtitle: 'Track the status of your refund requests.',
      actions: const [],
      onRefresh: _load,
      content: [
        if (d != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: AstroCard(
              child: Row(children: [
                CircleAvatar(radius: 24, backgroundColor: AppColors.soft, child: Icon(Icons.account_balance_wallet, color: AppColors.orange)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Current Balance'), style: const TextStyle(color: AppColors.muted)),
                    Text(money2(asDouble(d['balance'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
                  ]),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => push(context, const RechargeScreen()),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(tr('Add Money')),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 12),
        SegmentTabs(
          labels: const ['All', 'Completed', 'Processing', 'Failed', 'Cancelled'],
          index: _f,
          onChanged: (i) {
            setState(() => _f = i);
            _load();
          },
        ),
        const SizedBox(height: 12),
        if (d == null)
          LoadingOrError(error: _error, onRetry: _retry)
        else if (asMapList(d['items']).isEmpty)
          const EmptyView(icon: Icons.replay, title: 'No refunds', subtitle: 'Refunds for cancelled orders or consultations appear here.')
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AstroCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final r in asMapList(d['items']))
                  InkWell(
                    onTap: () => push(context, RefundDetailScreen(id: asInt(r['id']))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Row(children: [
                        CircleAvatar(
                            radius: 18,
                            backgroundColor: StatusPill.colorOf(_tone(r['status'])).withAlpha(30),
                            child: Icon(_icon(r['status']), color: StatusPill.colorOf(_tone(r['status'])), size: 20)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                            Text(dateTimeLabel(asDate(r['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                          ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(money2(asDouble(r['amount'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          StatusPill(_tone(r['status']), label: _label(r['status'])),
                        ]),
                        const Icon(Icons.chevron_right, color: AppColors.muted),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
      ],
    );
  }
}

String _tone(dynamic s) => switch (s) { 'completed' => 'completed', 'failed' => 'failed', 'cancelled' => 'cancelled', _ => 'processing' };
String _label(dynamic s) => switch (s) { 'completed' => 'Completed', 'failed' => 'Failed', 'cancelled' => 'Cancelled', _ => 'Processing' };
IconData _icon(dynamic s) => switch (s) { 'completed' => Icons.check_circle, 'failed' => Icons.cancel, 'cancelled' => Icons.block, _ => Icons.schedule };

/// "Refund Details": timeline and refund information.
class RefundDetailScreen extends StatelessWidget {
  final int id;

  const RefundDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/refunds/$id'),
      builder: (context, r, _) {
        final steps = asMapList(r['steps']);
        final current = steps.lastIndexWhere((s) => s['done'] == true);
        return AstroPage(
          title: 'Refund Details',
          subtitle: 'Complete information about your refund request.',
          actions: const [],
          content: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: AstroCard(
                child: Row(children: [
                  CircleAvatar(radius: 24, backgroundColor: AppColors.soft, child: Icon(Icons.schedule, color: AppColors.orange)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${tr('Initiated on')} ${dateTimeLabel(asDate(r['created_at']))}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      Text('${tr('Refund ID')}: ${r['code']}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  Column(children: [
                    Text(money2(asDouble(r['amount'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    StatusPill(_tone(r['status']), label: _label(r['status'])),
                  ]),
                ]),
              ),
            ),
            const AstroSection('Refund Timeline'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AstroCard(
                child: Column(children: [
                  for (var i = 0; i < steps.length; i++)
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Column(children: [
                          Icon(
                            steps[i]['done'] == true
                                ? (i == current && r['status'] != 'completed' ? Icons.radio_button_checked : Icons.check_circle)
                                : Icons.radio_button_unchecked,
                            color: steps[i]['done'] == true ? (i == current && r['status'] != 'completed' ? AppColors.orange : AppColors.green) : AppColors.line,
                          ),
                          if (i < steps.length - 1) Expanded(child: Container(width: 2, color: steps[i + 1]['done'] == true ? AppColors.green : AppColors.line)),
                        ]),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(tr(steps[i]['label'].toString()),
                                  style: TextStyle(fontWeight: FontWeight.w600, color: i == current && r['status'] != 'completed' ? AppColors.orange : AppColors.ink)),
                              Text(tr(_stepText(steps[i]['status'].toString())), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                            ]),
                          ),
                        ),
                        Text(steps[i]['at'] == null ? '—' : dateTimeLabel(asDate(steps[i]['at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                      ]),
                    ),
                ]),
              ),
            ),
            const AstroSection('Refund Information'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AstroCard(
                child: Column(children: [
                  KeyValueRow(label: 'Refund ID', value: r['code'].toString()),
                  if ((r['ref_label'] ?? '').toString().isNotEmpty) KeyValueRow(label: 'Consultation / Service', value: r['ref_label'].toString()),
                  KeyValueRow(label: 'Payment Method', value: (r['payment_method'] ?? '—').toString().toUpperCase()),
                  KeyValueRow(label: 'Refund To', value: tr(r['refund_to'] == 'wallet' ? 'Astrovani Wallet' : 'Original payment method')),
                  KeyValueRow(label: 'Refund Amount', value: money2(asDouble(r['amount'])), bold: true),
                  KeyValueRow(label: 'Initiated On', value: dateTimeLabel(asDate(r['created_at']))),
                  KeyValueRow(label: 'Estimated Refund Time', value: tr(r['refund_to'] == 'wallet' ? 'Instant' : '3-5 Business Days')),
                  if ((r['admin_note'] ?? '').toString().isNotEmpty) KeyValueRow(label: 'Note', value: r['admin_note'].toString()),
                ]),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: NoteBox(kind: 'note', title: 'Important Information', bullets: [
                'Refunds are processed to the original payment method.',
                'It may take 3-5 business days to reflect in your account.',
                'For any queries, contact our support team.',
              ]),
            ),
          ],
        );
      },
    );
  }

  String _stepText(String s) => switch (s) {
        'requested' => 'Your refund request has been submitted successfully.',
        'under_review' => 'We are verifying your request. This may take up to 1-2 business days.',
        'initiated' => 'Once approved, the refund will be initiated to your original payment method.',
        _ => 'Amount will reflect in your account.',
      };
}
