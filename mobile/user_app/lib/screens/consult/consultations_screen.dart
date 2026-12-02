import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../actions.dart';
import '../../widgets/login_prompt.dart';
import '../../widgets/page.dart';
import '../booking/book_appointment_screen.dart';
import '../booking/booking_detail_screen.dart';

/// Bottom-tab "Consultations": Chat History, My Bookings and Missed Calls.
class ConsultationsScreen extends StatefulWidget {
  final bool active;
  final int initialTab;

  const ConsultationsScreen({super.key, this.active = true, this.initialTab = 0});

  @override
  State<ConsultationsScreen> createState() => _ConsultationsScreenState();
}

class _ConsultationsScreenState extends State<ConsultationsScreen> {
  late int _tab = widget.initialTab;
  int _filter = 0;
  int _bookingFilter = 0;
  List<Map<String, dynamic>>? _history;
  List<Map<String, dynamic>>? _bookings;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ConsultationsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    if (!context.read<Session>().loggedIn) return;
    try {
      final res = await Future.wait([Api.get('/app/consultations'), Api.get('/app/appointments')]);
      if (!mounted) return;
      setState(() {
        _history = asMapList(res[0]['items']);
        _bookings = asMapList(res[1]['items']);
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<Session>().loggedIn;
    final titles = ['Chat History', 'My Bookings', 'Missed Calls'];
    final subtitles = ['Your past consultations and conversations', 'Manage your upcoming and past consultations', 'Calls you missed from astrologers'];
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          AstroHeader(showBack: false, title: titles[_tab], subtitle: subtitles[_tab], actions: const [WalletAction()]),
          const SizedBox(height: 14),
          SegmentTabs(
            labels: const ['Chat History', 'My Bookings', 'Missed Calls'],
            icons: const [Icons.forum_outlined, Icons.event_note_outlined, Icons.phone_missed_outlined],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 12),
          if (!loggedIn)
            const SizedBox(height: 360, child: GuestPrompt(icon: Icons.forum_outlined, message: 'Login to see your consultations'))
          else if (_error != null && _history == null)
            EmptyView(
                icon: Icons.wifi_off,
                title: 'Could not load',
                subtitle: _error,
                action: SizedBox(width: 160, child: OutlinedButton(onPressed: _load, child: Text(tr('Try again')))))
          else if (_history == null)
            const SkeletonList()
          else
            ..._body(),
        ]),
      ),
    );
  }

  List<Widget> _body() {
    switch (_tab) {
      case 1:
        final all = _bookings!;
        final keys = ['', 'upcoming', 'completed', 'cancelled'];
        int count(String k) => k.isEmpty ? all.length : all.where((b) => b['display_status'] == k || (k == 'cancelled' && b['status'] == 'rejected')).length;
        final list = _bookingFilter == 0
            ? all
            : all.where((b) => b['display_status'] == keys[_bookingFilter] || (keys[_bookingFilter] == 'cancelled' && b['status'] == 'rejected')).toList();
        return [
          SegmentTabs(
            labels: ['All (${count('')})', 'Upcoming (${count('upcoming')})', 'Completed (${count('completed')})', 'Cancelled (${count('cancelled')})'],
            index: _bookingFilter,
            onChanged: (i) => setState(() => _bookingFilter = i),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const EmptyView(icon: Icons.event_busy_outlined, title: 'No bookings yet', subtitle: 'Book an appointment from an astrologer\'s profile.')
          else
            ...list.map((b) => _BookingCard(booking: b, onChanged: _load)),
        ];
      case 2:
        final missed = _history!.where((c) => c['status'] == 'missed' || c['status'] == 'rejected').toList();
        if (missed.isEmpty) {
          return [const EmptyView(icon: Icons.phone_missed_outlined, title: 'No missed calls', subtitle: 'Calls that do not connect will appear here.')];
        }
        return missed.map((c) => _HistoryCard(item: c, missed: true)).toList();
      default:
        final types = ['', 'chat', 'audio', 'video'];
        final list = _history!.where((c) => c['status'] != 'missed' && c['status'] != 'rejected' && (_filter == 0 || c['type'] == types[_filter])).toList();
        return [
          SegmentTabs(
            labels: const ['All', 'Chat', 'Audio', 'Video'],
            icons: const [null, Icons.chat_bubble_outline, Icons.call_outlined, Icons.videocam_outlined],
            index: _filter,
            onChanged: (i) => setState(() => _filter = i),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const EmptyView(icon: Icons.forum_outlined, title: 'No consultations yet', subtitle: 'Chat or call an astrologer to get started.')
          else
            ...list.map((c) => _HistoryCard(item: c)),
        ];
    }
  }
}

const _typeIcon = {'chat': Icons.chat_bubble, 'audio': Icons.call, 'video': Icons.videocam};
final _typeColor = {'chat': AppColors.orange, 'audio': AppColors.green, 'video': AppColors.violet};

class _HistoryCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool missed;

  const _HistoryCard({required this.item, this.missed = false});

  @override
  Widget build(BuildContext context) {
    final peer = asMap(item['peer']);
    final type = item['type']?.toString() ?? 'chat';
    final color = _typeColor[type] ?? AppColors.orange;
    final at = asDate(item['created_at']);
    return AstroCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      onTap: () => push(context, missed ? MissedCallScreen(item: item) : ConsultationDetailScreen(item: item)),
      child: Row(children: [
        Avatar(photo: peer['photo']?.toString(), name: peer['name']?.toString() ?? '', size: 54),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(peer['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(size: 15.5))),
              if (peer['verified'] == true) ...[const SizedBox(width: 4), const VerifiedTick(size: 14)],
            ]),
            const SizedBox(height: 3),
            if (missed)
              Row(children: [
                const Icon(Icons.phone_missed, size: 15, color: AppColors.danger),
                const SizedBox(width: 4),
                Text(tr('Missed Call'), style: const TextStyle(color: AppColors.danger, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ])
            else
              Text(formatDuration(asInt(item['duration_seconds'])), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(dateTimeLabel(at), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withAlpha(22), borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_typeIcon[type], size: 13, color: color),
              const SizedBox(width: 4),
              Text(tr(type[0].toUpperCase() + type.substring(1)), style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (!missed && asDouble(item['amount']) > 0) ...[
            const SizedBox(height: 4),
            Text(formatMoney(asDouble(item['amount'])), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
          ],
        ]),
        if (type == 'audio' || type == 'video')
          IconButton(
            tooltip: tr('Call again'),
            onPressed: () => openCallWith(context, peer, video: type == 'video'),
            icon: Icon(type == 'video' ? Icons.videocam_outlined : Icons.call_outlined, color: color),
          )
        else
          const Icon(Icons.chevron_right, color: AppColors.muted),
      ]),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final VoidCallback onChanged;

  const _BookingCard({required this.booking, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final astro = asMap(b['astrologer']);
    final start = asDate(b['start_at']);
    final end = asDate(b['end_at']);
    final status = b['display_status'].toString();
    final upcoming = status == 'upcoming';
    Future<void> open(Widget w) async {
      await push(context, w);
      onChanged();
    }

    final minsLeft = start == null ? 0 : start.difference(DateTime.now()).inMinutes;
    return AstroCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      onTap: () => open(BookingDetailScreen(id: asInt(b['id']))),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar(photo: astro['photo']?.toString(), name: astro['name']?.toString() ?? '', size: 52),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(astro['name']?.toString() ?? '', style: AppText.display(size: 15))),
                if (astro['verified'] == true) ...[const SizedBox(width: 4), const VerifiedTick(size: 14)],
              ]),
              Text(astro['designation']?.toString() ?? '', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
              const SizedBox(height: 4),
              _line(Icons.calendar_today_outlined, start == null ? '' : DateFormat('EEE, d MMM yyyy').format(start)),
              _line(Icons.schedule, '${timeRange(start, end)} (${b['duration_min']} min)'),
              _line(_typeIcon[b['type']] ?? Icons.videocam, '${typeLabel(b['type'].toString())} ${tr('Consultation')}'),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            StatusPill(status),
            const SizedBox(height: 26),
            Text(formatMoney(asDouble(b['amount'])), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
        ]),
        const SizedBox(height: 10),
        if (upcoming)
          Row(children: [
            Expanded(
              flex: 4,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 38), padding: EdgeInsets.zero),
                onPressed: () => open(BookingDetailScreen(id: asInt(b['id']))),
                icon: const Icon(Icons.call, size: 16),
                label: Text(
                  b['can_join'] == true
                      ? tr('Join Now')
                      : (minsLeft < 120 ? tr('Join (in {m} min)', {'m': minsLeft}) : tr('Join (in {h} hrs)', {'h': (minsLeft / 60).round()})),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 3,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: EdgeInsets.zero),
                onPressed: () => open(BookAppointmentScreen(astrologer: astro, reschedule: b)),
                child: Text(tr('Reschedule'), style: const TextStyle(fontSize: 12.5)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 3,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38), padding: EdgeInsets.zero, foregroundColor: AppColors.danger, side: const BorderSide(color: Color(0xFFF5C2C4))),
                onPressed: () => open(CancelAppointmentScreen(appointment: b)),
                child: Text(tr('Cancel'), style: const TextStyle(fontSize: 12.5)),
              ),
            ),
          ])
        else
          Row(children: [
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(backgroundColor: AppColors.bg, minimumSize: const Size(0, 38)),
                onPressed: () => open(BookingDetailScreen(id: asInt(b['id']))),
                child: Text(tr('View Details'), style: const TextStyle(color: AppColors.ink)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                onPressed: () => open(BookAppointmentScreen(astrologer: astro)),
                icon: const Icon(Icons.event_repeat, size: 16),
                label: Text(tr('Book Again')),
              ),
            ),
          ]),
      ]),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Icon(icon, size: 13, color: AppColors.orange),
          const SizedBox(width: 5),
          Flexible(child: Text(text, style: const TextStyle(fontSize: 12))),
        ]),
      );
}

