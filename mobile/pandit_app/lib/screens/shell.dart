import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../navigation.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'earnings_screens.dart';
import 'incoming_call_screen.dart';
import 'profile_screen.dart';
import 'requests_screen.dart';

class PanditTabs {
  static const home = 0, requests = 1, calendar = 2, earnings = 3, profile = 4;
}

/// Live counters shared by the dashboard and badges.
class PanditStatus extends ChangeNotifier {
  bool online = false;
  bool onlineSwitch = false;
  bool visible = true;
  int unread = 0;
  int activeChats = 0;
  int pendingBookings = 0;
  int notifications = 0;

  void update(Map<String, dynamic> r) {
    online = r['online'] == true;
    onlineSwitch = r['is_online_switch'] == true;
    visible = r['is_visible'] != false;
    unread = asInt(r['unread_messages']);
    activeChats = asInt(r['active_chats']);
    pendingBookings = asInt(r['pending_bookings']);
    notifications = asInt(r['unread_notifications']);
    notifyListeners();
  }
}

/// Polls every few seconds for incoming video calls + unread chats, and keeps the pandit "online".
class PanditShell extends StatefulWidget {
  const PanditShell({super.key});

  @override
  State<PanditShell> createState() => _PanditShellState();
}

class _PanditShellState extends State<PanditShell> with WidgetsBindingObserver {
  final _status = PanditStatus();
  final Set<int> _handledCalls = {};
  int _tab = 0;
  PollTimer? _timer;
  bool _polling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
    final ms = context.read<Session>().config.astroPollMs;
    _timer = PollTimer(Duration(milliseconds: ms), () => _poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _poll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.dispose();
    _status.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final r = asMap(await Api.get('/app/astro/poll'));
      _status.update(r);
      final call = r['incoming_call'];
      if (call is Map) {
        final id = asInt(call['id']);
        if (!_handledCalls.contains(id)) {
          _handledCalls.add(id);
          navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => IncomingCallScreen(call: asMap(call))));
        }
      }
    } catch (_) {
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _status,
      child: ExitGuard(
        appName: '${context.read<Session>().config.appName} Astrologer',
        onBack: () {
          if (_tab == PanditTabs.home) return false;
          setState(() => _tab = PanditTabs.home);
          return true;
        },
        child: Scaffold(
          body: IndexedStack(index: _tab, children: [
            DashboardScreen(onRefresh: _poll, openTab: (i) => setState(() => _tab = i)),
            RequestsScreen(active: _tab == PanditTabs.requests),
            const CalendarScreen(embedded: true),
            const EarningsScreen(embedded: true),
            const PanditProfileScreen(),
          ]),
          bottomNavigationBar: ListenableBuilder(
            listenable: _status,
            builder: (_, __) => AstroBottomBar(
              index: _tab,
              onTap: (i) => setState(() => _tab = i),
              items: [
                const AstroNavItem(icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard, label: 'Home'),
                AstroNavItem(icon: Icons.forum_outlined, activeIcon: Icons.forum, label: 'Requests', badge: _status.unread),
                const AstroNavItem(icon: Icons.calendar_month_outlined, activeIcon: Icons.calendar_month, label: 'Calendar'),
                const AstroNavItem(icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet, label: 'Earnings'),
                const AstroNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
