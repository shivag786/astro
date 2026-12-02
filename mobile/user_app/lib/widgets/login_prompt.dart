import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/auth_screens.dart';

/// Shown when a guest taps something that needs an account (chat, follow, book, donate...).
/// Returns true once the user is logged in.
Future<bool> showLoginPrompt(BuildContext context) async {
  final go = await showModalBottomSheet<bool>(
    context: context,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const BrandLogo(markOnly: true, height: 64),
          const SizedBox(height: 12),
          Text(tr('Login to continue'), style: AppText.display(size: 24)),
          const SizedBox(height: 8),
          Text(
            tr('Login with your mobile number to consult astrologers, manage your wallet, book appointments and shop.'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 22),
          GradientButton('Login with Mobile Number', icon: Icons.phone_android, onPressed: () => Navigator.pop(c, true)),
          const SizedBox(height: 4),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Not now'), style: const TextStyle(color: AppColors.muted))),
        ]),
      ),
    ),
  );
  if (go != true || !context.mounted) return false;
  await Navigator.push(context, MaterialPageRoute(settings: const RouteSettings(name: 'gate'), builder: (_) => const LoginScreen()));
  return context.mounted && context.read<Session>().loggedIn;
}

/// Placeholder for tabs that need an account (Bookings, Chats...).
class GuestPrompt extends StatelessWidget {
  final IconData icon;
  final String message;

  const GuestPrompt({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: icon,
      title: message,
      subtitle: 'It takes less than a minute 🙏',
      action: SizedBox(width: 220, child: ElevatedButton(onPressed: () => showLoginPrompt(context), child: Text(tr('Login / Sign up')))),
    );
  }
}
