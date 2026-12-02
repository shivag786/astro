import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import 'dashboard_screen.dart';

/// Bottom-tab "Requests": consultation requests (all / calls / chats), chats inbox and history.
class RequestsScreen extends StatefulWidget {
  final bool active;

  const RequestsScreen({super.key, this.active = true});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  int _tab = 0;
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const AstroHeader(showBack: false, title: 'Consultation', titleAccent: 'Requests', compact: true),
        const SizedBox(height: 12),
        SegmentTabs(
          labels: const ['Requests', 'Chats', 'History'],
          icons: const [Icons.notifications_active_outlined, Icons.forum_outlined, Icons.history],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: IndexedStack(index: _tab, children: [
            ListView(padding: const EdgeInsets.only(bottom: 20), children: [
              SegmentTabs(labels: const ['All', 'Calls', 'Chats'], index: _filter, onChanged: (i) => setState(() => _filter = i)),
              const SizedBox(height: 12),
              RequestsList(key: ValueKey(_filter), filter: const ['all', 'call', 'chat'][_filter]),
            ]),
            ConversationsScreen(active: widget.active && _tab == 1, showAppBar: false),
            HistoryScreen(active: widget.active && _tab == 2, showAppBar: false),
          ]),
        ),
      ]),
    );
  }
}
