import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Loads any Google Font by name (weights 400–700) into one Flutter font family, so bold and medium text
/// use the real weights. Files are downloaded once from Google Fonts and cached on the phone (works offline after).
class RemoteFonts {
  static final Map<String, Future<String?>> _loading = {};

  /// Returns the registered family name, or null when the font could not be loaded.
  static Future<String?> load(String name) => _loading[name] ??= _load(name).then((f) {
        if (f == null) _loading.remove(name); // try again next time
        return f;
      });

  static String _slug(String name) => name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

  static Future<String?> _load(String name) async {
    try {
      final slug = _slug(name);
      final dir = Directory('${(await getApplicationSupportDirectory()).path}/fonts/$slug');
      var files = dir.existsSync() ? dir.listSync().whereType<File>().where((f) => f.path.endsWith('.ttf')).toList() : <File>[];
      if (files.isEmpty) files = await _download(name, dir);
      if (files.isEmpty) return null;
      final family = 'AppFont-$slug';
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(f.readAsBytes().then((b) => ByteData.view(b.buffer)));
      }
      await loader.load();
      return family;
    } catch (_) {
      return null;
    }
  }

  /// Asks the Google Fonts CSS API for TrueType files (it serves .ttf to non-browser clients).
  /// Fonts without every weight are retried with fewer weights.
  static Future<List<File>> _download(String name, Directory dir) async {
    final family = Uri.encodeQueryComponent(name).replaceAll('%20', '+');
    for (final weights in ['wght@400;500;600;700', 'wght@400;700', '']) {
      final url = 'https://fonts.googleapis.com/css2?family=$family${weights.isEmpty ? '' : ':$weights'}';
      final css = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (css.statusCode != 200) continue;
      final byWeight = <String, String>{};
      for (final m in RegExp(r"font-weight:\s*(\d+);[^}]*?url\((https://[^)]+\.ttf)\)").allMatches(css.body)) {
        byWeight.putIfAbsent(m.group(1)!, () => m.group(2)!);
      }
      if (byWeight.isEmpty) continue;
      dir.createSync(recursive: true);
      final files = <File>[];
      for (final e in byWeight.entries) {
        final res = await http.get(Uri.parse(e.value)).timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) continue;
        final f = File('${dir.path}/${e.key}.ttf');
        await f.writeAsBytes(res.bodyBytes, flush: true);
        files.add(f);
      }
      return files;
    }
    return [];
  }
}
