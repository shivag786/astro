import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../state.dart';
import '../widgets/login_prompt.dart';
import '../widgets/page.dart';
import 'bookings_screen.dart';
import 'premium_screen.dart';
import 'profile/privacy_screen.dart';
import 'engage/engage_screens.dart';
import 'kundli/family_screens.dart';
import 'kundli/kundli_form_screen.dart';
import 'live_screens.dart';
import 'notifications_screen.dart';
import 'profile/support_screens.dart';
import 'store/orders_screen.dart';
import 'wallet/wallet_screen.dart';

/// Bottom-tab "Profile": account card, shortcuts, settings, help, policies, account actions.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Logout?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Logout')))
        ],
      ),
    );
    if (ok == true && context.mounted) {
      AppState.instance.clear();
      await context.read<Session>().logout();
    }
  }

  Future<void> _deleteAccount(BuildContext context) => confirmDeleteAccount(
        context,
        message: 'Your account, wallet balance, chats and orders will be permanently deleted. This cannot be undone.',
        onDeleted: AppState.instance.clear,
      );

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final a = session.account;
    void go(Widget w) => push(context, w);

    /// Admin → App Content → Features & menu (and the Home "Divine Services" section) decide what Profile lists.
    bool on(String feature) => session.config.shows(feature, 'profile');
    Widget group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AstroSection(title, padding: const EdgeInsets.fromLTRB(16, 18, 16, 8)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: AstroCard(padding: EdgeInsets.zero, child: Column(children: rows))),
        ]);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          if (session.loggedIn) await session.refreshMe();
          await AppState.instance.refresh();
        },
        child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          const AstroHeader(showBack: false, title: 'My Profile', subtitle: 'Manage your account and preferences', actions: [WalletAction()]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: !session.loggedIn
                ? AstroCard(
                    child: Column(children: [
                      Text(tr('Namaste 🙏'), style: AppText.display(size: 22)),
                      const SizedBox(height: 6),
                      Text(tr('Login to consult astrologers, manage your wallet, orders and kundli.'),
                          textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 14),
                      GradientButton('Login / Sign up', onPressed: () => showLoginPrompt(context)),
                    ]),
                  )
                : AstroCard(
                    child: Row(children: [
                      GestureDetector(
                        onTap: () => go(const EditProfileScreen()),
                        child: Stack(children: [
                          Avatar(photo: a['photo']?.toString(), name: session.name, size: 72),
                          Positioned(
                              right: 0,
                              bottom: 0,
                              child: CircleAvatar(radius: 11, backgroundColor: AppColors.orange, child: const Icon(Icons.camera_alt, size: 12, color: Colors.white))),
                        ]),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(session.name.isEmpty ? tr('Astrovani User') : session.name, style: AppText.display(size: 19)),
                          if ((a['email'] ?? '').toString().isNotEmpty) _info(Icons.mail_outline, a['email'].toString()),
                          _info(Icons.phone_outlined, '+91 ${a['phone'] ?? ''}'),
                          if ((a['birth_place'] ?? a['city'] ?? '').toString().isNotEmpty) _info(Icons.place_outlined, (a['city'] ?? a['birth_place']).toString()),
                        ]),
                      ),
                      if (a['is_premium'] == true)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(10)),
                          child: Text(tr('Premium'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                        ),
                    ]),
                  ),
          ),
          if (session.loggedIn) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                Expanded(child: _quick(context, Icons.person_outline, 'Edit Profile', 'Personal information', AppColors.orange, () => go(const EditProfileScreen()))),
                const SizedBox(width: 10),
                Expanded(
                    child: _quick(context, Icons.auto_awesome, 'My Birth Details', 'For accurate predictions', AppColors.violet, () => go(const EditProfileScreen()))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(children: [
                for (final (icon, label, color, page) in [
                  (Icons.account_balance_wallet_outlined, 'My Wallet', AppColors.green, const WalletScreen() as Widget),
                  if (on('store')) (Icons.shopping_bag_outlined, 'My Orders', AppColors.orange, const OrdersScreen() as Widget),
                  if (on('store')) (Icons.favorite_border, 'Wishlist', AppColors.danger, const WishlistScreen() as Widget),
                  if (on('kundli')) (Icons.brightness_7_outlined, 'My Kundli', AppColors.violet, const KundliFormScreen() as Widget),
                ])
                  Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FeatureTile(icon: icon, label: label, color: color, onTap: () => go(page)))),
              ]),
            ),
          ],
          group('App Settings', [
            MenuRow(
                icon: Icons.translate,
                color: AppColors.violet,
                title: 'Language Settings',
                subtitle: 'Choose your preferred app language',
                trailing: Text(I18n.instance.nativeName, style: const TextStyle(color: AppColors.muted)),
                onTap: () => showLanguagePicker(context)),
            if (session.loggedIn) MenuRow(icon: Icons.notifications_none, color: AppColors.info, title: 'Notifications', onTap: () => go(const NotificationsScreen())),
            if (session.loggedIn)
              MenuRow(
                  icon: Icons.tune,
                  color: AppColors.violet,
                  title: 'Notification Preferences',
                  subtitle: 'Email, WhatsApp, push and offers',
                  onTap: () => go(const NotificationPrefsScreen())),
            if (session.loggedIn && on('rewards'))
              MenuRow(
                  icon: Icons.emoji_events_outlined,
                  color: AppColors.gold,
                  title: 'Rewards & Coins',
                  subtitle: 'Streaks, badges, referral and promo codes',
                  onTap: () => go(const RewardsScreen())),
            if (on('panchang'))
              MenuRow(
                icon: Icons.calendar_month,
                color: AppColors.orange,
                title: 'Panchang & Festivals',
                subtitle: 'Tithi, muhurat, vrat reminders',
                onTap: () => go(const PanchangScreen())),
            if (session.loggedIn && on('family'))
              MenuRow(
                  icon: Icons.family_restroom,
                  color: AppColors.orange,
                  title: 'Family Profiles',
                  subtitle: 'Kundli and horoscope for your family',
                  onTap: () => go(const FamilyProfilesScreen())),
            if (session.loggedIn && on('interests'))
              MenuRow(
                  icon: Icons.interests_outlined,
                  color: AppColors.violet,
                  title: 'My Interests',
                  subtitle: 'Personalised recommendations',
                  onTap: () => go(const InterestsScreen())),
            if (session.loggedIn && on('for_you'))
              MenuRow(
                  icon: Icons.auto_awesome,
                  color: AppColors.gold,
                  title: 'For You',
                  subtitle: 'Your sign, lucky things and recommendations',
                  onTap: () => go(const RecommendationsScreen())),
            if (session.config.premiumEnabled)
              MenuRow(
                  icon: Icons.workspace_premium_outlined,
                  color: AppColors.goldDeep,
                  title: 'Astrovani Premium',
                  subtitle: session.account['is_premium'] == true ? 'Your membership and benefits' : 'Store discount, free delivery, cashback & more',
                  onTap: () => go(const PremiumScreen())),
            if (session.loggedIn && (on('epooja') || on('donation')))
              MenuRow(
                  icon: Icons.event_note_outlined,
                  color: AppColors.orange,
                  title: on('epooja') && on('donation') ? 'Pooja Bookings & Donations' : (on('epooja') ? 'Pooja Bookings' : 'My Donations'),
                  onTap: () => go(const BookingsScreen())),
            if (on('live')) MenuRow(icon: Icons.live_tv_outlined, color: AppColors.danger, title: 'Live Darshan & Satsang', onTap: () => go(const LiveListScreen())),
            if (session.loggedIn) MenuRow(icon: Icons.lock_outline, color: AppColors.muted, title: 'Change Password', onTap: () => go(const ChangePasswordScreen())),
            if (session.loggedIn)
              MenuRow(
                  icon: Icons.shield_outlined,
                  color: AppColors.green,
                  title: 'Privacy & consent',
                  subtitle: 'Offers, analytics and how we protect your data',
                  onTap: () => go(const PrivacyConsentScreen())),
            if (session.loggedIn)
              MenuRow(
                  icon: Icons.block,
                  color: AppColors.danger,
                  title: 'Blocked accounts',
                  subtitle: 'People you blocked in chats, posts and live',
                  onTap: () => go(const BlockedAccountsScreen())),
            if (session.loggedIn)
              MenuRow(
                  icon: Icons.devices_outlined,
                  color: AppColors.info,
                  title: 'Devices & Sessions',
                  subtitle: 'See where you are logged in',
                  onTap: () => go(const SessionsScreen())),
          ]),
          group('Help & Support', [
            MenuRow(
                icon: Icons.support_agent,
                color: AppColors.info,
                title: 'Help & Support',
                subtitle: 'Get help and contact our support team',
                onTap: () => go(const HelpSupportScreen())),
            MenuRow(
                icon: Icons.report_outlined,
                color: AppColors.orange,
                title: 'Raise a Complaint',
                subtitle: 'Report an issue or share your feedback',
                onTap: () => go(const RaiseComplaintScreen())),
            if (session.loggedIn)
              MenuRow(
                  icon: Icons.rate_review_outlined,
                  color: AppColors.green,
                  title: 'Send Feedback',
                  subtitle: 'Rate the app and tell us what to improve',
                  onTap: () => go(const FeedbackScreen())),
            MenuRow(
                icon: Icons.help_outline,
                color: AppColors.violet,
                title: 'FAQs',
                subtitle: 'Find answers to commonly asked questions',
                onTap: () => go(const FaqScreen())),
          ]),
          group('Policies & Information', [
            MenuRow(
                icon: Icons.privacy_tip_outlined,
                color: AppColors.danger,
                title: 'Privacy Policy',
                subtitle: 'Learn how we protect your data',
                onTap: () => go(const PageScreen('privacy'))),
            MenuRow(
                icon: Icons.description_outlined,
                color: AppColors.info,
                title: 'Terms & Conditions',
                subtitle: 'Read our terms and conditions',
                onTap: () => go(const PageScreen('terms'))),
            MenuRow(
                icon: Icons.replay,
                color: AppColors.orange,
                title: 'Refund & Cancellation Policy',
                subtitle: 'View our refund and cancellation policy',
                onTap: () => go(const PageScreen('refund'))),
            MenuRow(
                icon: Icons.info_outline,
                color: AppColors.green,
                title: 'About Us',
                subtitle: 'Know more about Astrovani and our mission',
                onTap: () => go(const PageScreen('about'))),
            MenuRow(
                icon: Icons.gavel_outlined,
                color: AppColors.muted,
                title: 'All policies',
                subtitle: 'Shipping, disclaimer, community guidelines and more',
                onTap: () => go(const LegalPagesScreen())),
          ]),
          if (session.loggedIn)
            group('Account Actions', [
              MenuRow(
                  icon: Icons.delete_outline,
                  color: AppColors.danger,
                  title: 'Delete Account',
                  subtitle: 'Permanently delete your account and all data',
                  onTap: () => _deleteAccount(context)),
              MenuRow(icon: Icons.logout, color: AppColors.orange, title: 'Logout', subtitle: 'Sign out from your account', onTap: () => _logout(context)),
            ]),
        ]),
      ),
    );
  }

  Widget _info(IconData icon, String t) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Icon(icon, size: 14, color: AppColors.muted),
          const SizedBox(width: 5),
          Flexible(child: Text(t, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)))
        ]),
      );

  Widget _quick(BuildContext context, IconData icon, String title, String sub, Color color, VoidCallback onTap) => AstroCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          CircleAvatar(radius: 18, backgroundColor: color.withAlpha(24), child: Icon(icon, color: color, size: 19)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(tr(sub), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
            ]),
          ),
        ]),
      );
}

