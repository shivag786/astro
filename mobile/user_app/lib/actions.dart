import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'screens/astro/astrologer_profile_screen.dart';
import 'screens/astro/astrologers_screen.dart';
import 'screens/community_screen.dart';
import 'screens/donation_screen.dart';
import 'screens/epooja_screen.dart';
import 'screens/horoscope_screen.dart';
import 'screens/kundli/kundli_form_screen.dart';
import 'screens/live_screens.dart';
import 'screens/mantra_screen.dart';
import 'screens/outgoing_call_screen.dart';
import 'screens/premium_screen.dart';
import 'screens/store/product_screens.dart';
import 'screens/temple_screens.dart';
import 'screens/wallet/offers_screen.dart';
import 'screens/wallet/recharge_screen.dart';
import 'state.dart';

/// Unread chat messages (updated by MainShell polling).
final ValueNotifier<int> unreadMessages = ValueNotifier<int>(0);

Future<T?> push<T>(BuildContext context, Widget page) => Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// "Top Up Wallet" (also used when a consultation needs more balance).
Future<void> openTopUp(BuildContext context, {String? forName}) async {
  if (!await requireLogin(context) || !context.mounted) return;
  await push(context, RechargeScreen(forName: forName));
  AppState.instance.refresh();
}

/// Kept for older screens that offered "packages": the wallet replaces them.
void openPackages(BuildContext context) => openTopUp(context);

void openAstrologer(BuildContext context, int id) => push(context, AstrologerProfileScreen(id: id));

Future<void> openCallWith(BuildContext context, Map<String, dynamic> peer, {bool video = true}) async {
  if (!await requireLogin(context) || !context.mounted) return;
  push(context, OutgoingCallScreen(astrologerId: asInt(peer['id']), name: peer['name']?.toString() ?? '', photo: peer['photo']?.toString(), video: video, info: peer));
}

/// Kept for screens that only know video calls.
Future<void> openVideoCallWith(BuildContext context, Map<String, dynamic> peer) => openCallWith(context, peer, video: true);

ChatScreen buildChat(int conversationId, Map<String, dynamic> peer) => ChatScreen(
      conversationId: conversationId,
      peer: peer,
      onVideoCall: (c, p) => openCallWith(c, p, video: true),
      onAudioCall: (c, p) => openCallWith(c, p, video: false),
      onPaymentRequired: (c) => openTopUp(c, forName: peer['name']?.toString()),
      onOpenProfile: (c, p) => openAstrologer(c, asInt(p['id'])),
    );

/// Opens (or creates) the conversation with an astrologer and shows the chat screen.
Future<void> openChat(BuildContext context, Astrologer a) async {
  if (!await requireLogin(context) || !context.mounted) return;
  if (!a.chatEnabled) {
    showSnack(context, tr('{name} is not available for chat right now', {'name': a.name}), error: true);
    return;
  }
  try {
    final res = asMap(await Api.post('/app/conversations', {'astrologer_id': a.id}));
    if (!context.mounted) return;
    final peer = {...a.raw, ...asMap(res['peer'])};
    if (peer['name'] == null) peer.addAll({'id': a.id, 'name': a.name, 'photo': a.photo});
    push(context, buildChat(asInt(res['id']), peer));
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  }
}

/// Audio (default) or video call with an astrologer, with availability checks.
void startCall(BuildContext context, Astrologer a, {bool video = false}) {
  final enabled = video ? a.callEnabled : a.raw['audio_enabled'] != false;
  if (!enabled) {
    showSnack(context, tr('{name} is not taking calls right now', {'name': a.name}), error: true);
  } else if (!a.online) {
    showSnack(context, tr('{name} is offline. Send a chat message or book an appointment.', {'name': a.name}), error: true);
  } else if (a.busy) {
    showSnack(context, tr('{name} is on another call. Please try again shortly.', {'name': a.name}), error: true);
  } else {
    openCallWith(context, a.raw.isNotEmpty ? a.raw : {'id': a.id, 'name': a.name, 'photo': a.photo}, video: video);
  }
}

/// Kept for older screens.
void startVideoCall(BuildContext context, Astrologer a) => startCall(context, a, video: true);

void openLive(BuildContext context, Map<String, dynamic> live) => push(context, LiveScreen(item: live));

Future<void> openExternal(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showSnack(context, tr('Could not open the link'), error: true);
}

/// Home banner tap -> temple / pooja / donation / live / website (all set in admin).
void openBanner(BuildContext context, Map<String, dynamic> b) {
  final id = b['link_id'] == null ? null : asInt(b['link_id']);
  switch (b['link_type']) {
    case 'temple':
      if (id != null) push(context, TempleDetailScreen(id: id));
      break;
    case 'pooja':
      push(context, const EPoojaScreen());
      break;
    case 'donation':
      push(context, const DonationScreen());
      break;
    case 'live':
      push(context, const LiveListScreen());
      break;
    case 'astrologer':
      if (id != null) openAstrologer(context, id);
      break;
    case 'astrologers':
      push(context, const AstrologersScreen());
      break;
    case 'store':
      push(context, const StoreHomeScreen());
      break;
    case 'product':
      if (id != null) push(context, ProductDetailScreen(id: id));
      break;
    case 'premium':
      push(context, const PremiumScreen());
      break;
    case 'horoscope':
      push(context, const HoroscopeScreen());
      break;
    case 'kundli':
      push(context, const KundliFormScreen());
      break;
    case 'community':
      push(context, const CommunityScreen());
      break;
    case 'mantra':
      push(context, const MantraScreen());
      break;
    case 'offers':
      push(context, const OffersScreen());
      break;
    case 'url':
      final url = b['link_url']?.toString() ?? '';
      if (url.isNotEmpty) openExternal(context, url);
      break;
  }
}
