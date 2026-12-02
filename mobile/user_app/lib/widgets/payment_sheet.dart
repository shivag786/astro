import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// After a donation / pooja booking is created: pay via any UPI app, then submit the UTR.
/// [kind] is 'donation' or 'booking'.
Future<void> showPaymentSheet(BuildContext context, {required String kind, required Map<String, dynamic> record}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _PaymentSheet(kind: kind, record: record),
  );
}

class _PaymentSheet extends StatefulWidget {
  final String kind;
  final Map<String, dynamic> record;

  const _PaymentSheet({required this.kind, required this.record});

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _utr = TextEditingController();
  bool _openedUpi = false;
  bool _busy = false;
  bool _done = false;

  String? get _upi => widget.record['upi_link']?.toString();
  double get _amount => asDouble(widget.record['amount']);

  @override
  void dispose() {
    _utr.dispose();
    super.dispose();
  }

  Future<void> _payUpi() async {
    final ok = await launchUrl(Uri.parse(_upi!), mode: LaunchMode.externalApplication);
    if (!mounted) return;
    if (!ok) {
      showSnack(context, tr('No UPI app found on this phone'), error: true);
    } else {
      setState(() => _openedUpi = true);
    }
  }

  Future<void> _submit() async {
    if (_utr.text.trim().length < 6) {
      showSnack(context, tr('Please enter the UPI transaction ID / UTR (from your UPI app)'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final path = widget.kind == 'donation' ? 'donations' : 'bookings';
      await Api.post('/app/$path/${widget.record['id']}/payment', {'payment_ref': _utr.text.trim()});
      if (mounted) setState(() => _done = true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.kind == 'donation' ? tr('Donation registered 🙏') : tr('Pooja booked 🙏');
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 18),
        Icon(_done ? Icons.verified : Icons.temple_hindu, size: 52, color: _done ? AppColors.green : AppColors.saffron),
        const SizedBox(height: 10),
        Text(_done ? tr('Thank you! Payment submitted') : title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(formatMoney(_amount), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.saffronDark)),
        const SizedBox(height: 14),
        if (_done)
          Text(tr('Our team will verify the payment shortly. You can track it in Bookings.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))
        else if (_upi == null)
          Text(tr('Our team will contact you to complete the payment. You can track it in Bookings.'),
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))
        else ...[
          ElevatedButton.icon(
            onPressed: _payUpi,
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: Text(tr('Pay with UPI (GPay, PhonePe, Paytm)')),
          ),
          if (_openedUpi) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _utr,
              decoration: InputDecoration(labelText: tr('UPI transaction ID / UTR'), prefixIcon: const Icon(Icons.receipt_long)),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _busy ? null : _submit, child: Text(_busy ? tr('Submitting…') : tr('I have paid'))),
          ] else
            TextButton(onPressed: () => setState(() => _openedUpi = true), child: Text(tr('Already paid? Enter transaction ID'))),
        ],
        const SizedBox(height: 10),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(_done || _upi == null ? tr('Done') : tr('Pay later'))),
      ]),
    );
  }
}
