import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../navigation.dart';
import '../../services/api.dart';
import '../../services/session.dart';
import '../call/incoming_call_screen.dart';
import '../common/conversations_screen.dart';
import '../common/history_screen.dart';
import 'astro_dashboard_screen.dart';
import 'astro_profile_screen.dart';

/// Polling state shared with the dashboard.
class AstroStatus extends ChangeNotifier {
  bool online = false;
  bool onlineSwitch = false;
  bool visible = true;
  int unread = 0;
  int activeChats = 0;

  void update(Map r) {
    online = r['online'] == true;
    onlineSwitch = r['is_online_switch'] == true;
    visible = r['is_visible'] != false;
    unread = (r['unread_messages'] ?? 0) as int;
    activeChats = (r['active_chats'] ?? 0) as int;
    notifyListeners();
  }
}

/// Astrologer app shell. Polls the server every few seconds for incoming video calls
/// and unread chats, and keeps the astrologer "online" while the app is open.
class AstroShell extends StatefulWidget {
  const AstroShell({super.key});

  @override
  State<AstroShell> createState() => _AstroShellState();
}

class _AstroShellState extends State<AstroShell> with WidgetsBindingObserver {
  final _status = AstroStatus();
  final Set<int> _handledCalls = {};
  int _tab = 0;
  Timer? _timer;
  bool _polling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
    final ms = context.read<Session>().config.astroPollMs;
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) => _poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _poll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _status.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final r = await Api.get('/app/astro/poll');
      _status.update(r as Map);
      final call = r['incoming_call'];
      if (call != null) {
        final id = call['id'] as int;
        if (!_handledCalls.contains(id)) {
          _handledCalls.add(id);
          navigatorKey.currentState?.push(
            MaterialPageRoute(builder: (_) => IncomingCallScreen(call: Map<String, dynamic>.from(call))),
          );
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
      child: Scaffold(
        body: IndexedStack(index: _tab, children: [
          AstroDashboardScreen(onRefresh: _poll, openChats: () => setState(() => _tab = 1)),
          ConversationsScreen(active: _tab == 1),
          HistoryScreen(active: _tab == 2),
          const AstroProfileScreen(),
        ]),
        bottomNavigationBar: ListenableBuilder(
          listenable: _status,
          builder: (_, __) => NavigationBar(
            selectedIndex: _tab,
            backgroundColor: Colors.white,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
              NavigationDestination(
                icon: Badge(isLabelVisible: _status.unread > 0, label: Text('${_status.unread}'), child: const Icon(Icons.chat_bubble_outline)),
                selectedIcon: Badge(isLabelVisible: _status.unread > 0, label: Text('${_status.unread}'), child: const Icon(Icons.chat_bubble)),
                label: 'Chats',
              ),
              const NavigationDestination(icon: Icon(Icons.history), label: 'History'),
              const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}
