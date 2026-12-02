import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets.dart';
import 'shell.dart';

const _days = [('mon', 'Monday'), ('tue', 'Tuesday'), ('wed', 'Wednesday'), ('thu', 'Thursday'), ('fri', 'Friday'), ('sat', 'Saturday'), ('sun', 'Sunday')];

/// "Availability Status" + "Manage Availability": services, working hours, auto reply, break.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  Map<String, Map<String, dynamic>>? _days0;
  final _reply = TextEditingController();
  late Map<String, dynamic> _a = context.read<Session>().account;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.get('/app/pandit/availability').then((r) {
      if (!mounted) return;
      setState(() {
        _days0 = asMap(r['days']).map((k, v) => MapEntry(k, asMap(v)));
        _reply.text = r['auto_reply']?.toString() ?? '';
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _profile(Map<String, dynamic> data) async {
    try {
      final r = asMap(await Api.post('/app/pandit/profile', data));
      if (!mounted) return;
      context.read<Session>().updateAccount(r);
      setState(() => _a = context.read<Session>().account);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _online(bool v) async {
    try {
      final r = asMap(await Api.post('/app/astro/status', {'online': v}));
      if (!mounted) return;
      context.read<Session>().updateAccount(r);
      setState(() => _a = context.read<Session>().account);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<String?> _time(String current) async {
    final p = current.split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
    return t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await Api.post('/app/pandit/availability', {'days': _days0});
      await _profile({'auto_reply': _reply.text.trim()});
      if (mounted) showSnack(context, tr('Availability saved'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(String hm) {
    final p = hm.split(':');
    return MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
  }

  @override
  Widget build(BuildContext context) {
    final status = context.watch<PanditStatus>();
    final breakUntil = asDate(_a['break_until']);
    final onBreak = breakUntil != null && breakUntil.isAfter(DateTime.now());
    return PanditPage(
      title: 'Manage',
      titleAccent: 'Availability',
      subtitle: 'Set when users can consult you.',
      content: [
        AstroCard(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          color: status.onlineSwitch ? const Color(0xFFEFFAF3) : Colors.white,
          child: Row(children: [
            Icon(Icons.circle, color: status.onlineSwitch ? AppColors.online : Colors.grey, size: 14),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(status.onlineSwitch ? 'Online' : 'Offline'), style: AppText.display(size: 18)),
                Text(tr('You are {s} to receive consultation requests', {'s': tr(status.onlineSwitch ? 'available' : 'not available')}),
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ]),
            ),
            Switch(value: status.onlineSwitch, onChanged: _online),
          ]),
        ),
        AstroCard(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: EdgeInsets.zero,
          child: Column(children: [
            SwitchListTile(
                secondary: Icon(Icons.chat_bubble_outline, color: AppColors.orange),
                title: Text(tr('Accept Chat')),
                value: _a['chat_enabled'] != false,
                onChanged: (v) => _profile({'chat_enabled': v})),
            SwitchListTile(
                secondary: const Icon(Icons.call_outlined, color: AppColors.green),
                title: Text(tr('Accept Audio Calls')),
                value: _a['audio_enabled'] != false,
                onChanged: (v) => _profile({'audio_enabled': v})),
            SwitchListTile(
                secondary: const Icon(Icons.videocam_outlined, color: AppColors.violet),
                title: Text(tr('Accept Video Calls')),
                value: _a['call_enabled'] != false,
                onChanged: (v) => _profile({'call_enabled': v})),
            ListTile(
              leading: Icon(Icons.coffee_outlined, color: AppColors.gold),
              title: Text(tr('Break Time')),
              subtitle: Text(onBreak ? tr('On break until {t}', {'t': TimeOfDay.fromDateTime(breakUntil).format(context)}) : tr('Not on break')),
              trailing: onBreak
                  ? TextButton(onPressed: () => _profile({'break_minutes': 0}), child: Text(tr('End break')))
                  : PopupMenuButton<int>(
                      onSelected: (m) => _profile({'break_minutes': m}),
                      itemBuilder: (_) => [
                        for (final m in [15, 30, 60]) PopupMenuItem(value: m, child: Text(tr('{m} minutes', {'m': m})))
                      ],
                      child: Text(tr('Take a break'), style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600)),
                    ),
            ),
          ]),
        ),
        const AstroSection('Working Hours'),
        if (_days0 == null)
          const SkeletonList()
        else
          AstroCard(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final (key, name) in _days)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 92, child: Text(tr(name), style: const TextStyle(fontWeight: FontWeight.w600))),
                    Expanded(
                      child: _days0![key]!['on'] == true
                          ? Row(children: [
                              TextButton(
                                onPressed: () async {
                                  final t = await _time(_days0![key]!['from']);
                                  if (t != null) setState(() => _days0![key]!['from'] = t);
                                },
                                child: Text(_label(_days0![key]!['from'])),
                              ),
                              const Text('–'),
                              TextButton(
                                onPressed: () async {
                                  final t = await _time(_days0![key]!['to']);
                                  if (t != null) setState(() => _days0![key]!['to'] = t);
                                },
                                child: Text(_label(_days0![key]!['to'])),
                              ),
                            ])
                          : Text(tr('Off'), style: const TextStyle(color: AppColors.muted)),
                    ),
                    Switch(value: _days0![key]!['on'] == true, onChanged: (v) => setState(() => _days0![key]!['on'] = v)),
                  ]),
                ),
            ]),
          ),
        const AstroSection('Auto Reply Message'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _reply,
            maxLines: 3,
            maxLength: 300,
            decoration: InputDecoration(hintText: tr('Sent automatically when a user starts a chat while you are offline.')),
          ),
        ),
      ],
      bottom: GradientButton('Save Changes', busy: _busy, onPressed: _save),
    );
  }
}
