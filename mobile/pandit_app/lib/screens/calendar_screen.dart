import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets.dart';

/// "Appointment Calendar": month grid with booking dots + the selected day's appointments.
class CalendarScreen extends StatefulWidget {
  final bool embedded;

  const CalendarScreen({super.key, this.embedded = false});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _day = DateUtils.dateOnly(DateTime.now());
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/app/pandit/appointments', query: {'month': DateFormat('yyyy-MM').format(_month)});
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_items == null) {
        setState(() => _error = e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    }
  }

  Future<void> _update(Map<String, dynamic> a, String status) async {
    try {
      await Api.post('/app/pandit/appointments/${a['id']}', {'status': status});
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _shift(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      _items = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? [];
    final byDay = <String, int>{};
    for (final a in items) {
      if (a['status'] == 'cancelled' || a['status'] == 'rejected') continue;
      byDay[a['date'].toString()] = (byDay[a['date'].toString()] ?? 0) + 1;
    }
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = first.weekday % 7; // Sunday first
    final dayItems = items.where((a) => a['date'] == DateFormat('yyyy-MM-dd').format(_day)).toList();

    return PanditPage(
      title: 'Appointment',
      titleAccent: 'Calendar',
      showBack: !widget.embedded,
      onRefresh: _load,
      content: [
        AstroCard(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text(DateFormat('MMMM yyyy').format(_month), textAlign: TextAlign.center, style: AppText.display(size: 17))),
              IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
            ]),
            Row(children: [
              for (final d in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                Expanded(child: Text(d, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12)))
            ]),
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (var d = 1; d <= daysInMonth; d++)
                  Builder(builder: (_) {
                    final date = DateTime(_month.year, _month.month, d);
                    final on = DateUtils.isSameDay(date, _day);
                    final count = byDay[DateFormat('yyyy-MM-dd').format(date)] ?? 0;
                    return GestureDetector(
                      onTap: () => setState(() => _day = date),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: on ? AppColors.orange : (DateUtils.isSameDay(date, DateTime.now()) ? AppColors.soft : null),
                          shape: BoxShape.circle,
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('$d', style: TextStyle(fontWeight: FontWeight.w600, color: on ? Colors.white : AppColors.ink)),
                          if (count > 0) Icon(Icons.circle, size: 5, color: on ? Colors.white : AppColors.orange),
                        ]),
                      ),
                    );
                  }),
              ],
            ),
          ]),
        ),
        AstroSection(DateFormat('EEEE, d MMMM').format(_day)),
        if (_items == null)
          LoadingOrError(error: _error, onRetry: _retry)
        else if (dayItems.isEmpty)
          const EmptyView(icon: Icons.event_available_outlined, title: 'No appointments on this day')
        else
          for (final a in dayItems)
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10)),
                    child: Text(timeRange(asDate(a['start_at']), asDate(a['end_at'])).split(' – ').first,
                        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.orangeDark)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(asMap(a['user'])['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${tr(a['type'] == 'chat' ? 'Chat' : (a['type'] == 'audio' ? 'Audio Call' : 'Video Call'))} • ${a['duration_min']} min',
                          style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  StatusPill(a['display_status'].toString()),
                ]),
                if ((a['note'] ?? '').toString().isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text(a['note'].toString(), style: const TextStyle(fontSize: 12.5))),
                if (a['display_status'] == 'upcoming') ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        style:
                            OutlinedButton.styleFrom(minimumSize: const Size(0, 38), foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
                        onPressed: () => _update(a, 'rejected'),
                        child: Text(tr('Decline')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(minimumSize: const Size(0, 38)),
                        onPressed: () => _update(a, 'completed'),
                        child: Text(tr('Mark Completed')),
                      ),
                    ),
                  ]),
                ],
              ]),
            ),
      ],
    );
  }
}
