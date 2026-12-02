import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../widgets.dart';
import 'availability_screen.dart';
import 'bookings_screen.dart';
import 'community_screen.dart';
import 'earnings_screens.dart';
import 'reviews_screen.dart';

/// "Profile Settings": account card + every setting of the astrologer.
class PanditProfileScreen extends StatelessWidget {
  const PanditProfileScreen({super.key});

  Future<void> _photo(BuildContext context) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 900, imageQuality: 85);
    if (x == null || !context.mounted) return;
    try {
      final r = asMap(await Api.upload('/app/avatar', files: {'photo': x.path}));
      if (context.mounted) context.read<Session>().updateAccount(r);
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final a = session.account;
    void go(Widget w) => push(context, w);
    Widget group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AstroSection(title, padding: const EdgeInsets.fromLTRB(16, 18, 16, 8)),
          AstroCard(margin: const EdgeInsets.symmetric(horizontal: 16), padding: EdgeInsets.zero, child: Column(children: rows)),
        ]);

    return RefreshIndicator(
      onRefresh: session.refreshMe,
      child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        const AstroHeader(showBack: false, title: 'Profile', titleAccent: 'Settings', compact: true),
        AstroCard(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(children: [
            GestureDetector(
              onTap: () => _photo(context),
              child: Stack(children: [
                Avatar(photo: a['photo']?.toString(), name: session.name, size: 70),
                Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(radius: 11, backgroundColor: AppColors.orange, child: const Icon(Icons.camera_alt, size: 12, color: Colors.white))),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(session.name, style: AppText.display(size: 19))),
                  const SizedBox(width: 4),
                  if (a['verified'] == true) const VerifiedTick(size: 17),
                ]),
                Text(a['designation']?.toString() ?? '', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                Text('${a['email'] ?? ''}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                Row(children: [
                  Icon(Icons.star_rounded, color: AppColors.gold, size: 16),
                  Text(' ${a['rating'] ?? 0} • ${tr('{n} consultations', {'n': a['total_consultations'] ?? 0})}', style: const TextStyle(fontSize: 12)),
                ]),
              ]),
            ),
          ]),
        ),
        group('Professional', [
          MenuRow(
              icon: Icons.badge_outlined,
              title: 'Personal & Professional Details',
              subtitle: 'About, specializations, languages, city',
              onTap: () => go(const EditProfessionalScreen())),
          MenuRow(
              icon: Icons.currency_rupee,
              color: AppColors.green,
              title: 'Consultation Charges',
              subtitle: 'Chat, audio and video rates per minute',
              onTap: () => go(const EditProfessionalScreen(ratesOnly: true))),
          MenuRow(icon: Icons.schedule, color: AppColors.info, title: 'Availability & Working Hours', onTap: () => go(const AvailabilityScreen())),
          MenuRow(icon: Icons.star_border_rounded, color: AppColors.gold, title: 'Ratings & Reviews', onTap: () => go(const ReviewsScreen())),
        ]),
        group('Payments', [
          MenuRow(icon: Icons.account_balance_wallet_outlined, color: AppColors.green, title: 'Earnings', onTap: () => go(const EarningsScreen())),
          MenuRow(icon: Icons.account_balance, color: AppColors.violet, title: 'Bank Details & Withdrawals', onTap: () => go(const WithdrawScreen())),
          MenuRow(icon: Icons.percent, color: AppColors.orange, title: 'Commission & Payout Details', onTap: () => go(const PayoutDetailsScreen())),
        ]),
        group('Community & Seva', [
          MenuRow(icon: Icons.event_note_outlined, title: 'Pooja Bookings', onTap: () => go(const PanditBookingsScreen())),
          MenuRow(icon: Icons.people_alt_outlined, color: AppColors.info, title: 'My Followers', onTap: () => go(const MyFollowersScreen())),
          MenuRow(
              icon: Icons.groups_outlined,
              color: AppColors.goldDeep,
              title: 'My Community',
              subtitle: 'Post updates, pin posts, moderate comments',
              onTap: () => go(const MyCommunityScreen())),
        ]),
        group('Settings & Support', [
          MenuRow(icon: Icons.notifications_none, color: AppColors.info, title: 'Notifications & Support', onTap: () => go(const NotificationsSupportScreen())),
          MenuRow(
              icon: Icons.tune,
              color: AppColors.violet,
              title: 'Notification Preferences',
              subtitle: 'Email, WhatsApp and push',
              onTap: () => go(const NotificationPrefsScreen())),
          MenuRow(
              icon: Icons.translate,
              color: AppColors.violet,
              title: 'Language',
              trailing: Text(I18n.instance.nativeName, style: const TextStyle(color: AppColors.muted)),
              onTap: () => showLanguagePicker(context)),
          MenuRow(
              icon: Icons.block,
              color: AppColors.danger,
              title: 'Blocked users',
              subtitle: 'Users you blocked in chats or live',
              onTap: () => go(const BlockedAccountsScreen())),
          MenuRow(icon: Icons.lock_outline, color: AppColors.muted, title: 'Change Password', onTap: () => go(const ChangePasswordScreen())),
          MenuRow(
              icon: Icons.devices_outlined,
              color: AppColors.info,
              title: 'Devices & Sessions',
              subtitle: 'See where you are logged in',
              onTap: () => go(const SessionsScreen())),
          MenuRow(icon: Icons.logout, color: AppColors.danger, title: 'Logout', onTap: () => session.logout()),
          MenuRow(
            icon: Icons.delete_outline,
            color: AppColors.danger,
            title: 'Delete Account',
            subtitle: 'Permanently delete your astrologer account',
            onTap: () => confirmDeleteAccount(context,
                message: 'Your astrologer profile, reviews, chats and earnings history will be permanently deleted. Withdraw any balance first. This cannot be undone.'),
          ),
        ]),
      ]),
    );
  }
}

