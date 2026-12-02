import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../../actions.dart';
import '../../widgets/page.dart';
import 'book_appointment_screen.dart';

/// "Booking Details": appointment info, join button (5 min before start), reschedule / cancel.
class BookingDetailScreen extends StatefulWidget {
  final int id;
  final bool justBooked;
  final bool rescheduled;

  const BookingDetailScreen({super.key, required this.id, this.justBooked = false, this.rescheduled = false});

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  Map<String, dynamic>? _a;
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
      final r = asMap(await Api.get('/app/appointments/${widget.id}'));
      if (mounted) setState(() => _a = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_a == null) {
        setState(() => _error = e.message);
      } else {
        showSnack(context, e.message, error: true);
      }
    }
  }

  void _join() {
    final a = _a!;
    final astro = asMap(a['astrologer']);
    final model = Astrologer.fromJson(astro);
    if (a['type'] == 'chat') {
      openChat(context, model);
    } else {
      startCall(context, model, video: a['type'] == 'video');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    if (a == null) {
      return Scaffold(body: Column(children: [const AstroHeader(), Expanded(child: LoadingOrError(error: _error, onRetry: _retry))]));
    }
    final astro = asMap(a['astrologer']);
    final start = asDate(a['start_at']);
    final end = asDate(a['end_at']);
    final status = a['display_status'].toString();
    final upcoming = status == 'upcoming';

    return AstroPage(
      title: 'Booking Details',
      subtitle: 'View complete details of your consultation',
      onRefresh: _load,
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: AstroSummary(astro: astro, rateLabel: '${formatMoney(asDouble(a['rate']))}/min', rateSub: typeLabel(a['type'].toString())),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AstroCard(
            color: upcoming ? const Color(0xFFF2FBF5) : Colors.white,
            child: Row(children: [
              Icon(upcoming ? Icons.event_available : Icons.event_note, color: StatusPill.colorOf(status), size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    tr(widget.justBooked
                        ? 'Appointment Booked!'
                        : widget.rescheduled
                            ? 'Appointment Rescheduled'
                            : (upcoming ? 'Upcoming Booking' : 'Consultation ${status[0].toUpperCase()}${status.substring(1)}')),
                    style: TextStyle(fontWeight: FontWeight.w700, color: StatusPill.colorOf(status), fontSize: 15),
                  ),
                  Text(tr(upcoming ? 'Your consultation is confirmed.' : (a['cancel_reason'] ?? 'This consultation is closed.').toString()),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                ]),
              ),
              StatusPill(upcoming ? 'confirmed' : status),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AstroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.event_note, color: AppColors.orange),
                const SizedBox(width: 8),
                Text(tr('Appointment Information'), style: AppText.display(size: 16)),
              ]),
              const SizedBox(height: 6),
              KeyValueRow(label: 'Booking ID', value: a['code'].toString()),
              KeyValueRow(label: 'Date', value: longDate(start)),
              KeyValueRow(label: 'Time', value: timeRange(start, end)),
              const KeyValueRow(label: 'Timezone', value: 'IST (GMT +5:30)'),
              KeyValueRow(label: 'Consultation Type', value: '${typeLabel(a['type'].toString())} ${tr('Consultation')}'),
              KeyValueRow(label: 'Estimated Amount', value: '${formatMoney(asDouble(a['amount']))} (${a['duration_min']} min × ${formatMoney(asDouble(a['rate']))}/min)'),
            ]),
          ),
        ),
        if (upcoming) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(consultTypes[a['type']]?[1] as IconData? ?? Icons.videocam, color: AppColors.info),
                  const SizedBox(width: 8),
                  Text(tr('Meeting Information'), style: AppText.display(size: 16)),
                ]),
                const SizedBox(height: 4),
                Text(tr('You can join 5 minutes before the scheduled time.'), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 12),
                GradientButton(
                  a['can_join'] == true ? 'Join ${typeLabel(a['type'].toString())}' : 'Join (opens 5 min before)',
                  icon: consultTypes[a['type']]?[1] as IconData?,
                  onPressed: a['can_join'] == true ? _join : null,
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AstroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Actions'), style: AppText.display(size: 16)),
                const SizedBox(height: 10),
                Row(children: [
                  _action(Icons.edit_calendar_outlined, 'Reschedule', AppColors.orange, () async {
                    await push(context, BookAppointmentScreen(astrologer: astro, reschedule: a));
                    _load();
                  }),
                  _action(Icons.cancel_outlined, 'Cancel', AppColors.danger, () async {
                    final done = await push<bool>(context, CancelAppointmentScreen(appointment: a));
                    if (done == true) _load();
                  }),
                  _action(Icons.chat_bubble_outline, 'Message', AppColors.info, () => openChat(context, Astrologer.fromJson(astro))),
                ]),
              ]),
            ),
          ),
        ],
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: NoteBox(title: 'Important Information', bullets: [
            'Please be online 5 minutes before the scheduled time.',
            'You will receive a notification when the consultation starts.',
            'Charges will be deducted only for the actual call duration.',
            'You can reschedule or cancel before the start time.',
          ]),
        ),
      ],
    );
  }

  Widget _action(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
            child: Column(children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(tr(label), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

/// "Cancel Appointment": reason + optional note → "Appointment Cancelled".
class CancelAppointmentScreen extends StatefulWidget {
  final Map<String, dynamic> appointment;

  const CancelAppointmentScreen({super.key, required this.appointment});

  @override
  State<CancelAppointmentScreen> createState() => _CancelAppointmentScreenState();
}

class _CancelAppointmentScreenState extends State<CancelAppointmentScreen> {
  static const _reasons = [
    'Change in my schedule',
    'Need to reschedule to a different date',
    'Found a more suitable time slot',
    'Personal reasons',
    'Technical issues',
    'Other (Please specify)',
  ];
  String _reason = _reasons.first;
  final _note = TextEditingController();
  bool _busy = false;
  Map<String, dynamic>? _done;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    setState(() => _busy = true);
    try {
      final r = await Api.post('/app/appointments/${widget.appointment['id']}/cancel', {'reason': _reason, 'note': _note.text.trim()});
      if (mounted) setState(() => _done = asMap(r));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _done ?? widget.appointment;
    final astro = asMap(a['astrologer']);
    final start = asDate(a['start_at']);
    final end = asDate(a['end_at']);
    final details = AstroCard(
      color: _done != null ? const Color(0xFFFFF6F6) : Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr(_done != null ? 'Cancelled Appointment' : 'Appointment Details'), style: AppText.display(size: 16))),
          if (_done != null) const StatusPill('cancelled'),
        ]),
        KeyValueRow(icon: Icons.calendar_today_outlined, label: 'Date', value: longDate(start)),
        KeyValueRow(icon: Icons.schedule, label: 'Time', value: '${timeRange(start, end)} (${a['duration_min']} min)'),
        KeyValueRow(icon: Icons.videocam_outlined, label: 'Consultation Type', value: '${typeLabel(a['type'].toString())} ${tr('Consultation')}'),
        KeyValueRow(icon: Icons.currency_rupee, label: 'Estimated Amount', value: formatMoney(asDouble(a['amount']))),
      ]),
    );

    if (_done != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.pop(context, true);
        },
        child: AstroPage(
          title: 'Cancel Appointment',
          content: [
            const SizedBox(height: 24),
            const ResultHero(success: false, icon: Icons.event_busy, title: 'Appointment Cancelled', message: 'Your appointment has been cancelled successfully.'),
            Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: details),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: NoteBox(title: 'What happens next?', bullets: [
                'You will receive a cancellation confirmation in the app.',
                'No charges are applied as the appointment was cancelled before the start time.',
                'You can book a new appointment anytime.',
              ]),
            ),
          ],
          bottom: Column(mainAxisSize: MainAxisSize.min, children: [
            GradientButton('Book New Appointment', icon: Icons.event_available, onPressed: () {
              Navigator.pop(context, true);
              push(context, BookAppointmentScreen(astrologer: astro));
            }),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('View My Appointments'))),
          ]),
        ),
      );
    }

    return AstroPage(
      title: 'Cancel Appointment',
      subtitle: 'Please select a reason for cancelling your appointment.',
      content: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: AstroSummary(astro: astro, rateLabel: '${formatMoney(asDouble(a['rate']))}/min', rateSub: typeLabel(a['type'].toString()))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: details),
        const AstroSection('Select Reason for Cancellation'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AstroCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v ?? _reason),
              child: Column(children: [
                for (final r in _reasons) RadioListTile<String>(dense: true, value: r, title: Text(tr(r), style: const TextStyle(fontSize: 13.5))),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _note,
            maxLength: 200,
            maxLines: 3,
            decoration: InputDecoration(labelText: tr('Additional Note (Optional)'), hintText: tr('Tell us more about your cancellation…'), alignLabelWithHint: true),
          ),
        ),
      ],
      bottom: Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(tr('Keep Appointment')))),
        const SizedBox(width: 10),
        Expanded(child: GradientButton('Cancel Appointment', busy: _busy, onPressed: _cancel)),
      ]),
    );
  }
}
