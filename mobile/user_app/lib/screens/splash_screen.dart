import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

/// Shown for 3 seconds while the app loads config + session; then main.dart opens onboarding,
/// login, profile setup or the home screen depending on the login state.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => AnimatedSplash(duration: Session.minSplash);
}
