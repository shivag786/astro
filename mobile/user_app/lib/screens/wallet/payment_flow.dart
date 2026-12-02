import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Finishes a payment created by the API (wallet recharge or store order) for the active gateway:
/// - test: already successful
/// - upi: opens any UPI app, then asks for the UTR (admin verifies it)
/// - razorpay: opens the Razorpay payment page, then re-checks the status
/// Returns the latest payment map (status: success / submitted / pending / failed).
Future<Map<String, dynamic>> completePayment(BuildContext context, Map<String, dynamic> payment) async {
  if (payment['status'] == 'success' || payment['status'] == 'submitted') return payment;
  final r = await showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _PaymentSheet(payment: payment),
  );
  return r ?? payment;
}

class _PaymentSheet extends StatefulWidget {
  final Map<String, dynamic> payment;

  const _PaymentSheet({required this.payment});

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> with WidgetsBindingObserver {
  late Map<String, dynamic> _p = widget.payment;
  final _utr = TextEditingController();
  bool _opened = false;
  bool _busy = false;

  bool get _upi => _p['gateway'] == 'upi';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _utr.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _opened && !_upi) _refresh();
  }

  Future<void> _open() async {
    final url = (_upi ? _p['upi_link'] : _p['pay_url'])?.toString() ?? '';
    if (url.isEmpty) {
      showSnack(context, tr('Payment link is not available. Please contact support.'), error: true);
      return;
    }
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!mounted) return;
    if (!ok) {
      showSnack(context, tr(_upi ? 'No UPI app found on this phone' : 'Could not open the payment page'), error: true);
    } else {
      setState(() => _opened = true);
    }
  }

  Future<void> _refresh() async {
    setState(() => _busy = true);
    try {
      _p = asMap(await Api.get('/app/payments/${_p['id']}'));
      if (!mounted) return;
      if (_p['status'] == 'success' || _p['status'] == 'failed') Navigator.pop(context, _p);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitUtr() async {
    if (_utr.text.trim().length < 6) {
      showSnack(context, tr('Please enter the UPI transaction ID / UTR (from your UPI app)'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/payments/${_p['id']}/utr', {'utr': _utr.text.trim()}));
      if (mounted) Navigator.pop(context, r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 4, 22, MediaQuery.of(context).viewInsets.bottom + 22),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.lock_outline, color: AppColors.green),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('Secure Payment'), style: AppText.display(size: 20))),
          IconButton(onPressed: () => Navigator.pop(context, _p), icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(child: Text(tr('Amount to pay'), style: const TextStyle(color: AppColors.muted))),
            Text(money2(asDouble(_p['amount'])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
          ]),
        ),
        const SizedBox(height: 16),
        if (_upi) ...[
          Text(tr('1. Pay with any UPI app (Google Pay, PhonePe, Paytm, BHIM)'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          GradientButton('Pay with UPI app', icon: Icons.open_in_new, onPressed: _open),
          const SizedBox(height: 18),
          Text(tr('2. Enter the UPI transaction ID / UTR shown in your UPI app'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(controller: _utr, decoration: InputDecoration(hintText: tr('12-digit UTR number'), prefixIcon: const Icon(Icons.receipt_long_outlined))),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _busy ? null : _submitUtr, child: Text(tr('Submit for verification'))),
          const SizedBox(height: 8),
          Text(tr('We confirm it as soon as we verify the payment (usually within a few minutes).'),
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ] else ...[
          Text(tr('You will be taken to our secure payment page (UPI, cards, net banking, wallets). Come back to the app after paying.'),
              style: const TextStyle(color: AppColors.muted, height: 1.4)),
          const SizedBox(height: 14),
          GradientButton(_opened ? 'Open payment page again' : 'Proceed to Pay', icon: Icons.open_in_new, onPressed: _open),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: _busy ? null : _refresh, child: Text(tr(_busy ? 'Checking…' : 'I have paid – check status'))),
        ],
      ]),
    );
  }
}

/// Full-screen success / pending result after a payment.
class PaymentResultScreen extends StatelessWidget {
  final Map<String, dynamic> payment;
  final String title;
  final List<Widget> details;
  final String doneLabel;

  const PaymentResultScreen({super.key, required this.payment, required this.title, this.details = const [], this.doneLabel = 'Done'});

  @override
  Widget build(BuildContext context) {
    final status = payment['status']?.toString() ?? 'pending';
    final ok = status == 'success';
    final pending = status == 'submitted' || status == 'pending';
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const SizedBox(height: 30),
          ResultHero(
            success: ok || pending,
            icon: pending ? Icons.hourglass_top_rounded : null,
            title: ok ? title : (pending ? 'Payment under verification' : 'Payment failed'),
            message: ok
                ? null
                : pending
                    ? 'We will confirm your payment shortly. You will get a notification once it is verified.'
                    : 'Your payment could not be completed. If money was deducted, it will be refunded.',
          ),
          const SizedBox(height: 20),
          ...details,
        ]),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: GradientButton(doneLabel, onPressed: () => Navigator.pop(context, true))),
      ),
    );
  }
}
