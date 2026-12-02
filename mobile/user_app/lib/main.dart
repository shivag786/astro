import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'actions.dart';
import 'push_routes.dart';
import 'screens/auth_screens.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';
import 'services/audio_controller.dart';
import 'state.dart';
import 'widgets/login_prompt.dart';

/// API server. Override at build time:
///   flutter build apk --release --dart-define=API_BASE=http://192.168.31.244/building/api   (local XAMPP)
const String kApiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://salmon-oryx-272479.hostingersite.com/api');

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Api.base = kApiBase;
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));

  await I18n.instance.init();
  AuthGate.prompt = showLoginPrompt;
  Gifts.onRecharge = (context) => openTopUp(context);
  Push.navigatorKey = navigatorKey;
  Push.onOpen = openFromPush;

  final session = Session(role: 'user');
  session.addListener(() {
    if (session.ready && !session.canBrowse) navigatorKey.currentState?.popUntil((r) => r.isFirst);
  });
  session.init();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: session),
      ChangeNotifierProvider.value(value: I18n.instance),
      ChangeNotifierProvider(create: (_) => AudioController()),
      ChangeNotifierProvider.value(value: AppState.instance),
    ],
    child: const AstrovaniApp(),
  ));
}

class AstrovaniApp extends StatelessWidget {
  const AstrovaniApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final lang = context.watch<I18n>().lang;
    Widget home;
    if (!session.ready) {
      home = const SplashScreen();
    } else if (!session.canBrowse) {
      home = session.seenOnboarding ? const LoginScreen() : const OnboardingScreen();
    } else if (session.loggedIn && (session.account['needs_profile'] == true || session.account['terms_accepted'] == false)) {
      home = const SetupFlow();
    } else {
      home = const MainShell();
    }
    return MaterialApp(
      title: session.config.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      builder: scaledText, // admin text size
      // Changing the language rebuilds every screen so texts + translated content reload.
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: screenSwitch,
        child: KeyedSubtree(key: ValueKey('${home.runtimeType}-$lang'), child: home),
      ),
    );
  }
}
