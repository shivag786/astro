import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int status;
  final String message;
  final String? code;

  ApiException(this.status, this.message, [this.code]);

  bool get paymentRequired => code == 'payment_required' || status == 402;

  @override
  String toString() => message;
}

/// JSON client for the PHP API. Set [Api.base] once in main().
class Api {
  /// e.g. https://yourdomain.com/api
  static String base = '';
  static String? token;

  /// Current app language, sent as X-Lang so the server can translate content.
  static String lang = 'en';

  /// Device name sent as X-Device, shown in Devices & sessions (e.g. "Android 14").
  static String device = '';

  /// Called when the server says the session is invalid (401).
  static void Function()? onUnauthorized;

  static final http.Client _client = http.Client();

  /// Shown when the phone cannot reach the server / the server is too slow (see [isNetworkError]).
  static const offlineMessage = 'No internet connection. Please check your network and try again.';
  static const timeoutMessage = 'The server is taking too long to respond. Please try again.';

  /// Technical reason for the last network failure (host + exception), shown small under the offline screen.
  static String? lastNetworkError;

  static Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    return Uri.parse('$base$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  static Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-Lang': lang,
        if (device.isNotEmpty) 'X-Device': device.replaceAll(RegExp(r'[^\x20-\x7E]'), ''),
        if (token != null) 'X-Auth-Token': token!,
      };

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send(() => _client.get(_uri(path, query), headers: _headers));

  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send(() => _client.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  /// Multipart upload: [files] maps form field -> local file path.
  static Future<dynamic> upload(String path, {Map<String, String> fields = const {}, Map<String, String> files = const {}}) {
    return _send(() async {
      final req = http.MultipartRequest('POST', _uri(path))
        ..headers.addAll({'Accept': 'application/json', 'X-Lang': lang, if (token != null) 'X-Auth-Token': token!})
        ..fields.addAll(fields);
      for (final e in files.entries) {
        req.files.add(await http.MultipartFile.fromPath(e.key, e.value));
      }
      return http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 60)));
    });
  }

  static Future<dynamic> _send(Future<http.Response> Function() request) async {
    http.Response res;
    try {
      res = await request().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      if (kDebugMode) debugPrint('API timeout: $base');
      lastNetworkError = 'Timeout: $base';
      throw ApiException(0, timeoutMessage);
    } catch (e) {
      if (kDebugMode) debugPrint('API unreachable ($base): $e');
      final detail = e.toString();
      lastNetworkError = '$base\n${detail.length > 160 ? detail.substring(0, 160) : detail}';
      throw ApiException(0, offlineMessage);
    }

    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }

    if (res.statusCode >= 400) {
      final msg = data is Map && data['error'] != null
          ? data['error'].toString()
          : res.statusCode >= 500
              ? 'Our server ran into a problem. Please try again in a moment.'
              : 'Something went wrong (${res.statusCode}). Please try again.';
      final code = data is Map ? data['code']?.toString() : null;
      if (res.statusCode == 401 && token != null) onUnauthorized?.call();
      throw ApiException(res.statusCode, msg, code);
    }
    return data;
  }
}

/// Full URL for files stored by the API (uploads/...) or pass-through for absolute links.
String imageUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  return '${Api.base}/${path.startsWith('/') ? path.substring(1) : path}';
}
