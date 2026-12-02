import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../state.dart';
import '../widgets/mini_player.dart';
import 'astro/astrologers_screen.dart';
import 'consult/consultations_screen.dart';
import 'home_screen.dart';
import 'profile/privacy_screen.dart';
import 'profile_screen.dart';
import 'store/product_screens.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _tab = Tabs.home;
  final _visited = <int>{Tabs.home};
  PollTimer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
    _timer = PollTimer(const Duration(seconds: 8), () => _poll());
    // Ask once for marketing / analytics consent
    WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(seconds: 2), () {
          if (mounted) maybeAskConsent(context);
        }));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _poll();
  }

  Future<void> _poll() async {
    if (!context.read<Session>().loggedIn) return;
    await AppState.instance.refresh();
    unreadMessages.value = AppState.instance.unreadMessages;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.dispose();
    super.dispose();
  }

  void _open(int i) => setState(() {
        _tab = i;
        _visited.add(i);
      });

  @override
  Widget build(BuildContext context) {
    final missed = context.watch<AppState>().missedCalls;
    // Tabs are built the first time they are opened, then kept alive.
    Widget lazy(int i, Widget Function() build) => _visited.contains(i) ? build() : const SizedBox.shrink();
    return ExitGuard(
      appName: context.read<Session>().config.appName,
      // Back on another tab returns to Home first; on Home it asks before closing the app.
      onBack: () {
        if (_tab == Tabs.home) return false;
        _open(Tabs.home);
        return true;
      },
      child: Scaffold(
        body: IndexedStack(index: _tab, children: [
          HomeScreen(onOpenTab: _open),
          lazy(Tabs.astrologers, () => const AstrologersScreen(embedded: true)),
          lazy(Tabs.consultations, () => ConsultationsScreen(active: _tab == Tabs.consultations)),
          lazy(Tabs.store, () => const StoreHomeScreen(embedded: true)),
          lazy(Tabs.profile, () => const ProfileScreen()),
        ]),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          const MiniPlayer(),
          AstroBottomBar(
            index: _tab,
            onTap: _open,
            items: [
              const AstroNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
              const AstroNavItem(icon: Icons.person_search_outlined, activeIcon: Icons.person_search, label: 'Astrologers'),
              AstroNavItem(icon: Icons.forum_outlined, activeIcon: Icons.forum, label: 'Consultations', badge: missed),
              const AstroNavItem(icon: Icons.storefront_outlined, activeIcon: Icons.storefront, label: 'Store'),
              const AstroNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile'),
            ],
          ),
        ]),
      ),
    );
  }
}
