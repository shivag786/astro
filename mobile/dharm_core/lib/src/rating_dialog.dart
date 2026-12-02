import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'theme.dart';
import 'widgets.dart';

/// Asks the user to rate a finished consultation. Returns true if a rating was saved.
Future<bool> showRatingDialog(BuildContext context, int consultationId, String astrologerName) async {
  int rating = 5;
  final comment = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text(tr('Rate {name}', {'name': astrologerName})),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              return IconButton(
                onPressed: () => setState(() => rating = i + 1),
                icon: Icon(i < rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold, size: 34),
              );
            }),
          ),
          TextField(
            controller: comment,
            maxLines: 3,
            decoration: InputDecoration(hintText: tr('Share your experience (optional)')),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Skip'))),
          TextButton(
            onPressed: () async {
              try {
                await Api.post('/app/consultations/$consultationId/review', {'rating': rating, 'comment': comment.text.trim()});
                if (c.mounted) Navigator.pop(c, true);
              } on ApiException catch (e) {
                if (c.mounted) showSnack(c, e.message, error: true);
              }
            },
            child: Text(tr('Submit')),
          ),
        ],
      ),
    ),
  );
  comment.dispose();
  if (saved == true && context.mounted) showSnack(context, tr('Thank you for your feedback!'));
  return saved == true;
}
