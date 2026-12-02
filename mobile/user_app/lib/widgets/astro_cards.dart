import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../actions.dart';

/// Consultation categories (each maps to an astrologer skill set in admin).
class ConsultCategory {
  final String key;
  final String label;
  final String skill;
  final String desc;
  final IconData icon;
  final Color color;

  const ConsultCategory(this.key, this.label, this.skill, this.desc, this.icon, this.color);
}

/// Icons the admin can pick for a category (Admin → App Content → Consultation Categories).
const categoryIcons = <String, IconData>{
  'favorite_border': Icons.favorite_border,
  'work_outline': Icons.work_outline,
  'spa_outlined': Icons.spa_outlined,
  'diversity_1_outlined': Icons.diversity_1_outlined,
  'savings_outlined': Icons.savings_outlined,
  'child_care_outlined': Icons.child_care_outlined,
  'school_outlined': Icons.school_outlined,
  'home_work_outlined': Icons.home_work_outlined,
  'gavel_outlined': Icons.gavel_outlined,
  'self_improvement': Icons.self_improvement,
  'brightness_7_outlined': Icons.brightness_7_outlined,
  'pin_outlined': Icons.pin_outlined,
  'architecture_outlined': Icons.architecture_outlined,
  'local_fire_department_outlined': Icons.local_fire_department_outlined,
  'star': Icons.star_outline,
  'auto_awesome': Icons.auto_awesome,
  'psychology_outlined': Icons.psychology_outlined,
  'flight_outlined': Icons.flight_outlined,
  'business_center_outlined': Icons.business_center_outlined,
  'pets_outlined': Icons.pets_outlined,
  'diamond_outlined': Icons.diamond_outlined,
  'nightlight_outlined': Icons.nightlight_outlined,
  'style_outlined': Icons.style_outlined,
  'back_hand_outlined': Icons.back_hand_outlined,
};

/// Categories from the admin (latest app config), or the built-in list when the server has none.
List<ConsultCategory> get consultCategories {
  final remote = Session.instance?.config.consultCategories ?? const [];
  if (remote.isEmpty || remote.first['icon'] == null) return _builtInCategories;
  return [
    for (final c in remote)
      ConsultCategory(
        c['key']?.toString() ?? '',
        c['label']?.toString() ?? '',
        c['skill']?.toString() ?? '',
        c['desc']?.toString() ?? '',
        categoryIcons[c['icon']] ?? Icons.star_outline,
        AppColors.parseHex(c['color']) ?? AppColors.orange,
      ),
  ];
}

const _builtInCategories = [
  ConsultCategory('love', 'Love & Relationship', 'Love & Relationship', 'Get guidance for love, marriage and relationships.', Icons.favorite_border, Color(0xFFE5484D)),
  ConsultCategory('career', 'Career & Job', 'Career', 'Find the right career path and achieve professional growth.', Icons.work_outline, Color(0xFF2F6FEB)),
  ConsultCategory('health', 'Health & Wellness', 'Health', 'Get astrology solutions for better health and a balanced life.', Icons.spa_outlined, Color(0xFF1F9D55)),
  ConsultCategory(
      'marriage', 'Marriage & Family', 'Marriage', 'Get advice for marriage, family harmony and compatibility.', Icons.diversity_1_outlined, Color(0xFFF97316)),
  ConsultCategory('finance', 'Finance & Wealth', 'Finance', 'Attract prosperity and financial stability.', Icons.savings_outlined, Color(0xFFD99A1E)),
  ConsultCategory('child', 'Child & Parenthood', 'Child', 'Guidance for child birth, education and bright future.', Icons.child_care_outlined, Color(0xFFE5484D)),
  ConsultCategory('education', 'Education', 'Education', 'Make the right study choices and achieve academic success.', Icons.school_outlined, Color(0xFF7C5CFC)),
  ConsultCategory('property', 'Property & Real Estate', 'Property', 'Get insights for buying property, home and vehicle.', Icons.home_work_outlined, Color(0xFF2F6FEB)),
  ConsultCategory('legal', 'Legal Matters', 'Legal', 'Find solutions for legal issues and disputes.', Icons.gavel_outlined, Color(0xFFE5484D)),
  ConsultCategory('spiritual', 'Spiritual Growth', 'Spiritual', 'Discover your spiritual path and inner peace.', Icons.self_improvement, Color(0xFF1F9D55)),
  ConsultCategory('kundli', 'Kundli & Horoscope', 'Vedic', 'Detailed Kundli analysis and personalized predictions.', Icons.brightness_7_outlined, Color(0xFFE5484D)),
  ConsultCategory('numerology', 'Numerology', 'Numerology', 'Discover the power of numbers and your lucky digits.', Icons.pin_outlined, Color(0xFF7C5CFC)),
  ConsultCategory('vastu', 'Vastu Shastra', 'Vastu', 'Create positive energy in your home and workplace.', Icons.architecture_outlined, Color(0xFFD99A1E)),
  ConsultCategory(
      'remedies', 'Remedies & Pooja', 'Remedies', 'Get effective remedies, mantra and pooja guidance.', Icons.local_fire_department_outlined, Color(0xFF14B8A6)),
];

