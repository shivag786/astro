import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api.dart';
import '../../services/session.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Packages for the future paid mode. While free mode is ON it just shows a banner.
class PackagesScreen extends StatefulWidget {
  const PackagesScreen({super.key});

  @override
  State<PackagesScreen> createState() => _PackagesScreenState();
}

class _PackagesScreenState extends State<PackagesScreen> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/packages');
      if (mounted) setState(() => _data = Map<String, dynamic>.from(r));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = context.read<Session>().config.currency;
    final support = context.read<Session>().config.supportPhone;
    return Scaffold(
      appBar: AppBar(title: const Text('Packages')),
      body: _error != null
          ? EmptyView(icon: Icons.error_outline, title: _error!)
          : _data == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: [
                  if (_data!['free_mode'] == true)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
                      child: const Row(children: [
                        Icon(Icons.card_giftcard, color: AppColors.gold, size: 36),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Everything is FREE right now!',
                                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                            SizedBox(height: 4),
                            Text('Enjoy unlimited chat and video consultations during our launch period.',
                                style: TextStyle(color: Colors.white70)),
                          ]),
                        ),
                      ]),
                    ),
                  if (_data!['active_package'] != null) ...[
                    const SizedBox(height: 14),
                    SectionCard(
                      child: Row(children: [
                        const Icon(Icons.workspace_premium, color: AppColors.gold, size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Your plan: ${_data!['active_package']['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('${_data!['active_package']['chat_minutes_left']} min chat • ${_data!['active_package']['call_minutes_left']} min video left',
                                style: const TextStyle(color: AppColors.muted)),
                          ]),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if ((_data!['items'] as List).isNotEmpty)
                    Text(_data!['free_mode'] == true ? 'Coming soon' : 'Choose a package',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const SizedBox(height: 10),
                  ...(_data!['items'] as List).map((p) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SectionCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(p['name'], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                              Text('$cur${(p['price'] as num).toStringAsFixed(0)}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary)),
                            ]),
                            const SizedBox(height: 8),
                            Wrap(spacing: 8, runSpacing: 6, children: [
                              if ((p['chat_minutes'] as num) > 0) Tag('${p['chat_minutes']} min chat', icon: Icons.chat_bubble_outline),
                              if ((p['call_minutes'] as num) > 0) Tag('${p['call_minutes']} min video', icon: Icons.videocam_outlined),
                              Tag('${p['validity_days']} days', color: AppColors.muted, icon: Icons.event),
                            ]),
                            if ((p['description'] ?? '').toString().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(p['description'], style: const TextStyle(color: AppColors.muted)),
                            ],
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _data!['purchase_enabled'] == true ? () {} : null,
                              child: Text(_data!['purchase_enabled'] == true ? 'Buy now' : 'Online payment coming soon'),
                            ),
                          ]),
                        ),
                      )),
                  if (_data!['free_mode'] != true && _data!['purchase_enabled'] != true && support.isNotEmpty)
                    Text('To get a package now, call us at $support', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                ]),
    );
  }
}