/// Edit about, specializations, languages, city and per-minute rates.
class EditProfessionalScreen extends StatefulWidget {
  final bool ratesOnly;

  const EditProfessionalScreen({super.key, this.ratesOnly = false});

  @override
  State<EditProfessionalScreen> createState() => _EditProfessionalScreenState();
}

class _EditProfessionalScreenState extends State<EditProfessionalScreen> {
  late final Map<String, dynamic> _a = context.read<Session>().account;
  late final _short = TextEditingController(text: _a['short_bio']?.toString());
  late final _bio = TextEditingController(text: _a['bio']?.toString());
  late final _city = TextEditingController(text: _a['city']?.toString());
  late final _phone = TextEditingController(text: _a['phone']?.toString());
  late final _chat = TextEditingController(text: '${_a['chat_rate'] ?? 0}');
  late final _audio = TextEditingController(text: '${_a['audio_rate'] ?? 0}');
  late final _video = TextEditingController(text: '${_a['call_rate'] ?? 0}');
  late Set<String> _skills = asStrings(_a['skills']).toSet();
  late Set<String> _langs = asStrings(_a['languages']).toSet();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_short, _bio, _city, _phone, _chat, _audio, _video]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/pandit/profile', {
        'chat_rate': double.tryParse(_chat.text) ?? 0,
        'audio_rate': double.tryParse(_audio.text) ?? 0,
        'call_rate': double.tryParse(_video.text) ?? 0,
        if (!widget.ratesOnly) ...{
          'short_bio': _short.text.trim(),
          'bio': _bio.text.trim(),
          'city': _city.text.trim(),
          'phone': _phone.text.trim(),
          'skills': _skills.toList(),
          'languages': _langs.toList(),
        },
      }));
      if (!mounted) return;
      context.read<Session>().updateAccount(r);
      showSnack(context, tr('Profile updated'));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = context.read<Session>().config;
    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 6), child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w700)));
    return PanditPage(
      title: widget.ratesOnly ? 'Consultation' : 'Professional',
      titleAccent: widget.ratesOnly ? 'Charges' : 'Details',
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            label('Consultation Charges (₹ / min)'),
            Row(children: [
              Expanded(child: TextField(controller: _chat, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Chat')))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _audio, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Audio')))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _video, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Video')))),
            ]),
            const SizedBox(height: 10),
            NoteBox(bullets: [
              tr('Users pay this amount per started minute from their wallet; it is deducted when the chat or call ends.'),
              tr('A chat ends by itself when the user\'s wallet balance runs out.'),
              tr('You receive your share after the platform commission (see Commission & Payout Details).'),
              if (cfg.freeMode) tr('The app is in free launch mode right now, so users are not charged yet.'),
            ]),
            if (!widget.ratesOnly) ...[
              label('Headline'),
              TextField(controller: _short, maxLength: 255, decoration: InputDecoration(hintText: tr('e.g. Vedic astrologer for career & marriage'))),
              label('About Me'),
              TextField(controller: _bio, maxLines: 5),
              label('Specializations'),
              ChipPicker(options: cfg.skills, selected: _skills, onChanged: (v) => setState(() => _skills = v)),
              label('Languages'),
              ChipPicker(options: cfg.languages, selected: _langs, onChanged: (v) => setState(() => _langs = v)),
              label('City'),
              TextField(controller: _city),
              label('Mobile (for OTP login)'),
              TextField(controller: _phone, keyboardType: TextInputType.phone),
            ],
          ]),
        ),
      ],
      bottom: GradientButton('Save Changes', busy: _busy, onPressed: _save),
    );
  }
}

