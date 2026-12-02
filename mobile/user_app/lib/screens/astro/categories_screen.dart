import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../actions.dart';
import '../../widgets/astro_cards.dart';
import '../../widgets/page.dart';
import 'astrologers_screen.dart';

/// "Astrology Categories": every life area, each opening astrologers with that expertise.
class CategoriesScreen extends StatefulWidget {
  final bool embedded;

  const CategoriesScreen({super.key, this.embedded = false});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = consultCategories.where((c) => _q.isEmpty || tr(c.label).toLowerCase().contains(_q.toLowerCase())).toList();
    return Scaffold(
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        AstroHeader(
          showBack: !widget.embedded,
          title: 'Astrology',
          titleAccent: 'Categories',
          subtitle: 'Explore different astrology categories and get expert guidance for every aspect of your life.',
          actions: const [WalletAction()],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TypingSearchBar(
            hints: const ['Love', 'Career', 'Marriage', 'Health', 'Finance', 'Education'],
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 128),
          itemCount: list.length,
          itemBuilder: (_, i) => CategoryCard(category: list[i]),
        ),
      ]),
    );
  }
}

class CategoryCard extends StatelessWidget {
  final ConsultCategory category;

  const CategoryCard({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final c = category;
    return Material(
      color: c.color.withAlpha(16),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => push(context, AstrologersScreen(skill: c.skill, title: c.label)),
        child: Stack(children: [
          Positioned(
            right: -14,
            bottom: -14,
            child: Icon(c.icon, size: 92, color: c.color.withAlpha(30)),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
                child: Icon(c.icon, color: Colors.white, size: 19),
              ),
              const SizedBox(height: 8),
              Text(tr(c.label), maxLines: 2, style: AppText.display(size: 14.5)),
              const SizedBox(height: 2),
              Expanded(
                  child: Text(tr(c.desc), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: AppColors.muted, height: 1.3))),
            ]),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
              child: const Icon(Icons.arrow_forward, color: Colors.white, size: 15),
            ),
          ),
        ]),
      ),
    );
  }
}
