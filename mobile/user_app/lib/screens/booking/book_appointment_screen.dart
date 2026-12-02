import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../actions.dart';
import '../../widgets/page.dart';
import 'booking_detail_screen.dart';

const consultTypes = {
  'chat': ['Chat', Icons.chat_bubble_outline, Color(0xFFE5484D)],
  'audio': ['Audio Call', Icons.call_outlined, Color(0xFF1F9D55)],
  'video': ['Video Call', Icons.videocam_outlined, Color(0xFF7C5CFC)],
};

String typeLabel(String t) => tr(consultTypes[t]?[0] as String? ?? t);

double rateFor(Map<String, dynamic> astro, String type) => switch (type) {
      'chat' => asDouble(astro['chat_rate']),
      'audio' => asDouble(astro['audio_rate']) > 0 ? asDouble(astro['audio_rate']) : asDouble(astro['chat_rate']),
      _ => asDouble(astro['call_rate']),
    };

/// Astrologer summary row used across booking screens (photo, name ✓, designation, rating, rate).
class AstroSummary extends StatelessWidget {
  final Map<String, dynamic> astro;
  final String? rateLabel;
  final String? rateSub;

  const AstroSummary({super.key, required this.astro, this.rateLabel, this.rateSub});

  @override
  Widget build(BuildContext context) {
    return AstroCard(
      child: Row(children: [
        Avatar(photo: astro['photo']?.toString(), name: astro['name']?.toString() ?? '', size: 60),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(astro['name']?.toString() ?? '', style: AppText.display(size: 17))),
              if (astro['verified'] == true) ...[const SizedBox(width: 4), const VerifiedTick(size: 16)],
            ]),
            Text(astro['designation']?.toString() ?? '', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            Row(children: [
              const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 16),
              Text(' ${asDouble(astro['rating']).toStringAsFixed(1)} ', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text('(${compactCount(asInt(astro['rating_count']))} ${tr('reviews')})', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ]),
        ),
        if (rateLabel != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
            child: Column(children: [
              Text(rateLabel!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              if (rateSub != null) Text(rateSub!, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
            ]),
          ),
      ]),
    );
  }
}

/// Book an appointment: consultation type, date and time slot → Confirm.
class BookAppointmentScreen extends StatefulWidget {
  final Map<String, dynamic> astrologer;

  /// When set, the screen reschedules this appointment instead of booking a new one.
  final Map<String, dynamic>? reschedule;

  const BookAppointmentScreen({super.key, required this.astrologer, this.reschedule});

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  late String _type = widget.reschedule?['type']?.toString() ?? 'video';
  late DateTime _weekStart = DateUtils.dateOnly(DateTime.now());
  late DateTime _date = DateUtils.dateOnly(DateTime.now());
  List<Map<String, dynamic>>? _slots;
  String? _time;

