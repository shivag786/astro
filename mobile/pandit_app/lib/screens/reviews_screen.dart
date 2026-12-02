import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../widgets.dart';

/// "Ratings & Reviews": average, distribution, reviews list.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/pandit/reviews'),
      builder: (context, d, reload) {
        final dist = asMap(d['distribution']);
        final total = dist.values.fold<int>(0, (s, v) => s + asInt(v));
        return PanditPage(
          title: 'Ratings &',
          titleAccent: 'Reviews',
          onRefresh: reload,
          content: [
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                Column(children: [
                  Text(asDouble(d['rating']).toStringAsFixed(1), style: AppText.display(size: 40)),
                  RatingStars(asDouble(d['rating']), size: 16),
                  Text(tr('{n} reviews', {'n': d['count']}), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(children: [
                    for (var s = 5; s >= 1; s--)
                      Row(children: [
                        Text('$s★', style: const TextStyle(fontSize: 12)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                                value: total == 0 ? 0 : asInt(dist['$s']) / total, minHeight: 7, backgroundColor: AppColors.line, color: AppColors.gold),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(width: 24, child: Text('${asInt(dist['$s'])}', style: const TextStyle(fontSize: 11.5))),
                      ]),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            if (asMapList(d['items']).isEmpty)
              const EmptyView(icon: Icons.star_outline, title: 'No reviews yet', subtitle: 'Reviews from users appear here after consultations.'),
            for (final r in asMapList(d['items']))
              AstroCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Avatar(name: r['name'].toString(), size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(r['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text(timeAgo(asDate(r['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                      ]),
                      RatingStars(asDouble(r['rating']), size: 13),
                      if ((r['comment'] ?? '').toString().isNotEmpty)
                        Padding(padding: const EdgeInsets.only(top: 4), child: Text(r['comment'].toString(), style: const TextStyle(fontSize: 13, height: 1.4))),
                    ]),
                  ),
                ]),
              ),
          ],
        );
      },
    );
  }
}
