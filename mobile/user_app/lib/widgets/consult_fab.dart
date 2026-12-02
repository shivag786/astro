import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../actions.dart';
import '../screens/astro/astrologers_screen.dart';

/// Floating "Chat with Astrologer" / "Call with Astrologer" pair shown above the content
/// (Home, Horoscope). Chat opens the astrologer list, Call opens astrologers online now.
class ConsultFabBar extends StatelessWidget {
  /// Overrides the Chat action (Home switches to the Astrologers tab instead of pushing a page).
  final VoidCallback? onChat;

  const ConsultFabBar({super.key, this.onChat});

  /// Space to leave under scrolling content so the last item is not hidden behind the bar.
  static const double bottomSpace = 84;

  @override
  Widget build(BuildContext context) {
    Widget pill(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: Colors.black38,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                shape: const StadiumBorder(),
              ),
              onPressed: onTap,
              icon: Icon(icon, size: 19),
              label: FittedBox(child: Text(tr(label), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        pill(Icons.chat_bubble, 'Chat with Astrologer', onChat ?? () => push(context, const AstrologersScreen())),
        const SizedBox(width: 10),
        pill(Icons.call, 'Call with Astrologer', () => push(context, const AstrologersScreen(mode: AstroListMode.online))),
      ]),
    );
  }
}
