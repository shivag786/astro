import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'api.dart';

/// Holds login state for both roles (user / astrologer) and the app config.
class Session extends ChangeNotifier {
  static const _tokenKey = 'auth_token';
  static const _roleKey = 'auth_role';

  String? token;
  String? role;
  Map<String, dynamic> account = {};
  Map<String, dynamic>? activePackage;
  AppConfig config = AppConfig();
  bool ready = false;

  bool get loggedIn => token != null;
  bool get isUser => role == 'user';
  bool get isAstrologer => role == 'astrologer';
  String get name => account['name']?.toString() ?? '';

  Future<void> init() async {
    Api.onUnauthorized = () => _clear();
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString(_tokenKey);
    role = prefs.getString(_roleKey);
    Api.token = token;

    try {
      config = AppConfig.fromJson(Map<String, dynamic>.from(await Api.get('/app/config')));
    } catch (_) {/* keep defaults, app still opens */}

    if (token != null) {
      try {
        await refreshMe();
      } on ApiException catch (e) {
        if (e.status == 401 || e.status == 403) await _clear(notify: false);
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> refreshConfig() async {
    try {
      config = AppConfig.fromJson(Map<String, dynamic>.from(await Api.get('/app/config')));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshMe() async {
    final res = Map<String, dynamic>.from(await Api.get('/app/me'));
    _applyAccount(res);
    activePackage = res['active_package'] == null ? null : Map<String, dynamic>.from(res['active_package']);
    notifyListeners();
  }

  void _applyAccount(Map<String, dynamic> res) {
    role = res['role'];
    account = Map<String, dynamic>.from(res[role == 'user' ? 'user' : 'astrologer'] ?? {});
  }

  Future<void> _store(Map<String, dynamic> res) async {
    token = res['token'];
    Api.token = token;
    _applyAccount(res);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token!);
    await prefs.setString(_roleKey, role!);
    notifyListeners();
  }

  Future<void> login(String role, String login, String password) async {
    final res = await Api.post('/app/login', {'role': role, 'login': login, 'password': password});
    await _store(Map<String, dynamic>.from(res));
  }

  Future<void> register(Map<String, dynamic> data) async {
    final res = await Api.post('/app/register', data);
    await _store(Map<String, dynamic>.from(res));
  }

  void updateAccount(Map<String, dynamic> res) {
    _applyAccount(res);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await Api.post('/app/logout');
    } catch (_) {}
    await _clear();
  }

  Future<void> _clear({bool notify = true}) async {
    token = null;
    role = null;
    account = {};
    Api.token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_roleKey);
    if (notify) notifyListeners();
  }
}
