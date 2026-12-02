import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../actions.dart';
import 'support_screens.dart';

Future<bool> _saveConsent(BuildContext context, {required bool marketing, required bool analytics}) async {
  try {
    await Api.post('/app/consent', {'marketing': marketing, 'analytics': analytics});
    if (context.mounted) await context.read<Session>().refreshMe();
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
    return false;
  }
}

/// Asks once after login (consent not given or refused yet): offers and analytics are opt-in.
Future<void> maybeAskConsent(BuildContext context) async {
  final s = context.read<Session>();
  if (!s.loggedIn || s.account['consent_marketing'] != null || s.account['consent_analytics'] != null) return;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xB30B0D2C),
    builder: (_) => const _ConsentSheet(),
  );
}

class _ConsentSheet extends StatefulWidget {
  const _ConsentSheet();

  @override
  State<_ConsentSheet> createState() => _ConsentSheetState();
}

class _ConsentSheetState extends State<_ConsentSheet> {
  bool _custom = false;
  bool _marketing = false;
  bool _analytics = true;
  bool _busy = false;

  Future<void> _save(bool marketing, bool analytics) async {
    setState(() => _busy = true);
    final ok = await _saveConsent(context, marketing: marketing, analytics: analytics);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const _ConsentHeader(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Column(children: [
                // What is always true, then the two optional choices
                FadeSlideIn(
                  index: 1,
                  child: _promise(Icons.lock_rounded, tr('Your birth details are used only for your readings — never sold or shared.')),
                ),
                const SizedBox(height: 12),
                FadeSlideIn(
                  index: 2,
                  child: _ChoiceCard(
                    icon: Icons.local_offer_rounded,
                    color: AppColors.orange,
                    title: tr('Offers & updates'),
                    text: tr('Festival offers, discounts and new services by notification, email or WhatsApp'),
                    value: _custom ? _marketing : null,
                    onChanged: (v) => setState(() => _marketing = v),
                  ),
                ),
                const SizedBox(height: 10),
                FadeSlideIn(
                  index: 3,
                  child: _ChoiceCard(
                    icon: Icons.insights_rounded,
                    color: AppColors.violet,
                    title: tr('Help improve the app'),
                    text: tr('Anonymous counts of the features you use — no personal or birth details'),
                    value: _custom ? _analytics : null,
                    onChanged: (v) => setState(() => _analytics = v),
                  ),
                ),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _custom
                      ? GradientButton('Save my choices', key: const ValueKey('save'), icon: Icons.check_rounded, busy: _busy, onPressed: () => _save(_marketing, _analytics))
                      : Column(key: const ValueKey('quick'), children: [
                          GradientButton('Allow all', icon: Icons.auto_awesome_rounded, busy: _busy, onPressed: () => _save(true, true)),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(child: _softButton(tr('Only necessary'), _busy ? null : () => _save(false, false))),
                            const SizedBox(width: 10),
                            Expanded(child: _softButton(tr('Customise'), () => setState(() => _custom = true), icon: Icons.tune_rounded)),
                          ]),
                        ]),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => push(context, const PageScreen('privacy')),
                  icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                  label: Text(tr('Read our Privacy Policy')),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted, textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _promise(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.green.withAlpha(18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.green.withAlpha(45)),
      ),
      child: Row(children: [
        Icon(icon, size: 18, color: AppColors.green),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.4))),
      ]),
    );
  }

  Widget _softButton(String label, VoidCallback? onPressed, {IconData? icon}) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.night,
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.line, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 6)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }
}

/// Night-sky banner with a glowing gold shield and a few stars.
class _ConsentHeader extends StatelessWidget {
  const _ConsentHeader();

