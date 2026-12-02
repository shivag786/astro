import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/api.dart';
import '../../widgets/common.dart';
import '../call/outgoing_call_screen.dart';
import '../common/chat_screen.dart';

/// Opens (or creates) the conversation with an astrologer and shows the chat screen.
Future<void> openChat(BuildContext context, Astrologer a) async {
  if (!a.chatEnabled) {
    showSnack(context, '${a.name} is not available for chat right now', error: true);
    return;
  }
  try {
    final res = await Api.post('/app/conversations', {'astrologer_id': a.id});
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          conversationId: res['id'] as int,
          peer: Map<String, dynamic>.from(res['peer'] ?? {'id': a.id, 'name': a.name, 'photo': a.photo}),
        ),
      ),
    );
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  }
}

/// Starts a video call (ringing screen). The server checks online / busy status.
void startVideoCall(BuildContext context, Astrologer a) {
  if (!a.callEnabled) {
    showSnack(context, '${a.name} is not taking video calls right now', error: true);
    return;
  }
  if (!a.online) {
    showSnack(context, '${a.name} is offline. Send a chat message and they will reply when online.', error: true);
    return;
  }
  if (a.busy) {
    showSnack(context, '${a.name} is on another call. Please try again shortly.', error: true);
    return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => OutgoingCallScreen(astrologerId: a.id, name: a.name, photo: a.photo)));
}
