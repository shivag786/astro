import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'models.dart';
import 'widgets.dart';

/// Firebase push notifications. Firebase is set up from the server config (Admin → Notifications → Settings),
/// so no google-services.json is needed in the app. Without that config, push stays off and nothing else changes.
class Push {
  /// Set by each app: navigator for the foreground banner and for opening screens.
  static GlobalKey<NavigatorState>? navigatorKey;

  /// Set by each app: opens the right screen for a tapped notification (data: type, conversation_id, order_id…).
  static void Function(BuildContext context, Map<String, dynamic> data)? onOpen;

  static String? _token;
  static bool _started = false;
  static final List<StreamSubscription> _subs = [];

  /// Registers this device for the logged-in account. Safe to call many times.
  static Future<void> start(AppConfig config, String role) async {
    final c = config.push;
    if (c['enabled'] != true) return;
    final appId = (role == 'astrologer' ? c['app_id_astrologer'] : c['app_id_user'])?.toString() ?? '';
    if (appId.isEmpty) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: c['api_key'].toString(),
            appId: appId,
            messagingSenderId: c['sender_id'].toString(),
            projectId: c['project_id'].toString(),
          ),
        );
      }
      final m = FirebaseMessaging.instance;
      await m.requestPermission(); // Android 13+ / iOS ask once
      // Classic FCM registration token: what the server's HTTP v1 send API (api/lib/notify.php) targets.
      // ignore: deprecated_member_use
      _token = await m.getToken();
      if (_token != null) await _register(_token!);
      if (_started) return;
      _started = true;
      // ignore: deprecated_member_use
      _subs.add(m.onTokenRefresh.listen((t) {
        _token = t;
        _register(t);
      }));
      _subs.add(FirebaseMessaging.onMessage.listen(_foreground));
      _subs.add(FirebaseMessaging.onMessageOpenedApp.listen((msg) => _open(msg.data)));
      final initial = await m.getInitialMessage();
      if (initial != null) Future.delayed(const Duration(milliseconds: 800), () => _open(initial.data));
    } catch (e) {
      debugPrint('Push not started: $e');
    }
  }

  /// Logout: this device should stop getting the account's notifications.
  static Future<void> stop() async {
    final t = _token;
    _token = null;
    if (t == null) return;
    try {
      await Api.post('/app/push/unregister', {'token': t});
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }

  static Future<void> _register(String token) async {
    try {
      await Api.post('/app/push/register', {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'});
    } catch (_) {}
  }

  /// App is open: show the message as a banner (Android shows nothing by itself in the foreground).
  static void _foreground(RemoteMessage msg) {
    final ctx = navigatorKey?.currentContext;
    final n = msg.notification;
    if (ctx == null || n == null) return;
    final messenger = ScaffoldMessenger.maybeOf(ctx);
    if (messenger == null) {
      showSnack(ctx, [n.title, n.body].whereType<String>().join(': '));
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (n.title != null) Text(n.title!, style: const TextStyle(fontWeight: FontWeight.w700)),
        if (n.body != null) Text(n.body!, maxLines: 2, overflow: TextOverflow.ellipsis),
      ]),
      duration: const Duration(seconds: 4),
      action: onOpen == null ? null : SnackBarAction(label: 'Open', onPressed: () => _open(msg.data)),
    ));
  }

  static void _open(Map<String, dynamic> data) {
    // Analytics: the person tapped this notification (open + click).
    final logId = int.tryParse(data['log_id']?.toString() ?? '');
    if (logId != null) Api.post('/app/push/opened', {'log_id': logId}).catchError((_) => null);
    final ctx = navigatorKey?.currentContext;
    if (ctx != null && onOpen != null) onOpen!(ctx, data);
  }
}