  @override
  Widget build(BuildContext context) {
    const stars = [(.08, .22, 2.0), (.18, .70, 1.5), (.30, .12, 1.2), (.72, .18, 2.2), (.86, .55, 1.4), (.93, .28, 1.0), (.62, .82, 1.3), (.42, .30, 1.0)];
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(gradient: AppColors.nightGradient),
      child: Stack(children: [
        // Faint gold rings behind the shield
        Positioned.fill(
          child: Center(
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold.withAlpha(28))),
            ),
          ),
        ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (_, box) => Stack(children: [
              for (final (x, y, r) in stars)
                Positioned(
                  left: box.maxWidth * x,
                  top: box.maxHeight * y,
                  child: Container(width: r * 2, height: r * 2, decoration: BoxDecoration(color: Colors.white.withAlpha(190), shape: BoxShape.circle)),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 22),
          child: Column(children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 18),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: .5, end: 1),
              duration: const Duration(milliseconds: 750),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.goldGradient,
                  boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(110), blurRadius: 28, spreadRadius: 2)],
                ),
                child: Icon(Icons.verified_user_rounded, size: 36, color: AppColors.night),
              ),
            ),
            const SizedBox(height: 16),
            Text(tr('Your privacy, your choice'), textAlign: TextAlign.center, style: AppText.display(size: 22, color: Colors.white)),
            const SizedBox(height: 6),
            Text(
              tr('Choose what you are happy with. You can change it any time in Profile → Privacy & consent.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withAlpha(185), fontSize: 13.5, height: 1.45),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// One optional choice: tinted icon, title, short text and (when customising) a switch.
class _ChoiceCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String text;
  final bool? value; // null = switch hidden
  final ValueChanged<bool> onChanged;

  const _ChoiceCard({required this.icon, required this.color, required this.title, required this.text, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final on = value == true;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: on ? color.withAlpha(110) : AppColors.line, width: 1.4),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: color.withAlpha(26), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.35)),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: value == null ? const SizedBox(width: 4) : Switch(value: on, activeTrackColor: color, onChanged: onChanged),
        ),
      ]),
    );
  }
}

/// Profile → Privacy & consent: marketing and analytics switches, what we keep, links.
class PrivacyConsentScreen extends StatefulWidget {
  const PrivacyConsentScreen({super.key});

  @override
  State<PrivacyConsentScreen> createState() => _PrivacyConsentScreenState();
}

class _PrivacyConsentScreenState extends State<PrivacyConsentScreen> {
  late bool _marketing = context.read<Session>().account['consent_marketing'] == true;
  late bool _analytics = context.read<Session>().account['consent_analytics'] != false;

  Future<void> _set({bool? marketing, bool? analytics}) async {
    final m = marketing ?? _marketing;
    final a = analytics ?? _analytics;
    setState(() {
      _marketing = m;
      _analytics = a;
    });
    if (await _saveConsent(context, marketing: m, analytics: a) && mounted) showSnack(context, tr('Saved'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        const AstroHeader(title: 'Privacy &', titleAccent: 'consent', subtitle: 'Control how we contact you and what we measure.', compact: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: AstroCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(children: [
              SwitchListTile(
                value: _marketing,
                onChanged: (v) => _set(marketing: v),
                title: Text(tr('Offers & updates')),
                subtitle: Text(tr('Discounts, festival offers and new products. Booking, payment and account messages are always sent.')),
              ),
              const Divider(height: 1),
              SwitchListTile(
                value: _analytics,
                onChanged: (v) => _set(analytics: v),
                title: Text(tr('Help improve the app')),
                subtitle: Text(tr('Anonymous counts of the features you use. Turning this off also deletes what we counted.')),
              ),
            ]),
          ),
        ),
        const AstroSection('How we protect your data'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AstroCard(
            child: Column(children: [
              for (final (icon, text) in [
                (Icons.person_off_outlined, 'Astrologers never see your phone number, email or wallet — only your name and the birth details needed for a reading.'),
                (Icons.lock_outline, 'Your account is protected with one-time codes, limited login attempts and secure sessions.'),
                (Icons.devices_outlined, 'You can see and sign out of every device under Devices & Sessions.'),
                (Icons.delete_outline, 'You can delete your account and personal data any time from your profile.'),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 20, color: AppColors.green),
                    const SizedBox(width: 10),
                    Expanded(child: Text(tr(text), style: const TextStyle(height: 1.4))),
                  ]),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () => push(context, const PageScreen('privacy')),
            icon: const Icon(Icons.privacy_tip_outlined),
            label: Text(tr('Read the Privacy Policy')),
          ),
        ),
      ]),
    );
  }
}
