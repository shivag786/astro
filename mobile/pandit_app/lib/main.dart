import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'navigation.dart';
import 'push_routes.dart';
import 'screens/login_screen.dart';
import 'screens/register_screens.dart';
import 'screens/shell.dart';

/// API server. Override at build time:
///   flutter build apk --release --dart-define=API_BASE=http://192.168.31.244/building/api   (local XAMPP)
const String kApiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://salmon-oryx-272479.hostingersite.com/api');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Api.base = kApiBase;
  await I18n.instance.init();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));

  Push.navigatorKey = navigatorKey;
  Push.onOpen = openFromPush;

  final session = Session(role: 'astrologer');
  session.addListener(() {
    if (session.ready && !session.loggedIn) navigatorKey.currentState?.popUntil((r) => r.isFirst);
  });
  session.init();
  runApp(MultiProvider(
    providers: [ChangeNotifierProvider.value(value: session), ChangeNotifierProvider.value(value: I18n.instance)],
    child: const PanditApp(),
  ));
}

class PanditApp extends StatelessWidget {
  const PanditApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final lang = context.watch<I18n>().lang;
    Widget home;
    if (!session.ready) {
      home = const _Splash();
    } else if (!session.loggedIn) {
      home = const LoginScreen();
    } else if ((session.account['approval_status'] ?? 'approved') != 'approved') {
      home = const VerificationScreen();
    } else {
      home = const PanditShell();
    }
    return MaterialApp(
      title: '${session.config.appName} Astrologer',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      builder: scaledText, // admin text size
      home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 600),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: screenSwitch,
          child: KeyedSubtree(key: ValueKey('${home.runtimeType}-$lang'), child: home)),
    );
  }
}

/// 3-second animated splash; then login, verification or the dashboard depending on the login state.
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => AnimatedSplash(badge: 'ASTROLOGER PANEL', tagline: 'Guide seekers, grow your practice', duration: Session.minSplash);
}
