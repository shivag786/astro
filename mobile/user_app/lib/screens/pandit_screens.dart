import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../widgets/astro_cards.dart';
import 'astro/astrologer_profile_screen.dart';
import 'astro/astrologers_screen.dart';

/// Older names used by temple, community and live screens; they now open the Astrovani screens.

class PanditsScreen extends StatelessWidget {
  final String? skill;
  final String? title;

  const PanditsScreen({super.key, this.skill, this.title});

  @override
  Widget build(BuildContext context) => AstrologersScreen(skill: skill, title: title);
}

class PanditProfileScreen extends StatelessWidget {
  final int id;

  const PanditProfileScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => AstrologerProfileScreen(id: id);
}

class PanditCard extends StatelessWidget {
  final Astrologer astrologer;

  const PanditCard({super.key, required this.astrologer});

  @override
  Widget build(BuildContext context) => AstroListCard(astrologer);
}