/// "Notifications & Support": notifications list + raise a ticket.
class NotificationsSupportScreen extends StatefulWidget {
  const NotificationsSupportScreen({super.key});

  @override
  State<NotificationsSupportScreen> createState() => _NotificationsSupportScreenState();
}

class _NotificationsSupportScreenState extends State<NotificationsSupportScreen> {
  int _tab = 0;
  List<Map<String, dynamic>>? _notes;
  List<Map<String, dynamic>>? _tickets;
  final _subject = TextEditingController();
  final _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Api.get('/app/notifications'), Api.get('/app/support')]);
      if (mounted) {
        setState(() {
          _notes = asMapList(r[0]['items']);
          _tickets = asMapList(r[1]['items']);
        });
      }
      Api.post('/app/notifications/read').catchError((_) => null);
    } catch (_) {}
  }

  Future<void> _send() async {
    try {
      await Api.post('/app/support', {'subject': _subject.text.trim(), 'message': _message.text.trim()});
      _subject.clear();
      _message.clear();
      if (mounted) showSnack(context, tr('Ticket submitted. Our team will reply soon.'));
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PanditPage(
      title: 'Notifications',
      titleAccent: '& Support',
      onRefresh: _load,
      content: [
        const SizedBox(height: 12),
        SegmentTabs(labels: const ['Notifications', 'Support'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 10),
        if (_tab == 0) ...[
          if (_notes == null) const SkeletonList(),
          if (_notes != null && _notes!.isEmpty) const EmptyView(icon: Icons.notifications_none, title: 'No notifications yet'),
          for (final n in _notes ?? <Map<String, dynamic>>[])
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              color: n['is_read'] == true ? Colors.white : AppColors.cream,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(backgroundColor: AppColors.soft, child: Icon(Icons.notifications_none, color: AppColors.orange)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                    if ((n['body'] ?? '').toString().isNotEmpty) Text(n['body'].toString(), style: const TextStyle(fontSize: 12.5)),
                    Text(timeAgo(asDate(n['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                  ]),
                ),
              ]),
            ),
        ] else ...[
          AstroCard(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              TextField(controller: _subject, decoration: InputDecoration(labelText: tr('Subject'))),
              const SizedBox(height: 10),
              TextField(controller: _message, maxLines: 4, decoration: InputDecoration(labelText: tr('Describe your issue'), alignLabelWithHint: true)),
              const SizedBox(height: 12),
              GradientButton('Raise a Ticket', icon: Icons.send, onPressed: _send),
            ]),
          ),
          const AstroSection('My Tickets'),
          for (final t in _tickets ?? <Map<String, dynamic>>[])
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(t['subject'].toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
                  StatusPill(t['status'] == 'resolved' || t['status'] == 'closed' ? 'completed' : 'pending', label: t['status'].toString().replaceAll('_', ' ')),
                ]),
                Text(t['message'].toString(), style: const TextStyle(fontSize: 12.5)),
                if ((t['admin_reply'] ?? '').toString().isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 6), child: NoteBox(kind: 'success', title: 'Support reply', text: t['admin_reply'].toString())),
              ]),
            ),
        ],
      ],
    );
  }
}

class MyFollowersScreen extends StatefulWidget {
  const MyFollowersScreen({super.key});

  @override
  State<MyFollowersScreen> createState() => _MyFollowersScreenState();
}

class _MyFollowersScreenState extends State<MyFollowersScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/pandit/followers'));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Followers'))),
      body: AsyncBody(
        loading: _d == null,
        error: _d == null ? _error : null,
        onRetry: _load,
        builder: () {
          final items = asMapList(_d!['items']);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(tr('{n} followers', {'n': _d!['total']}), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (items.isEmpty) EmptyView(icon: Icons.people_outline, title: tr('No followers yet')),
            ...items.map((f) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Avatar(name: f['name']?.toString() ?? '', size: 44),
                  title: Text(f['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('Followed {t}', {'t': timeAgo(asDate(f['followed_at']))})),
                )),
          ]);
        },
      ),
    );
  }
}
