import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import 'common.dart';

/// Asks the user to rate a finished consultation. Returns true if a rating was saved.
Future<bool> showRatingDialog(BuildContext context, int consultationId, String astrologerName) async {
  int rating = 5;
  final comment = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text('Rate $astrologerName'),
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
            decoration: const InputDecoration(hintText: 'Share your experience (optional)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Skip')),
          TextButton(
            onPressed: () async {
              try {
                await Api.post('/app/consultations/$consultationId/review', {'rating': rating, 'comment': comment.text.trim()});
                if (c.mounted) Navigator.pop(c, true);
              } on ApiException catch (e) {
                if (c.mounted) showSnack(c, e.message, error: true);
              }
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    ),
  );
  comment.dispose();
  if (saved == true && context.mounted) showSnack(context, 'Thank you for your feedback!');
  return saved == true;
}
