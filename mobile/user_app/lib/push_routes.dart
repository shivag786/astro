import 'package:flutter/material.dart';

import 'screens/bookings_screen.dart';
import 'screens/community_screen.dart';
import 'screens/donation_screen.dart';
import 'screens/epooja_screen.dart';
import 'screens/premium_screen.dart';
import 'screens/consult/consultations_screen.dart';
import 'screens/engage/engage_screens.dart';
import 'screens/horoscope_screen.dart';
import 'screens/live_screens.dart';
import 'screens/notifications_screen.dart';
import 'screens/store/orders_screen.dart';
import 'screens/wallet/wallet_screen.dart';

/// Opens the screen that matches a tapped push notification (data.type comes from api/lib/notify.php).
void openFromPush(BuildContext context, Map<String, dynamic> data) {
  final Widget screen = switch (data['type']?.toString()) {
    'chat' => const ConsultationsScreen(),
    'call' => const ConsultationsScreen(initialTab: 2),
    'appointment' => const ConsultationsScreen(initialTab: 1),
    'pooja' => data['booking_id'] != null ? PoojaBookingScreen(id: int.tryParse('${data['booking_id']}') ?? 0) : const BookingsScreen(),
    'donation' => data['donation_id'] != null ? DonationReceiptScreen(id: int.tryParse('${data['donation_id']}') ?? 0) : const BookingsScreen(initialTab: 1),
    'premium' => const PremiumScreen(),
    'order' => const OrdersScreen(),
    'wallet' => const WalletScreen(),
    'live' => const LiveListScreen(),
    'community' => data['community_id'] != null ? CommunityDetailScreen(id: int.tryParse('${data['community_id']}') ?? 0) : const CommunityScreen(),
    'horoscope' => HoroscopeScreen(sign: data['sign']?.toString()),
    'rewards' => const RewardsScreen(),
    'calendar' => const PanchangScreen(),
    'today' => const RewardsScreen(),
    _ => const NotificationsScreen(),
  };
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}
