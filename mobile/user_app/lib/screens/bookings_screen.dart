import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../widgets/login_prompt.dart';
import 'donation_screen.dart';
import 'epooja_screen.dart';

const _statusColor = {
  'pending': Colors.orange,
  'confirmed': Color(0xFF1E88E5),
  'completed': AppColors.green,
  'cancelled': AppColors.danger,
  'unpaid': Colors.orange,
  'submitted': Color(0xFF1E88E5),
  'paid': AppColors.green,
  'failed': AppColors.danger,
  'refunded': AppColors.muted,
};

const _statusLabel = {'pending': 'Booked', 'confirmed': 'Confirmed', 'completed': 'Performed', 'cancelled': 'Cancelled'};
const _paymentLabel = {'unpaid': 'Payment pending', 'submitted': 'Under verification', 'paid': 'Paid', 'failed': 'Payment failed', 'refunded': 'Refunded to wallet'};

/// My e-pooja bookings, donations (with receipts) and consultations.
class BookingsScreen extends StatefulWidget {
  final bool active;
  final int initialTab;

  const BookingsScreen({super.key, this.active = true, this.initialTab = 0});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  late int _tab = widget.initialTab;
  List<Map<String, dynamic>>? _bookings;
  List<Map<String, dynamic>>? _donations;
  double _donated = 0;
  String? _error;
  bool _requested = false;

  @override
  void didUpdateWidget(covariant BookingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  Future<void> _load() async {
    if (!context.read<Session>().loggedIn) return;
    try {
      final r = await Future.wait([Api.get('/app/bookings'), Api.get('/app/donations')]);
      if (mounted) {
        setState(() {
          _bookings = asMapList(asMap(r[0])['items']);
          _donations = asMapList(asMap(r[1])['items']);
          _donated = asDouble(asMap(r[1])['total']);
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<Session>().loggedIn) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('My Bookings'))),
        body: const GuestPrompt(icon: Icons.event_note_outlined, message: 'Login to see your poojas, donations and consultations'),
      );
    }
    if (!_requested) {
      _requested = true;
      _load();
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('Poojas & Donations'))),
      body: Column(children: [
        SegmentTabs(labels: const ['E-Pooja', 'Donations', 'Consultations'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 8),
        Expanded(
          child: _tab == 2
              ? HistoryScreen(active: widget.active && _tab == 2, showAppBar: false)
              : _bookings == null
                  ? LoadingOrError(
                      error: _error,
                      onRetry: () {
                        setState(() => _error = null);
                        _load();
                      })
                  : RefreshIndicator(onRefresh: _load, child: _tab == 0 ? _bookingList() : _donationList()),
        ),
      ]),
    );
  }

  Widget _bookingList() {
    if (_bookings!.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 40),
        EmptyView(
          icon: Icons.local_fire_department,
          title: 'No pooja bookings yet',
          subtitle: 'Book a pooja performed in your name and gotra by verified pandits.',
          action: SizedBox(width: 200, child: OutlinedButton(onPressed: () => push(context, const EPoojaScreen()), child: Text(tr('Book E-Pooja')))),
        ),
      ]);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: _bookings!.length,
      itemBuilder: (_, i) {
        final b = _bookings![i];
        final date = DateTime.tryParse(b['booking_date']?.toString() ?? '');
        final ps = b['payment_status']?.toString() ?? 'unpaid';
        return FadeSlideIn(
          index: i % 8,
          child: AstroCard(
            margin: const EdgeInsets.only(bottom: 10),
            onTap: () async {
              await push(context, PoojaBookingScreen(id: asInt(b['id'])));
              _load();
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(b['pooja_name']?.toString() ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                Tag(_statusLabel[b['status']] ?? (b['status'] ?? '').toString(), color: _statusColor[b['status']] ?? AppColors.muted),
              ]),
              const SizedBox(height: 4),
              Text(
                  [
                    if (date != null) DateFormat('EEE, d MMM yyyy').format(date),
                    b['devotee_name'],
                    if ((b['package_name'] ?? '').toString().isNotEmpty) b['package_name'],
                  ].join(' • '),
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 8),
              Row(children: [
                Text(formatMoney(asDouble(b['amount'])), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.saffronDark)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(tr(_paymentLabel[ps] ?? ps), style: TextStyle(color: _statusColor[ps] ?? AppColors.muted, fontWeight: FontWeight.w600, fontSize: 12.5))),
                if ((b['video_url'] ?? '').toString().isNotEmpty) const Tag('Video', icon: Icons.play_circle_outline, color: AppColors.violet),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ]),
            ]),
          ),
        );
      },
    );
  }

  Widget _donationList() {
    if (_donations!.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 40),
        EmptyView(
          icon: Icons.volunteer_activism,
          title: 'No donations yet',
          subtitle: 'Your donations and receipts will appear here.',
          action: SizedBox(width: 200, child: OutlinedButton(onPressed: () => push(context, const DonationScreen()), child: Text(tr('Donate now')))),
        ),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
      if (_donated > 0)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [AppColors.goldLight, AppColors.cream]), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Text('🙏', style: TextStyle(fontSize: 28)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Your total seva'), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                Text(formatMoney(_donated), style: AppText.display(size: 22)),
              ]),
            ),
          ]),
        ),
      for (final (i, d) in _donations!.indexed)
        FadeSlideIn(
          index: i % 8,
          child: AstroCard(
            margin: const EdgeInsets.only(bottom: 10),
            onTap: () async {
              await push(context, DonationReceiptScreen(id: asInt(d['id'])));
              _load();
            },
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
                child: Text(asMap(d['category'])['icon']?.toString() ?? '🙏', style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(asMap(d['category'])['name']?.toString() ?? d['purpose']?.toString() ?? tr('Seva'),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text([if (d['temple_name'] != null) d['temple_name'], fullDate(asDate(d['created_at']))].join(' · '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  Text(
                    d['receipt_no'] != null ? '${tr('Receipt')} ${d['receipt_no']}' : tr(_paymentLabel[d['payment_status']] ?? ''),
                    style: TextStyle(color: _statusColor[d['payment_status']] ?? AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
              Text(formatMoney(asDouble(d['amount'])), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.saffronDark)),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ]),
          ),
        ),
    ]);
  }
}
