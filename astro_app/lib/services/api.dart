import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

class ApiException implements Exception {
  final int status;
  final String message;
  final String? code;

  ApiException(this.status, this.message, [this.code]);

  bool get paymentRequired => code == 'payment_required' || status == 402;

  @override
  String toString() => message;
}

/// Small JSON client for the PHP API. The auth token is sent as X-Auth-Token.
class Api {
  static String? token;

  /// Called when the server says the session is invalid (401).
  static void Function()? onUnauthorized;

  static final http.Client _client = http.Client();

  static Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    return Uri.parse('$kApiBase$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  static Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null) 'X-Auth-Token': token!,
      };

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _client.get(_uri(path, query), headers: _headers));

  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      _send(() => _client.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  static Future<dynamic> _send(Future<http.Response> Function() request) async {
    http.Response res;
    try {
      res = await request().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException(0, 'Server is not responding ($kApiBase). Check your internet, or that the server address is correct.');
    } catch (e) {
      throw ApiException(0, 'Cannot reach the server ($kApiBase). Check your internet, or that the server address is correct.');
    }

    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }

    if (res.statusCode >= 400) {
      final msg = data is Map && data['error'] != null ? data['error'].toString() : 'Something went wrong (${res.statusCode})';
      final code = data is Map ? data['code']?.toString() : null;
      if (res.statusCode == 401 && token != null) onUnauthorized?.call();
      throw ApiException(res.statusCode, msg, code);
    }
    return data;
  }
}
