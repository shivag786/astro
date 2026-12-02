import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../actions.dart';
import '../screens/wallet/payment_flow.dart';
import '../state.dart';

/// How a donation / pooja / membership is paid.
enum PayMethod { wallet, online }

/// Two aligned cards: "Wallet (balance)" and "UPI, cards & more". The wallet card shows "Add money" when the balance is short.
class PayMethodPicker extends StatelessWidget {
  final PayMethod value;
  final ValueChanged<PayMethod> onChanged;
  final double amount;
  final double balance;

  const PayMethodPicker({super.key, required this.value, required this.onChanged, required this.amount, required this.balance});

  @override
  Widget build(BuildContext context) {
    final short = balance + .001 < amount;
    Widget card(PayMethod m, IconData icon, String title, String sub, {Widget? extra}) {
      final on = value == m;
      return Expanded(
        child: Pressable(
          child: GestureDetector(
            onTap: () => onChanged(m),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 112,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: on ? AppColors.cream : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: on ? AppColors.orange : AppColors.line, width: on ? 1.8 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, color: on ? AppColors.orange : AppColors.muted),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, key: ValueKey(on), color: on ? AppColors.orange : AppColors.line, size: 20),
                  ),
                ]),
                const Spacer(),
                Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: m == PayMethod.wallet && short ? AppColors.danger : AppColors.muted)),
                if (extra != null) extra,
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('Pay with'), style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Row(children: [
        card(PayMethod.wallet, Icons.account_balance_wallet_outlined, 'Wallet', tr('Balance {amount}', {'amount': formatMoney(balance)})),
        const SizedBox(width: 10),
        card(PayMethod.online, Icons.qr_code_2, 'UPI, cards & more', tr('Google Pay, PhonePe, cards…')),
      ]),
      if (value == PayMethod.wallet && short)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Expanded(
                child: Text(tr('Add {amount} to pay from the wallet', {'amount': formatMoney(amount - balance)}),
                    style: const TextStyle(color: AppColors.danger, fontSize: 12.5))),
            TextButton(onPressed: () => openTopUp(context), child: Text(tr('Add money'))),
          ]),
        ),
    ]);
  }
}

/// After the API answered {…, payment}: finish an online payment (gateway / UPI sheet) when there is one.
/// Returns the payment status: 'success' (or 'wallet' when paid from the wallet), 'submitted', 'pending' or 'failed'.
Future<String> finishPayment(BuildContext context, Map<String, dynamic> res) async {
  final p = asMap(res['payment']);
  AppState.instance.refresh();
  if (p.isEmpty) return 'wallet';
  final done = await completePayment(context, p);
  AppState.instance.refresh();
  return done['status']?.toString() ?? 'pending';
}

/// One line of public donor activity ("Asha donated ₹501 · Anna Daan · 2h ago").
class DonorFeedTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool dense;

  const DonorFeedTile({super.key, required this.item, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final anon = item['anonymous'] == true;
    final amount = item['amount'];
    return Padding(
      padding: EdgeInsets.symmetric(vertical: dense ? 6 : 8),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: anon ? AppColors.soft : AppColors.goldLight),
          child: anon ? Icon(Icons.volunteer_activism, size: 20, color: AppColors.orange) : Text(item['icon']?.toString() ?? '🙏', style: const TextStyle(fontSize: 20)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: anon ? tr('A devotee') : item['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: ' ${tr('donated')} '),
                if (amount != null) TextSpan(text: formatMoney(asDouble(amount)), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.green)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
                [tr(item['category']?.toString() ?? ''), if (item['temple_name'] != null) item['temple_name'], timeAgo(asDate(item['at']))]
                    .where((x) => x.toString().isNotEmpty)
                    .join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

/// Horizontal progress steps (Booked → Confirmed → Performed).
class StatusSteps extends StatelessWidget {
  final List<Map<String, dynamic>> steps;
  final bool cancelled;

  const StatusSteps({super.key, required this.steps, this.cancelled = false});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < steps.length; i++) ...[
        Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cancelled ? AppColors.line : (steps[i]['done'] == true ? AppColors.green : Colors.white),
              border: Border.all(color: steps[i]['done'] == true && !cancelled ? AppColors.green : AppColors.line, width: 2),
            ),
            child: Icon(steps[i]['done'] == true ? Icons.check : Icons.circle,
                size: steps[i]['done'] == true ? 17 : 8, color: steps[i]['done'] == true ? Colors.white : AppColors.line),
          ),
          const SizedBox(height: 4),
          Text(tr(steps[i]['label']?.toString() ?? ''),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: steps[i]['done'] == true ? AppColors.ink : AppColors.muted)),
        ]),
        if (i < steps.length - 1)
          Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.only(bottom: 18, left: 4, right: 4),
              color: steps[i + 1]['done'] == true && !cancelled ? AppColors.green : AppColors.line,
            ),
          ),
      ],
    ]);
  }
}
