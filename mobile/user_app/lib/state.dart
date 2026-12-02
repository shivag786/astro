import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/foundation.dart';

/// Live counters shown in headers and the bottom bar: wallet balance, cart, notifications, missed calls.
/// Refreshed by MainShell polling and after actions that change them.
class AppState extends ChangeNotifier {
  static final AppState instance = AppState._();

  AppState._();

  double wallet = 0;
  int cart = 0;
  int notifications = 0;
  int missedCalls = 0;
  int unreadMessages = 0;

  Future<void> refresh() async {
    if (Api.token == null) return;
    try {
      final r = asMap(await Api.get('/app/user/poll'));
      wallet = asDouble(r['wallet']);
      cart = asInt(r['cart_count']);
      notifications = asInt(r['unread_notifications']);
      missedCalls = asInt(r['missed_calls']);
      unreadMessages = asInt(r['unread_messages']);
      notifyListeners();
    } catch (_) {/* keep last values */}
  }

  void setWallet(num value) {
    wallet = value.toDouble();
    notifyListeners();
  }

  void setCart(int count) {
    cart = count;
    notifyListeners();
  }

  void clear() {
    wallet = 0;
    cart = 0;
    notifications = 0;
    missedCalls = 0;
    unreadMessages = 0;
    notifyListeners();
  }
}