/// Chat / call summary with the full conversation, "Chat Again" and "View Astrologer Profile".
class ConsultationDetailScreen extends StatefulWidget {
  final Map<String, dynamic> item;

  const ConsultationDetailScreen({super.key, required this.item});

  @override
  State<ConsultationDetailScreen> createState() => _ConsultationDetailScreenState();
}

class _ConsultationDetailScreenState extends State<ConsultationDetailScreen> {
  List<ChatMessage>? _messages;

  @override
  void initState() {
    super.initState();
    final conv = widget.item['conversation_id'];
    if (conv != null) {
      Api.get('/app/conversations/$conv/messages').then((r) {
        if (mounted) setState(() => _messages = asMapList(r['messages']).map(ChatMessage.fromJson).toList());
      }).catchError((_) {
        if (mounted) setState(() => _messages = []);
      });
    } else {
      _messages = [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.item;
    final peer = asMap(c['peer']);
    final at = asDate(c['created_at']);
    final started = asDate(c['started_at']);
    final ended = asDate(c['ended_at']);
    final a = Astrologer.fromJson(peer);
    return Scaffold(
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        AstroHeader(
          bottomPadding: 16,
          child: Row(children: [
            Avatar(photo: peer['photo']?.toString(), name: peer['name']?.toString() ?? '', size: 54),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(peer['name']?.toString() ?? '', style: AppText.display(size: 19, color: Colors.white))),
                  if (peer['verified'] == true) ...[const SizedBox(width: 4), const VerifiedTick(size: 16)],
                ]),
                Text('${tr((c['type'] ?? 'chat').toString()[0].toUpperCase() + (c['type'] ?? 'chat').toString().substring(1))} ${tr('Consultation')}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: AstroCard(
            child: Row(children: [
              _sum(Icons.calendar_today_outlined, 'Date', at == null ? '' : DateFormat('d MMM yyyy').format(at),
                  started != null && ended != null ? timeRange(started, ended) : ''),
              _sum(Icons.schedule, 'Total Duration', formatDuration(asInt(c['duration_seconds'])), ''),
              _sum(Icons.currency_rupee, 'Total Charge', formatMoney(asDouble(c['amount'])),
                  asDouble(c['rate_per_min']) > 0 ? '(${formatMoney(asDouble(c['rate_per_min']))}/min)' : (c['billing_mode'] == 'free' ? tr('Free') : '')),
            ]),
          ),
        ),
        const AstroSection('Conversation', padding: EdgeInsets.fromLTRB(16, 18, 16, 8)),
        if (_messages == null)
          const SkeletonList()
        else if (_messages!.isEmpty)
          Padding(
              padding: const EdgeInsets.all(20),
              child: Text(tr('No messages in this consultation.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)))
        else
          ..._messages!.where((m) => m.sender != 'system').map((m) {
            final mine = m.sender == 'user';
            final isImage = m.body.startsWith('[image]');
            return Align(
              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
                margin: const EdgeInsets.fromLTRB(16, 3, 16, 3),
                padding: isImage ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                  color: mine ? const Color(0xFFFFEEDC) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: mine ? const Color(0xFFF8DDBF) : AppColors.line),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (isImage) NetImage(m.body.substring(7), width: 180, height: 180, radius: 10) else Text(messagePreview(m.body), style: const TextStyle(height: 1.4)),
                  Text(DateFormat('h:mm a').format(m.createdAt), style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                ]),
              ),
            );
          }),
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(children: [
            Expanded(child: GradientButton('Chat Again', icon: Icons.chat_bubble_outline, onPressed: () => openChat(context, a))),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () => openAstrologer(context, a.id),
                icon: const Icon(Icons.person_outline),
                label: Text(tr('View Profile')),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sum(IconData icon, String label, String value, String sub) => Expanded(
        child: Column(children: [
          Icon(icon, color: AppColors.orange, size: 20),
          const SizedBox(height: 4),
          Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
          Text(value, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          if (sub.isNotEmpty) Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
        ]),
      );
}

/// Missed call detail: who called, when, and quick actions to call back / message.
class MissedCallScreen extends StatelessWidget {
  final Map<String, dynamic> item;

  const MissedCallScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final peer = asMap(item['peer']);
    final a = Astrologer.fromJson(peer);
    final at = asDate(item['created_at']);
    final video = item['type'] == 'video';
    return Loader(
      load: () => Api.get('/app/astrologers/${a.id}'),
      builder: (context, d, _) {
        final full = Astrologer.fromJson(d);
        return AstroPage(
          title: full.name,
          subtitle: full.designation,
          content: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: AstroCard(
                color: const Color(0xFFFFF6F6),
                child: Row(children: [
                  const Icon(Icons.phone_missed, color: AppColors.danger, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Missed Call'), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(dateTimeLabel(at), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      Row(children: [
                        Icon(video ? Icons.videocam_outlined : Icons.call_outlined, size: 15, color: AppColors.muted),
                        const SizedBox(width: 4),
                        Text(tr(video ? 'Video Call' : 'Audio Call'), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: NoteBox(kind: 'note', text: 'The call did not connect. You were not charged for this call.'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AstroCard(
                child: Row(children: [
                  _stat('${formatMoney(full.chatRate)}/min', 'Consultation Charges'),
                  _stat('${full.experienceYears}+', 'Years Experience'),
                  _stat('${compactCount(full.totalConsultations)}+', 'Consultations'),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AstroCard(
                color: const Color(0xFFFFF7EC),
                onTap: () => openChat(context, full),
                child: Row(children: [
                  Icon(Icons.chat_bubble_outline, color: AppColors.orange),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Send Message'), style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
                      Text(tr('Start a chat to continue your consultation'), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.muted),
                ]),
              ),
            ),
            if ((full.bio ?? full.shortBio ?? '').isNotEmpty) ...[
              AstroSection('About ${full.name}', trailing: 'View Profile', onTap: () => openAstrologer(context, full.id)),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(full.bio ?? full.shortBio!, style: const TextStyle(height: 1.5, color: AppColors.ink))),
            ],
          ],
          bottom: Row(children: [
            Expanded(child: GradientButton('Call Now', icon: Icons.call, onPressed: () => startCall(context, full))),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () => startCall(context, full, video: true),
                icon: const Icon(Icons.videocam_outlined),
                label: Text(tr('Video Call')),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _stat(String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
        ]),
      );
}
