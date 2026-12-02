import 'package:flutter/material.dart';

import 'screens/calendar_screen.dart';
import 'screens/community_screen.dart';
import 'screens/earnings_screens.dart';
import 'screens/profile_screen.dart';
import 'screens/requests_screen.dart';

/// Opens the screen that matches a tapped push notification (data.type comes from api/lib/notify.php).
/// Incoming calls need nothing: the app shows the ringing screen itself as soon as it is open.
void openFromPush(BuildContext context, Map<String, dynamic> data) {
  final Widget? screen = switch (data['type']?.toString()) {
    'call' => null,
    'chat' => const RequestsScreen(),
    'appointment' => const CalendarScreen(),
    'wallet' => const EarningsScreen(),
    'community' => const MyCommunityScreen(),
    _ => const NotificationsSupportScreen(),
  };
  if (screen != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}