/// Edit profile: photo, name, email, gender and birth details.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final Map<String, dynamic> _a = context.read<Session>().account;
  late final _name = TextEditingController(text: _a['name']?.toString() ?? '');
  late final _email = TextEditingController(text: _a['email']?.toString() ?? '');
  late String? _gender = _a['gender']?.toString().toLowerCase();
  late DateTime? _date = DateTime.tryParse(_a['birth_date']?.toString() ?? '');
  late TimeOfDay? _time = () {
    final t = (_a['birth_time'] ?? '').toString().split(':');
    return t.length >= 2 ? TimeOfDay(hour: int.tryParse(t[0]) ?? 0, minute: int.tryParse(t[1]) ?? 0) : null;
  }();
  Map<String, dynamic>? _place;
  late DateTime? _anniversary = DateTime.tryParse(_a['anniversary_date']?.toString() ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null || !mounted) return;
    try {
      final r = asMap(await Api.upload('/app/avatar', files: {'photo': x.path}));
      if (mounted) context.read<Session>().updateAccount(r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/onboard', {
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'gender': _gender,
        if (_date != null) 'birth_date': DateFormat('yyyy-MM-dd').format(_date!),
        if (_time != null) 'birth_time': '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
        if (_place != null) ...{'birth_place': _place!['name'], 'lat': _place!['lat'], 'lon': _place!['lon'], 'city': _place!['name'].toString().split(',').first},
        'anniversary_date': _anniversary == null ? '' : DateFormat('yyyy-MM-dd').format(_anniversary!),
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
    final a = context.watch<Session>().account;
    return AstroPage(
      title: 'Edit Profile',
      subtitle: 'Update your personal information and birth details',
      actions: const [],
      content: [
        const SizedBox(height: 16),
        Center(
          child: GestureDetector(
            onTap: _photo,
            child: Stack(children: [
              Avatar(photo: a['photo']?.toString(), name: _name.text, size: 96),
              Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(radius: 15, backgroundColor: AppColors.orange, child: const Icon(Icons.camera_alt, size: 16, color: Colors.white))),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(children: [
            TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('Full Name'), prefixIcon: const Icon(Icons.person_outline))),
            const SizedBox(height: 12),
            TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: tr('Email'), prefixIcon: const Icon(Icons.mail_outline))),
            const SizedBox(height: 12),
            Row(children: [
              for (final g in ['male', 'female', 'other'])
                Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(label: Text(tr(g[0].toUpperCase() + g.substring(1))), selected: _gender == g, onSelected: (_) => setState(() => _gender = g))),
            ]),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final d = await showDatePicker(context: context, firstDate: DateTime(1900), lastDate: DateTime.now(), initialDate: _date ?? DateTime(1995));
                if (d != null) setState(() => _date = d);
              },
              child: InputDecorator(
                decoration: InputDecoration(labelText: tr('Date of Birth'), prefixIcon: const Icon(Icons.calendar_today_outlined)),
                child: Text(_date == null ? '—' : DateFormat('d MMM yyyy').format(_date!)),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0));
                if (t != null) setState(() => _time = t);
              },
              child: InputDecorator(
                decoration: InputDecoration(labelText: tr('Time of Birth'), prefixIcon: const Icon(Icons.schedule)),
                child: Text(_time == null ? '—' : _time!.format(context)),
              ),
            ),
            const SizedBox(height: 12),
            PlaceField(initial: a['birth_place']?.toString(), onSelected: (p) => _place = p),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final d = await showDatePicker(context: context, firstDate: DateTime(1940), lastDate: DateTime.now(), initialDate: _anniversary ?? DateTime(2015));
                if (d != null) setState(() => _anniversary = d);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: tr('Wedding anniversary (optional)'),
                  prefixIcon: const Icon(Icons.favorite_border),
                  suffixIcon: _anniversary == null ? null : IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _anniversary = null)),
                ),
                child: Text(_anniversary == null ? '—' : DateFormat('d MMM yyyy').format(_anniversary!)),
              ),
            ),
          ]),
        ),
      ],
      bottom: GradientButton('Save Changes', busy: _busy, onPressed: _save),
    );
  }
}
