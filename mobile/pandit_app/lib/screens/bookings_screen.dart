import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const _statusColor = {'pending': Colors.orange, 'confirmed': Color(0xFF1E88E5), 'completed': AppColors.green, 'cancelled': AppColors.danger};

/// Pooja bookings assigned to this pandit.
class PanditBookingsScreen extends StatefulWidget {
  final bool active;

  const PanditBookingsScreen({super.key, this.active = true});

  @override
  State<PanditBookingsScreen> createState() => _PanditBookingsScreenState();
}

class _PanditBookingsScreenState extends State<PanditBookingsScreen> {
  String _status = '';
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PanditBookingsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/pandit/bookings', query: {'status': _status}));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _update(Map<String, dynamic> b, String status) async {
    try {
      await Api.post('/app/pandit/bookings/${b['id']}', {'status': status});
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const filters = {'': 'All', 'pending': 'New', 'confirmed': 'Confirmed', 'completed': 'Completed'};
    return Scaffold(
      appBar: AppBar(title: Text(tr('Pooja Bookings'))),
      body: Column(children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: filters.entries
                .map((e) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                          label: Text(tr(e.value)),
                          selected: _status == e.key,
                          onSelected: (_) {
                            setState(() => _status = e.key);
                            _load();
                          }),
                    ))
                .toList(),
          ),
        ),
        Expanded(
          child: AsyncBody(
            loading: _items == null,
            error: _items == null ? _error : null,
            onRetry: _load,
            builder: () => RefreshIndicator(
              onRefresh: _load,
              child: _items!.isEmpty
                  ? ListView(children: [SizedBox(height: 380, child: EmptyView(icon: Icons.event_available, title: tr('No bookings here')))])
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final b = _items![i];
                        final date = DateTime.tryParse(b['booking_date']?.toString() ?? '');
                        final status = b['status']?.toString() ?? '';
                        return SectionCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(b['pooja_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                              Tag(status, color: _statusColor[status] ?? AppColors.muted),
                            ]),
                            const SizedBox(height: 6),
                            Text('🗓  ${date == null ? '' : DateFormat('EEE, d MMM yyyy').format(date)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('🙏  ${b['devotee_name']}${(b['gotra'] ?? '').toString().isNotEmpty ? '  •  Gotra: ${b['gotra']}' : ''}'),
                            Text('📞  ${b['phone']}'),
                            if ((b['notes'] ?? '').toString().isNotEmpty) Text('📝  ${b['notes']}', style: const TextStyle(color: AppColors.muted)),
                            Text('💰  ${formatMoney(asDouble(b['amount']))} • ${b['payment_status']}', style: const TextStyle(color: AppColors.muted)),
                            if (status == 'pending' || status == 'confirmed') ...[
                              const SizedBox(height: 10),
                              Row(children: [
                                if (status == 'pending') Expanded(child: ElevatedButton(onPressed: () => _update(b, 'confirmed'), child: Text(tr('Confirm')))),
                                if (status == 'confirmed')
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.green),
                                      onPressed: () => _update(b, 'completed'),
                                      child: Text(tr('Mark completed')),
                                    ),
                                  ),
                                const SizedBox(width: 10),
                                Expanded(child: OutlinedButton(onPressed: () => _update(b, 'cancelled'), child: Text(tr('Cancel')))),
                              ]),
                            ],
                          ]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}
