import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../screens/notifications_screen.dart';
import '../screens/store/cart_screen.dart';
import '../screens/wallet/wallet_screen.dart';
import '../state.dart';

/// Wallet pill bound to the live balance; opens My Wallet (or Top Up from the + button).
class WalletAction extends StatelessWidget {
  const WalletAction({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    if (!s.loggedIn) return const SizedBox(width: 8);
    final bal = context.watch<AppState>().wallet;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: WalletPill(balance: bal, onTap: () => push(context, const WalletScreen())),
    );
  }
}

class CartAction extends StatelessWidget {
  const CartAction({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.watch<AppState>().cart;
    return HeaderIcon(
        icon: Icons.shopping_cart_outlined,
        badge: n,
        onTap: () async {
          if (await requireLogin(context) && context.mounted) push(context, const CartScreen());
        });
  }
}

class BellAction extends StatelessWidget {
  const BellAction({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.watch<AppState>().notifications;
    return HeaderIcon(
        icon: Icons.notifications_none,
        badge: n,
        onTap: () async {
          if (await requireLogin(context) && context.mounted) push(context, const NotificationsScreen());
        });
  }
}

/// Standard Astrovani page: night header (title, subtitle, actions) + scrollable content.
class AstroPage extends StatelessWidget {
  final String title;
  final String? titleAccent;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? headerChild;
  final Widget? art;
  final List<Widget> content;
  final Widget? bottom;
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;

  const AstroPage({
    super.key,
    required this.title,
    this.titleAccent,
    this.subtitle,
    this.actions = const [WalletAction()],
    this.headerChild,
    this.art,
    required this.content,
    this.bottom,
    this.onRefresh,
    this.padding = const EdgeInsets.only(bottom: 24),
  });

  @override
  Widget build(BuildContext context) {
    final list = ListView(padding: padding, children: [
      AstroHeader(title: title, titleAccent: titleAccent, subtitle: subtitle, actions: actions, art: art, child: headerChild),
      ...content,
    ]);
    return Scaffold(
      body: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list),
      bottomNavigationBar: bottom == null ? null : SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), child: bottom)),
    );
  }
}

/// Loads JSON once with loading / error states. [builder] gets the decoded map.
class Loader extends StatefulWidget {
  final Future<dynamic> Function() load;
  final Widget Function(BuildContext context, Map<String, dynamic> data, Future<void> Function() reload) builder;

  const Loader({super.key, required this.load, required this.builder});

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final r = asMap(await widget.load());
      if (mounted) {
        setState(() {
          _data = r;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return Scaffold(
        body: Column(children: [
          const AstroHeader(),
          Expanded(
            child: _error == null
                ? const SkeletonList()
                : EmptyView(
                    icon: Icons.wifi_off,
                    title: 'Could not load',
                    subtitle: _error,
                    action: SizedBox(width: 160, child: OutlinedButton(onPressed: _reload, child: Text(tr('Try again'))))),
          ),
        ]),
      );
    }
    return widget.builder(context, _data!, _reload);
  }
}