/// Short skill chips shown on cards (first word: "Love", "Career"...).
List<String> shortTags(Astrologer a, [int n = 4]) => a.skills.take(n).map((s) => s.split(' ').first.replaceAll('&', '').trim()).where((s) => s.isNotEmpty).toList();

String expLabel(Astrologer a) => tr('{n}+ Years Exp.', {'n': a.experienceYears});

String consultLabel(Astrologer a) =>
    tr('{n}+ Consultations', {'n': a.totalConsultations >= 1000 ? '${(a.totalConsultations / 100).floor() * 100}' : a.totalConsultations});

Widget _tag(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xFFFFF4E8), borderRadius: BorderRadius.circular(6)),
      child: Text(tr(t), style: const TextStyle(fontSize: 10, color: AppColors.ink)),
    );

class _Photo extends StatelessWidget {
  final Astrologer a;
  final double width;
  final double height;
  final double radius;

  const _Photo(this.a, {required this.width, required this.height, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(children: [
        NetImage(a.photo, width: width, height: height, radius: radius, placeholderIcon: Icons.person),
        if (a.rating > 0) Positioned(bottom: 5, right: 5, child: RatingChip(a.rating)),
      ]),
    );
  }
}

Widget _smallButtons(BuildContext context, Astrologer a, {bool dense = false}) {
  final h = dense ? 32.0 : 36.0;
  return Row(children: [
    Expanded(
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: Size(0, h), padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        onPressed: () => openChat(context, a),
        icon: const Icon(Icons.chat_bubble_outline, size: 15),
        label: Text(tr('Chat'), style: const TextStyle(fontSize: 12)),
      ),
    ),
    const SizedBox(width: 6),
    Expanded(
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(minimumSize: Size(0, h), padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        onPressed: () => startCall(context, a),
        icon: const Icon(Icons.call, size: 15),
        label: Text(tr('Call'), style: const TextStyle(fontSize: 12)),
      ),
    ),
  ]);
}

/// "₹45/min", or "Free" when the astrologer charges nothing.
Widget priceText(Astrologer a, {double size = 15, Color? color}) => a.chatRate <= 0
    ? Text(tr('Free'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: size, color: AppColors.green))
    : Text.rich(TextSpan(children: [
        TextSpan(text: formatMoney(a.chatRate), style: TextStyle(fontWeight: FontWeight.w800, fontSize: size, color: color ?? AppColors.ink)),
        TextSpan(text: '/min', style: TextStyle(fontSize: size - 4, color: AppColors.muted)),
      ]));

/// Round photo with an online / busy / offline ring and dot.
class AstroAvatar extends StatelessWidget {
  final Astrologer a;
  final double size;

  const AstroAvatar(this.a, {super.key, this.size = 76});