  bool get _isReschedule => widget.reschedule != null;
  Map<String, dynamic> get _a => widget.astrologer;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    setState(() {
      _slots = null;
      _time = null;
    });
    try {
      final r = await Api.get('/app/astrologers/${_a['id']}/slots', query: {'date': DateFormat('yyyy-MM-dd').format(_date)});
      if (mounted) setState(() => _slots = asMapList(r['slots']));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _slots = []);
        showSnack(context, e.message, error: true);
      }
    }
  }

  void _next() {
    if (_time == null) {
      showSnack(context, tr('Please select a time slot'), error: true);
      return;
    }
    push(context, ConfirmAppointmentScreen(astrologer: _a, type: _type, date: _date, time: _time!, reschedule: widget.reschedule));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reschedule;
    return AstroPage(
      title: _isReschedule ? 'Reschedule Appointment' : 'Book an Appointment',
      subtitle: _isReschedule ? 'Choose a new date and time for your consultation' : 'Schedule a consultation at your preferred date and time.',
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: AstroSummary(astro: _a, rateLabel: '${formatMoney(rateFor(_a, _type))}/min', rateSub: typeLabel(_type)),
        ),
        if (r != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.event_note, color: AppColors.orange),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr('Current Appointment'), style: AppText.display(size: 16))),
                  const StatusPill('upcoming'),
                ]),
                const SizedBox(height: 6),
                KeyValueRow(icon: Icons.calendar_today_outlined, label: 'Date', value: longDate(asDate(r['start_at']))),
                KeyValueRow(icon: Icons.schedule, label: 'Time', value: timeRange(asDate(r['start_at']), asDate(r['end_at']))),
                KeyValueRow(
                    icon: consultTypes[r['type']]?[1] as IconData? ?? Icons.videocam, label: 'Type', value: '${typeLabel(r['type'].toString())} ${tr('Consultation')}'),
              ]),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: NoteBox(kind: 'note', text: 'You can reschedule before the start time. Your new slot will be confirmed subject to the astrologer\'s availability.'),
          ),
        ] else ...[
          const AstroSection('Select Consultation Type', padding: EdgeInsets.fromLTRB(16, 18, 16, 10)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              for (final e in consultTypes.entries)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _type = e.key),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: _type == e.key ? const Color(0xFFF4F0FF) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _type == e.key ? AppColors.violet : AppColors.line, width: _type == e.key ? 1.6 : 1),
                      ),
                      child: Column(children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(color: (e.value[2] as Color).withAlpha(26), shape: BoxShape.circle),
                          child: Icon(e.value[1] as IconData, color: e.value[2] as Color, size: 20),
                        ),
                        const SizedBox(height: 6),
                        Text(tr(e.value[0] as String), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text('${formatMoney(rateFor(_a, e.key))}/min', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
          child: Row(children: [
            Expanded(child: Text(tr(_isReschedule ? 'Select New Date' : 'Select Date'), style: AppText.display(size: 17))),
            Text(DateFormat('MMMM yyyy').format(_weekStart), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            IconButton(
              onPressed: _weekStart.isAfter(DateTime.now()) ? () => setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7))) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(onPressed: () => setState(() => _weekStart = _weekStart.add(const Duration(days: 7))), icon: const Icon(Icons.chevron_right)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: DateStrip(
              start: _weekStart,
              selected: _date,
              onChanged: (d) {
                setState(() => _date = d);
                _loadSlots();
              }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Row(children: [
            Expanded(child: Text(tr(_isReschedule ? 'Select New Time' : 'Select Time'), style: AppText.display(size: 17))),
            const Icon(Icons.public, size: 15, color: AppColors.muted),
            const Text(' IST (GMT +5:30)', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _slots == null ? const SkeletonList() : TimeSlotGrid(slots: _slots!, selected: _time, onChanged: (t) => setState(() => _time = t)),
        ),
      ],
      bottom: GradientButton(_isReschedule ? 'Reschedule Appointment' : 'Continue', icon: Icons.event_available, onPressed: _next),
    );
  }
}

/// "Confirm Appointment" / "Confirm Rescheduled Appointment".
class ConfirmAppointmentScreen extends StatefulWidget {
  final Map<String, dynamic> astrologer;
  final String type;
  final DateTime date;
  final String time;
  final Map<String, dynamic>? reschedule;

  const ConfirmAppointmentScreen({super.key, required this.astrologer, required this.type, required this.date, required this.time, this.reschedule});

  @override
  State<ConfirmAppointmentScreen> createState() => _ConfirmAppointmentScreenState();
}

class _ConfirmAppointmentScreenState extends State<ConfirmAppointmentScreen> {
  static const _duration = 30;
  bool _busy = false;

  DateTime get _start {
    final p = widget.time.split(':');
    return DateTime(widget.date.year, widget.date.month, widget.date.day, int.parse(p[0]), int.parse(p[1]));
  }

  Future<void> _confirm() async {
    setState(() => _busy = true);
    try {
      final body = {'date': DateFormat('yyyy-MM-dd').format(widget.date), 'time': widget.time};
      final r = widget.reschedule != null
          ? await Api.post('/app/appointments/${widget.reschedule!['id']}/reschedule', body)
          : await Api.post('/app/appointments', {...body, 'astrologer_id': widget.astrologer['id'], 'type': widget.type, 'duration': _duration});
      if (!mounted) return;
      final appt = asMap(r);
      Navigator.of(context).popUntil((route) => route.isFirst || route.settings.name == 'booking-detail');
      push(context, BookingDetailScreen(id: asInt(appt['id']), justBooked: widget.reschedule == null, rescheduled: widget.reschedule != null));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rate = rateFor(widget.astrologer, widget.type);
    final end = _start.add(const Duration(minutes: _duration));
    final old = widget.reschedule;
    return AstroPage(
      title: old == null ? 'Confirm Appointment' : 'Confirm Rescheduled Appointment',
      subtitle: 'Please review your appointment details before confirming.',
      content: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: AstroSummary(astro: widget.astrologer, rateLabel: '${formatMoney(rate)}/min', rateSub: typeLabel(widget.type))),
        if (old != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              color: const Color(0xFFFFF8F8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(tr('Old Appointment (will be updated)'), style: const TextStyle(fontWeight: FontWeight.w700))),
                  const StatusPill('rescheduled', label: 'Reschedule'),
                ]),
                KeyValueRow(icon: Icons.calendar_today_outlined, label: 'Date', value: longDate(asDate(old['start_at']))),
                KeyValueRow(icon: Icons.schedule, label: 'Time', value: timeRange(asDate(old['start_at']), asDate(old['end_at']))),
              ]),
            ),
          ),
          const Icon(Icons.arrow_downward, color: AppColors.muted),
        ],
        Padding(
          padding: EdgeInsets.fromLTRB(16, old == null ? 12 : 0, 16, 0),
          child: AstroCard(
            color: old == null ? Colors.white : const Color(0xFFF3FBF6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(tr(old == null ? 'Consultation Details' : 'New Appointment'), style: AppText.display(size: 16))),
                if (old != null) const StatusPill('confirmed', label: 'New Schedule'),
                if (old == null) TextButton.icon(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.edit, size: 15), label: Text(tr('Edit'))),
              ]),
              KeyValueRow(icon: consultTypes[widget.type]?[1] as IconData?, label: 'Consultation Type', value: '${typeLabel(widget.type)}  •  ${formatMoney(rate)}/min'),
              KeyValueRow(icon: Icons.calendar_today_outlined, label: 'Date', value: longDate(_start)),
              KeyValueRow(icon: Icons.schedule, label: 'Time', value: '${timeRange(_start, end)} ($_duration ${tr('minutes')})'),
              const KeyValueRow(icon: Icons.public, label: 'Timezone', value: 'IST (GMT +5:30)'),
            ]),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: NoteBox(title: 'How it works?', bullets: [
            'You will receive a notification at the scheduled time.',
            'You can join the call directly from the app.',
            'Charges will be calculated per minute as per your consultation type.',
            'You can reschedule or cancel anytime before the scheduled time.',
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AstroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Estimated Cost'), style: AppText.display(size: 16)),
              const SizedBox(height: 10),
              Row(children: [
                _cost('Duration', '$_duration ${tr('minutes')}'),
                _cost('Rate', '${formatMoney(rate)}/min'),
                _cost('Estimated Amount', formatMoney(rate * _duration), big: true),
              ]),
            ]),
          ),
        ),
      ],
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        GradientButton(old == null ? 'Book Appointment' : 'Confirm Reschedule', icon: Icons.event_available, busy: _busy, onPressed: _confirm),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.lock_outline, size: 14, color: AppColors.muted),
          const SizedBox(width: 4),
          Text(tr('Your appointment is safe and secure.'), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ]),
    );
  }

  Widget _cost(String label, String value, {bool big = false}) => Expanded(
        child: Column(children: [
          Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
          const SizedBox(height: 3),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: big ? 19 : 14)),
        ]),
      );
}
