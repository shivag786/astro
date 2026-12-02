import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'navigation.dart';
import 'screens/astro/astro_shell.dart';
import 'screens/auth/role_select_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/user/user_shell.dart';
import 'services/session.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  final session = Session();
  session.addListener(() {
    // When the user logs out (or the session expires) close every open screen.
    if (session.ready && !session.loggedIn) {
      navigatorKey.currentState?.popUntil((r) => r.isFirst);
    }
  });
  session.init();
  runApp(ChangeNotifierProvider.value(value: session, child: const AstroApp()));
}

class AstroApp extends StatelessWidget {
  const AstroApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    Widget home;
    if (!session.ready) {
      home = const SplashScreen();
    } else if (!session.loggedIn) {
      home = const RoleSelectScreen();
    } else if (session.isAstrologer) {
      home = const AstroShell();
    } else {
      home = const UserShell();
    }

    return MaterialApp(
      title: session.config.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      home: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: KeyedSubtree(key: ValueKey(home.runtimeType), child: home)),
    );
  }
}