  @override
  Widget build(BuildContext context) {
    final ring = a.busy ? AppColors.orange : (a.online ? AppColors.online : AppColors.gold);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring, width: 2)),
          child: NetImage(a.photo, width: size, height: size, radius: size, placeholderIcon: Icons.person),
        ),
        Positioned(
          right: size * .04,
          bottom: size * .04,
          child: Container(
            width: size * .2,
            height: size * .2,
            decoration: BoxDecoration(
              color: a.busy ? AppColors.orange : (a.online ? AppColors.online : const Color(0xFF8E8AA0)),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
        if (a.raw['is_new'] == true)
          Positioned(
            top: -4,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: AppColors.violet, borderRadius: BorderRadius.circular(8)),
                child: Text(tr('New'), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Five small stars for a rating (filled, half, empty).
class StarBar extends StatelessWidget {
  final double rating;
  final double size;

  const StarBar(this.rating, {super.key, this.size = 13});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i ? Icons.star_rounded : (rating >= i - .5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: rating > 0 ? const Color(0xFFF59E0B) : AppColors.line,
          ),
      ]);
}

/// Full-width astrologer row used in "Search Astrologer" / "Online Astrologers":
/// round photo with status, stars and consultations under it; name, expertise, languages,
/// experience and price in the middle; Chat and Book (or Call when online) on the right.
class AstroListCard extends StatelessWidget {
  final Astrologer a;

  const AstroListCard(this.a, {super.key});

  @override
  Widget build(BuildContext context) {
    const meta = TextStyle(fontSize: 12, color: AppColors.muted, height: 1.35);
    final skills = a.skills.take(3).join(', ');

    return AstroCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      onTap: () => openAstrologer(context, a.id),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 84,
          child: Column(children: [
            AstroAvatar(a, size: 76),
            const SizedBox(height: 6),
            StarBar(a.rating, size: 13),
            const SizedBox(height: 2),
            Text(
              a.totalConsultations > 0 ? tr('{n} orders', {'n': compactCount(a.totalConsultations)}) : (a.rating > 0 ? a.rating.toStringAsFixed(1) : tr('New')),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(size: 16)),
            if (a.designation.isNotEmpty)
              Text(a.designation, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.orangeDark, fontSize: 11.5, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            if (skills.isNotEmpty) Text(skills, maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
            if (a.languages.isNotEmpty) Text(a.languages.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
            Text(tr('Exp- {n} Years', {'n': a.experienceYears}), style: meta),
            const SizedBox(height: 3),
            priceText(a, size: 15),
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 84,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (a.verified) const VerifiedTick(size: 20) else const SizedBox(height: 20),
            const SizedBox(height: 26),
            // Only "Chat" here (video: no Book / Call on the list; those stay on the profile).
            SizedBox(
              height: 38,
              width: 84,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: EdgeInsets.zero,
                  side: BorderSide(color: AppColors.orange, width: 1.4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => openChat(context, a),
                child: Text(tr('Chat'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Two/three-column astrologer card used in "Recommended Astrologers".
class AstroGridCard extends StatelessWidget {
  final Astrologer a;

  const AstroGridCard(this.a, {super.key});

  @override
  Widget build(BuildContext context) {
    return AstroCard(
      padding: EdgeInsets.zero,
      onTap: () => openAstrologer(context, a.id),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(builder: (_, c) => _Photo(a, width: c.maxWidth, height: 130, radius: 15)),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(size: 14.5))),
              if (a.verified) ...[const SizedBox(width: 3), const VerifiedTick(size: 14)],
            ]),
            Text(a.designation, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
            const SizedBox(height: 5),
            Wrap(spacing: 3, runSpacing: 3, children: shortTags(a, 2).map(_tag).toList()),
            const SizedBox(height: 5),
            Text('${expLabel(a)} • ${consultLabel(a)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
            const SizedBox(height: 4),
            Text.rich(TextSpan(children: [
              TextSpan(text: formatMoney(a.chatRate), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const TextSpan(text: '/min', style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
            ])),
            const SizedBox(height: 6),
            _smallButtons(context, a, dense: true),
          ]),
        ),
      ]),
    );
  }
}

/// Compact card for horizontal lists (Home → Top Astrologers).
class AstroMiniCard extends StatelessWidget {
  final Astrologer a;

  const AstroMiniCard(this.a, {super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 142,
      child: AstroCard(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
        onTap: () => openAstrologer(context, a.id),
        child: Column(children: [
          AstroAvatar(a, size: 82),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
                child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
            if (a.verified) ...[const SizedBox(width: 3), const VerifiedTick(size: 13)],
          ]),
          Text(a.designation, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
          const SizedBox(height: 3),
          StarBar(a.rating, size: 12),
          const SizedBox(height: 3),
          priceText(a, size: 13.5, color: AppColors.orange),
          const Spacer(),
          SizedBox(
            height: 32,
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32), padding: EdgeInsets.zero, shape: const StadiumBorder()),
              onPressed: () => openChat(context, a),
              icon: const Icon(Icons.chat_bubble_outline, size: 14),
              label: Text(tr('Chat'), style: const TextStyle(fontSize: 12.5)),
            ),
          ),
        ]),
      ),
    );
  }
}
