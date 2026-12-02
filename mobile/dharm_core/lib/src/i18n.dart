import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'theme.dart';

/// App language system.
/// - UI texts are written in English in the code and wrapped with tr('...').
/// - Translations come from the server (Admin > Languages / Translations) and are cached offline.
/// - The chosen language is also sent to the API (X-Lang) so content can be auto-translated.
class I18n extends ChangeNotifier {
  static final I18n instance = I18n._();

  I18n._();

  static const _langKey = 'app_lang';
  static const _stringsKey = 'app_lang_strings_';

  String lang = 'en';
  Map<String, String> _strings = {};
  List<Map<String, dynamic>> languages = [
    {'code': 'en', 'name': 'English', 'native_name': 'English'},
    {'code': 'hi', 'name': 'Hindi', 'native_name': 'हिन्दी'},
    {'code': 'gu', 'name': 'Gujarati', 'native_name': 'ગુજરાતી'},
  ];
  bool chosen = false; // user picked a language at least once

  String get nativeName => languages.firstWhere((l) => l['code'] == lang, orElse: () => {'native_name': lang})['native_name'].toString();

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    lang = prefs.getString(_langKey) ?? 'en';
    chosen = prefs.containsKey(_langKey);
    Api.lang = lang;
    _strings = _decode(prefs.getString(_stringsKey + lang));
    refresh(); // update in background
  }

  Map<String, String> _decode(String? raw) {
    if (raw == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw)).map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  /// Fetches languages + strings for the current language from the server.
  Future<void> refresh() async {
    try {
      final r = await Api.get('/app/i18n', query: {'lang': lang});
      if (r is! Map) return;
      final langs = r['languages'];
      if (langs is List && langs.isNotEmpty) languages = langs.map((e) => Map<String, dynamic>.from(e)).toList();
      final s = r['strings'];
      if (s is Map) {
        _strings = s.map((k, v) => MapEntry(k.toString(), v.toString()));
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_stringsKey + lang, jsonEncode(_strings));
      }
      notifyListeners();
    } catch (_) {/* offline: keep cached */}
  }

  Future<void> setLanguage(String code) async {
    final prefs = await SharedPreferences.getInstance();
    lang = code;
    chosen = true;
    Api.lang = code;
    await prefs.setString(_langKey, code);
    _strings = _decode(prefs.getString(_stringsKey + code));
    notifyListeners();
    await refresh();
  }

  /// For tests / previews: set language strings directly.
  @visibleForTesting
  void debugSet(String code, Map<String, String> strings) {
    lang = code;
    _strings = strings;
    notifyListeners();
  }

  String t(String text, [Map<String, Object?>? args]) {
    var out = lang == 'en' ? text : (_strings[text] ?? text);
    args?.forEach((k, v) => out = out.replaceAll('{$k}', '${v ?? ''}'));
    return out;
  }
}

/// Translate a UI text. Use {name} placeholders with [args]: tr('{n} followers', {'n': 12}).
String tr(String text, [Map<String, Object?>? args]) => I18n.instance.t(text, args);

/// Bottom sheet to choose the app language.
Future<void> showLanguagePicker(BuildContext context) {
  final i18n = I18n.instance;
  return showModalBottomSheet(
    context: context,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Text(tr('Choose language'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          ),
          ...i18n.languages.map((l) {
            final selected = l['code'] == i18n.lang;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: selected ? AppColors.soft : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: selected ? AppColors.saffron : AppColors.line),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: CircleAvatar(
                    backgroundColor: selected ? AppColors.saffron : AppColors.cream,
                    child: Text(l['native_name'].toString().characters.first,
                        style: TextStyle(color: selected ? Colors.white : AppColors.saffronDark, fontWeight: FontWeight.w700)),
                  ),
                  title: Text(l['native_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l['name'].toString()),
                  trailing: selected ? Icon(Icons.check_circle, color: AppColors.saffron) : null,
                  onTap: () {
                    Navigator.pop(c);
                    i18n.setLanguage(l['code'].toString());
                  },
                ),
              ),
            );
          }),
        ]),
      ),
    ),
  );
}

/// Small pill button showing the current language (e.g. on onboarding / app bars).
class LanguageButton extends StatelessWidget {
  final bool light;

  const LanguageButton({super.key, this.light = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: I18n.instance,
      builder: (_, __) => InkWell(
        onTap: () => showLanguagePicker(context),
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: light ? Colors.white.withAlpha(40) : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: light ? Colors.white54 : AppColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.translate, size: 17, color: light ? Colors.white : AppColors.saffronDark),
            const SizedBox(width: 6),
            Text(I18n.instance.nativeName, style: TextStyle(fontWeight: FontWeight.w600, color: light ? Colors.white : AppColors.ink, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}
