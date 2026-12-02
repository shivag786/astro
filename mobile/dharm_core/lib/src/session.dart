import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';
import 'push.dart';
import 'theme.dart';

/// Login state + app config. Each app creates it with its own fixed role.
class Session extends ChangeNotifier {
  /// 'user' for the Astrovani app, 'astrologer' for the Astrovani Pandit app.
  final String role;

  Session({required this.role}) {
    instance = this;
  }

  /// The app's session (for code without a BuildContext, e.g. admin-managed lists).
  static Session? instance;

  String get _tokenKey => 'auth_token_$role';
  static const _seenOnboardingKey = 'seen_onboarding';
  static const _guestKey = 'guest_mode';
  static const _themeKey = 'app_theme';

  String? token;
  Map<String, dynamic> account = {};
  AppConfig config = AppConfig();
  bool ready = false;
  bool seenOnboarding = false;

  /// Browsing without an account (user app). Login is asked only for actions.
  bool guest = false;

  /// The splash stays at least this long, then the app opens the right screen for the login state.
  static Duration minSplash = const Duration(seconds: 3);

  bool get loggedIn => token != null;
  bool get canBrowse => loggedIn || guest;
  String get name => account['name']?.toString() ?? '';
  int get id => asInt(account['id']);

  DateTime _configAt = DateTime.now();
  AppLifecycleListener? _life;

  /// Back from the background after a while: fetch the admin's latest settings (theme, home layout, categories,
  /// feature switches) and account (premium, blocks) so changes show without an app update.
  Future<void> _onResume() async {
    if (DateTime.now().difference(_configAt) < const Duration(minutes: 1)) return;
    await refreshConfig();
    if (loggedIn) {
      try {
        await refreshMe();
      } catch (_) {}
    }
  }

  Future<void> init() async {
    final started = DateTime.now();
    _life ??= AppLifecycleListener(onResume: _onResume);
    Api.onUnauthorized = () => _clear();
    Api.device = _deviceName();
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString(_tokenKey);
    seenOnboarding = prefs.getBool(_seenOnboardingKey) ?? false;
    guest = prefs.getBool(_guestKey) ?? false;
    Api.token = token;

    // Last known admin theme first, so the splash already has the right colours.
    _applyTheme(asMap(_decode(prefs.getString(_themeKey))));
    await refreshConfig(notify: false);
    if (token != null) {
      try {
        await refreshMe(notify: false);
        Push.start(config, role); // not awaited: never delays the app start
      } on ApiException catch (e) {
        if (e.status == 401 || e.status == 403) await _clear(notify: false);
      }
    }
    final wait = minSplash - DateTime.now().difference(started);
    if (wait > Duration.zero) await Future.delayed(wait);
    ready = true;
    notifyListeners();
  }

  Future<void> refreshConfig({bool notify = true}) async {
    try {
      config = AppConfig.fromJson(asMap(await Api.get('/app/dharm/config')));
      _configAt = DateTime.now();
      _applyTheme(config.theme);
      SharedPreferences.getInstance().then((p) => p.setString(_themeKey, jsonEncode(config.theme)));
      if (notify) notifyListeners();
    } catch (_) {/* keep defaults */}
  }

  void _applyTheme(Map<String, dynamic> theme) {
    AppColors.apply(theme);
    AppFonts.apply(theme, onLoaded: notifyListeners); // a downloaded font swaps in when ready
  }

  static dynamic _decode(String? s) {
    try {
      return s == null ? null : jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshMe({bool notify = true}) async {
    final res = asMap(await Api.get('/app/me'));
    _apply(res);
    if (notify) notifyListeners();
  }

  void _apply(Map<String, dynamic> res) {
    account = asMap(res[role == 'user' ? 'user' : 'astrologer']);
  }

  Future<void> markOnboardingSeen() async {
    seenOnboarding = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenOnboardingKey, true);
    notifyListeners();
  }

  /// "Get Started" -> explore the app as a guest.
  Future<void> enterGuest() async {
    guest = true;
    seenOnboarding = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guestKey, true);
    await prefs.setBool(_seenOnboardingKey, true);
    notifyListeners();
  }

  Future<void> _store(Map<String, dynamic> res) async {
    if (res['role'] != role) {
      throw ApiException(403, role == 'user' ? 'Please use the Astrovani Pandit app to log in as an astrologer.' : 'This login is not an astrologer account.');
    }
    token = res['token'];
    Api.token = token;
    _apply(res);
    guest = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token!);
    await prefs.setBool(_guestKey, false);
    notifyListeners();
    Push.start(config, role);
  }

  /// Stores a login response from another flow (OTP verification, registration with documents...).
  Future<void> applyLogin(Map<String, dynamic> res) => _store(res);

  /// Email / mobile + password. Returns the server answer when the email still needs its verification code
  /// (`needs_verification`, `email`); otherwise logs in and returns null.
  Future<Map<String, dynamic>?> login(String login, String password) async {
    final res = asMap(await Api.post('/app/login', {'role': role, 'login': login, 'password': password}));
    if (res['needs_verification'] == true) return res;
    await _store(res);
    return null;
  }

  bool _googleReady = false;

  /// Google sign-in. Returns null when the person closes the Google sheet; otherwise the server answer
  /// (logged in, or `registered: false` with the email when no astrologer account uses it).
  Future<Map<String, dynamic>?> googleSignIn() async {
    final google = GoogleSignIn.instance;
    try {
      if (!_googleReady) {
        await google.initialize(serverClientId: config.googleClientId.isEmpty ? null : config.googleClientId);
        _googleReady = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw ApiException(0, 'Google did not return a sign-in token. Please try again.');
      final res = asMap(await Api.post('/app/google', {'id_token': idToken, 'role': role}));
      if (res['registered'] != false) await _store(res);
      return res;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw ApiException(0, 'Google sign-in failed: ${e.description ?? e.code.name}');
    } finally {
      // Let the account picker show again next time (switching Google accounts).
      google.signOut().catchError((_) {});
    }
  }

  static String _deviceName() {
    try {
      final os = Platform.isIOS
          ? 'iPhone'
          : Platform.isAndroid
              ? 'Android'
              : Platform.operatingSystem;
      final v = Platform.operatingSystemVersion.replaceAll(RegExp(r'[^\x20-\x7E]'), '');
      final s = '$os - $v'; // ASCII only: HTTP header values can't hold characters like '·'
      return s.length > 100 ? s.substring(0, 100) : s;
    } catch (_) {
      return '';
    }
  }

  Future<void> register(Map<String, dynamic> data) async {
    final res = await Api.post('/app/register', data);
    await _store(asMap(res));
  }

  void updateAccount(Map<String, dynamic> res) {
    _apply(res);
    notifyListeners();
  }

  Future<void> logout() async {
    await Push.stop();
    try {
      await Api.post('/app/logout');
    } catch (_) {}
    await _clear();
  }

  Future<void> _clear({bool notify = true}) async {
    token = null;
    account = {};
    guest = false;
    Api.token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.setBool(_guestKey, false);
    if (notify) notifyListeners();
  }
}

/// Shown when a guest tries an action that needs an account. Set by the app (login sheet).
typedef LoginPrompt = Future<bool> Function(BuildContext context);

class AuthGate {
  static LoginPrompt? prompt;
}

/// Returns true when the user is logged in (asks a guest to log in first).
Future<bool> requireLogin(BuildContext context) async {
  if (context.read<Session>().loggedIn) return true;
  final prompt = AuthGate.prompt;
  if (prompt == null) return false;
  return prompt(context);
}
