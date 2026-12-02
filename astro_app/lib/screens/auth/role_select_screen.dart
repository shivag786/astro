import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/session.dart';
import '../../theme.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<Session>().config;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withAlpha(25),
                      border: Border.all(color: AppColors.gold.withAlpha(120), width: 2),
                    ),
                    child: const Icon(Icons.auto_awesome, size: 56, color: AppColors.gold),
                  ),
                ),
                const SizedBox(height: 28),
                Text(config.appName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -.5)),
                const SizedBox(height: 10),
                const Text('Talk to trusted astrologers.\nChat or video call — anytime.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5)),
                if (config.freeMode) ...[
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(30)),
                      child: const Text('🎉  All consultations are FREE right now',
                          style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
                const Spacer(flex: 2),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primaryDark),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                  child: const Text('Get Started'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen(role: 'user'))),
                  child: const Text('I already have an account'),
                ),
                const SizedBox(height: 18),
                TextButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen(role: 'astrologer'))),
                  icon: const Icon(Icons.workspace_premium, color: AppColors.gold),
                  label: const Text('I\'m an Astrologer — Login', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
