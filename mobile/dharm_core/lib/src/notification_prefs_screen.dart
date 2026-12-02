import 'package:flutter/material.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'motion.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

const _channelLabels = {'email': 'Email', 'whatsapp': 'WhatsApp', 'push': 'Push', 'inapp': 'In-app'};
const _channelIcons = {'email': Icons.mail_outline, 'whatsapp': Icons.chat_outlined, 'push': Icons.notifications_active_outlined, 'inapp': Icons.notifications_none};

/// "Notification preferences": per category, which channels (email / WhatsApp / push / in-app) the person wants,
/// and how often they want offers. Account & security messages always arrive.
class NotificationPrefsScreen extends StatefulWidget {
  const NotificationPrefsScreen({super.key});

  @override
  State<NotificationPrefsScreen> createState() => _NotificationPrefsScreenState();
}

class _NotificationPrefsScreenState extends State<NotificationPrefsScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/notification-prefs'));
      if (mounted) setState(() => _data = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save(Map<String, dynamic> body) async {
    setState(() => _saving = true);
    try {
      final r = asMap(await Api.post('/app/notification-prefs', body));
      if (mounted) setState(() => _data = r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toggle(String cat, String ch, bool on) {
    // update on screen at once, then save
    setState(() {
      for (final c in asMapList(_data!['categories'])) {
        if (c['key'] != cat) continue;
        for (final x in asMapList(c['channels'])) {
          if (x['key'] == ch) x['on'] = on;
        }
      }
    });
    _save({
      'channels': {
        cat: {ch: on}
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Notification preferences')),
        actions: [if (_saving) const Padding(padding: EdgeInsets.all(16), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))],
      ),
      body: _error != null
          ? EmptyView(icon: Icons.error_outline, title: _error!, action: TextButton(onPressed: _load, child: Text(tr('Retry'))))
          : _data == null
              ? const SkeletonList()
              : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                  Text(tr('Choose how we contact you. Messages about your account and security always arrive.'), style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 14),
                  for (final c in asMapList(_data!['categories'])) _category(c),
                  if (asMapList(_data!['categories']).any((c) => c['marketing'] == true)) ...[
                    const SizedBox(height: 8),
                    Text(tr('How often can we send offers?'), style: AppText.sectionTitle),
                    const SizedBox(height: 8),
                    AstroCard(
                      padding: EdgeInsets.zero,
                      child: RadioGroup<String>(
                        groupValue: _data!['promo_frequency']?.toString(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _data!['promo_frequency'] = v);
                          _save({'promo_frequency': v});
                        },
                        child: Column(children: [
                          for (final o in asMapList(_data!['frequency_options']))
                            RadioListTile<String>(value: o['key'].toString(), title: Text(tr(o['label'].toString())), dense: true),
                        ]),
                      ),
                    ),
                  ],
                ]),
    );
  }

  Widget _category(Map<String, dynamic> c) {
    final locked = c['locked'] == true;
    final off = c['marketing'] == true && _data!['promo_frequency'] == 'off';
    return AstroCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr(c['label'].toString()), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          if (locked) Tag(tr('Always on'), color: AppColors.green),
          if (off) Tag(tr('Unsubscribed'), color: AppColors.muted),
        ]),
        Text(tr(c['description'].toString()), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final ch in asMapList(c['channels']))
            FilterChip(
              avatar: Icon(_channelIcons[ch['key']] ?? Icons.circle, size: 16, color: ch['on'] == true ? Colors.white : AppColors.muted),
              label: Text(tr(_channelLabels[ch['key']] ?? ch['key'].toString())),
              selected: ch['on'] == true,
              onSelected: locked || off ? null : (v) => _toggle(c['key'].toString(), ch['key'].toString(), v),
            ),
        ]),
      ]),
    );
  }
}
