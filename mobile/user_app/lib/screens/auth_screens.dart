import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../state.dart';
import 'kundli/kundli_form_screen.dart';
import 'profile/support_screens.dart';

/// Dark onboarding page: night sky, logo on top, artwork, white rounded sheet with the content.
class _OnboardFrame extends StatelessWidget {
  final int art;
  final Widget child;
  final bool showBack;
  final double artHeight;

  const _OnboardFrame({required this.art, required this.child, this.showBack = true, this.artHeight = .34});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Scaffold(
      backgroundColor: const Color(0xFFFBF5EC),
      body: SingleChildScrollView(
        child: Column(children: [
          SizedBox(
            height: h * artHeight + MediaQuery.of(context).padding.top,
            child: Stack(fit: StackFit.expand, children: [
              brandArt(art),
              const DecoratedBox(
                  decoration: BoxDecoration(
                      gradient:
                          LinearGradient(colors: [Color(0xCC0B0D2C), Colors.transparent, Color(0x330B0D2C)], begin: Alignment.topCenter, end: Alignment.bottomCenter))),
              SafeArea(
                child: Column(children: [
                  Row(children: [
                    SizedBox(
                        width: 48,
                        child: showBack && Navigator.canPop(context)
                            ? IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white))
                            : null),
                    const Expanded(child: Center(child: BrandLogo(height: 46))),
                    const SizedBox(width: 48),
                  ]),
                ]),
              ),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
              decoration: const BoxDecoration(color: Color(0xFFFBF5EC), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
              child: child,
            ),
          ),
        ]),
      ),
    );
  }
}

/// After any successful login: refresh app data and close the login screens (back to where login was asked).
void finishLogin(BuildContext context) {
  AppState.instance.refresh();
  final nav = Navigator.of(context);
  var gate = false;
  nav.popUntil((route) {
    if (route.settings.name == 'gate') {
      gate = true;
      return true;
    }
    return route.isFirst;
  });
  if (gate) nav.pop();
}

Widget _title(String t, {String? sub}) => Column(children: [
      Text(tr(t), textAlign: TextAlign.center, style: AppText.display(size: 25)),
      if (sub != null) ...[
        const SizedBox(height: 6),
        Text(tr(sub), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.4)),
      ],
      const SizedBox(height: 22),
    ]);

/// Three intro slides ("Discover the Power of Astrology"...).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;

  static const _slides = [
    (
      'Discover the',
      'Power of Astrology',
      'Get daily guidance, understand your life path and make better decisions with the wisdom of the stars.',
      <(IconData, String)>[]
    ),
    (
      'Explore Accurate',
      'Horoscope & Kundli',
      'Get detailed horoscope, personalized kundli and astro insights for your health, career, love and more.',
      [
        (Icons.today, 'Daily Horoscope'),
        (Icons.auto_awesome, 'Personalized Kundli'),
        (Icons.bar_chart, 'Detailed Analysis'),
        (Icons.picture_as_pdf_outlined, 'Save & Share')
      ]
    ),
    (
      'Connect with',
      'Expert Astrologers',
      'Get live audio consultations with verified astrologers and find solutions to your life\'s important questions.',
      [
        (Icons.call_outlined, 'Audio Consultation'),
        (Icons.chat_bubble_outline, 'Chat with Astrologers'),
        (Icons.event_available, 'Book Appointments'),
        (Icons.verified_user_outlined, 'Verified & Trusted')
      ]
    ),
  ];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _finish() {
    context.read<Session>().markOnboardingSeen();
    Navigator.push(context, MaterialPageRoute(builder: (_) => const LanguageScreen(next: LoginScreen())));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.night,
      body: Stack(children: [
        PageView.builder(
          controller: _page,
          itemCount: _slides.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) {
            final s = _slides[i];
            return Stack(fit: StackFit.expand, children: [
              brandArt(i + 1),
              const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xCC0B0D2C), Color(0x220B0D2C), Color(0xF00B0D2C), Color(0xFF0B0D2C)],
                        stops: [0, .35, .68, 1],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter)),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(26, 70, 26, 110),
                  child: Column(children: [
                    const Spacer(),
                    Text(tr(s.$1), textAlign: TextAlign.center, style: AppText.display(size: 30, color: Colors.white)),
                    Text(tr(s.$2), textAlign: TextAlign.center, style: AppText.display(size: 30, color: AppColors.gold)),
                    const SizedBox(height: 10),
                    Text('— ✦ —', style: TextStyle(color: AppColors.gold)),
                    const SizedBox(height: 10),
                    Text(tr(s.$3), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.5, fontSize: 14.5)),
                    if (s.$4.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Row(children: [
                        for (final (icon, label) in s.$4)
                          Expanded(
                            child: Column(children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration:
                                    BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(20), border: Border.all(color: AppColors.gold.withAlpha(120))),
                                child: Icon(icon, color: AppColors.gold),
                              ),
                              const SizedBox(height: 6),
                              Text(tr(label), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 10.5)),
                            ]),
                          ),
                      ]),
                    ],
                  ]),
                ),
              ),
            ]);
          },
        ),
        SafeArea(
          child: Column(children: [
            Row(children: [
              const SizedBox(width: 60),
              const Expanded(child: Center(child: BrandLogo(height: 46))),
              TextButton(onPressed: _finish, child: Text(tr('Skip'), style: const TextStyle(color: Colors.white))),
            ]),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Row(children: [
                SizedBox(
                  width: 56,
                  child: _i > 0
                      ? IconButton.filledTonal(
                          onPressed: () => _page.previousPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut), icon: const Icon(Icons.chevron_left))
                      : null,
                ),
                Expanded(
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var k = 0; k < _slides.length; k++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.all(4),
                        width: k == _i ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(color: k == _i ? AppColors.gold : Colors.white38, borderRadius: BorderRadius.circular(4)),
                      ),
                  ]),
                ),
                GestureDetector(
                  onTap: () => _i < _slides.length - 1 ? _page.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut) : _finish(),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
                    child: Icon(Icons.chevron_right, size: 32, color: AppColors.night),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// "Select Language".
class LanguageScreen extends StatefulWidget {
  final Widget? next;

  const LanguageScreen({super.key, this.next});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  late String _lang = I18n.instance.lang;

  @override
  Widget build(BuildContext context) {
    final langs = context.watch<I18n>().languages;
    return _OnboardFrame(
      art: 1,
      child: Column(children: [
        _title('Select Language', sub: 'Choose your preferred language to continue your Astrovani experience.'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.6,
          children: [
            for (final l in langs)
              GestureDetector(
                onTap: () => setState(() => _lang = l['code'].toString()),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _lang == l['code'] ? const Color(0xFFFFF1DD) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _lang == l['code'] ? AppColors.gold : AppColors.line, width: _lang == l['code'] ? 1.6 : 1),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(l['native_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(l['name'].toString(), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                      ]),
                    ),
                    Icon(_lang == l['code'] ? Icons.check_circle : Icons.radio_button_unchecked, color: _lang == l['code'] ? AppColors.goldDeep : AppColors.line),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        GoldButton('Continue', onPressed: () async {
          await I18n.instance.setLanguage(_lang);
          if (!context.mounted) return;
          if (context.read<Session>().loggedIn) Api.post('/app/onboard', {'language': _lang}).catchError((_) => null);
          if (widget.next != null) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => widget.next!));
          } else {
            Navigator.pop(context);
          }
        }),
      ]),
    );
  }
}

/// Login: mobile number → OTP, Google, or email — whichever are on in Admin → App Settings → Login methods.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final p = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (p.length != 10) {
      showSnack(context, tr('Please enter a valid 10-digit mobile number'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/otp/send', {'phone': p, 'role': 'user'}));
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => OtpScreen(phone: p, devOtp: r['dev_otp']?.toString())));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<Session>().config;
    final mobile = config.loginEnabled('user', 'mobile');
    final email = config.loginEnabled('user', 'email');
    final google = config.loginEnabled('user', 'google');
    return _OnboardFrame(
      art: 1,
      child: Column(children: [
        if (!mobile) _title('Login', sub: 'Login or create a new account to continue.'),
        if (mobile) ...[
          _title('Login with Mobile Number', sub: 'Enter your mobile number to login or create a new account.'),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 17, letterSpacing: 1.2, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              counterText: '',
              hintText: '98765 43210',
              prefixIcon: Container(
                width: 84,
                alignment: Alignment.center,
                margin: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(border: Border(right: BorderSide(color: AppColors.line))),
                child: const Text('🇮🇳 +91', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          const SizedBox(height: 18),
          GoldButton('Send OTP', busy: _busy, onPressed: _send),
        ],
        if (google || email) ...[
          if (mobile) const OrDivider(),
          if (google) GoogleLoginButton(onResult: (_) => finishLogin(context)),
          if (google && email) const SizedBox(height: 10),
          if (email)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                minimumSize: const Size.fromHeight(50),
                side: const BorderSide(color: AppColors.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => push(context, const EmailAuthScreen()),
              icon: Icon(Icons.mail_outline, color: AppColors.orange),
              label: Text(tr('Continue with Email'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            ),
        ],
        const SizedBox(height: 18),
        if (!context.watch<Session>().guest && Navigator.of(context).canPop() == false)
          TextButton(
            onPressed: () => context.read<Session>().enterGuest(),
            child: Text(tr('Explore as guest'), style: const TextStyle(color: AppColors.muted)),
          ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: tr('By continuing, you agree to our ')),
            WidgetSpan(
                child: GestureDetector(
                    onTap: () => push(context, const PageScreen('terms')),
                    child: Text(tr('Terms & Conditions'), style: TextStyle(color: AppColors.orange, fontSize: 12)))),
            TextSpan(text: tr(' and ')),
            WidgetSpan(
                child: GestureDetector(
                    onTap: () => push(context, const PageScreen('privacy')), child: Text(tr('Privacy Policy'), style: TextStyle(color: AppColors.orange, fontSize: 12)))),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ]),
    );
  }
}

/// "Verify OTP": six boxes, resend timer, edit number.
class OtpScreen extends StatefulWidget {
  final String phone;
  final String? devOtp;

  const OtpScreen({super.key, required this.phone, this.devOtp});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _c = TextEditingController();
  final _focus = FocusNode();
  Timer? _t;
  int _left = 30;
  bool _busy = false;
  String? _devOtp;

  @override
  void initState() {
    super.initState();
    _devOtp = widget.devOtp;
    _tick();
  }

  void _tick() {
    _t?.cancel();
    _left = 30;
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    try {
      final r = asMap(await Api.post('/app/otp/send', {'phone': widget.phone, 'role': 'user'}));
      if (!mounted) return;
      setState(() => _devOtp = r['dev_otp']?.toString());
      _tick();
      showSnack(context, tr('OTP sent again'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _verify() async {
    if (_c.text.length != 6) {
      showSnack(context, tr('Please enter the 6-digit OTP'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/otp/verify', {'phone': widget.phone, 'otp': _c.text, 'role': 'user'}));
      if (!mounted) return;
      await context.read<Session>().applyLogin(r);
      if (mounted) finishLogin(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _OnboardFrame(
      art: 2,
      child: Column(children: [
        Icon(Icons.mark_email_read_outlined, size: 54, color: AppColors.gold),
        const SizedBox(height: 10),
        _title('Verify OTP'),
        Text(
            tr(switch (context.read<Session>().config.otpChannel) {
              'whatsapp' => 'We have sent a 6-digit OTP on WhatsApp to',
              'whatsapp_sms' => 'We have sent a 6-digit OTP on WhatsApp (or SMS) to',
              _ => 'We have sent a 6-digit OTP to',
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('+91 ${widget.phone}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.edit, size: 18, color: AppColors.orange)),
        ]),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () => _focus.requestFocus(),
          child: Stack(children: [
            Opacity(
              opacity: 0,
              child: TextField(
                controller: _c,
                focusNode: _focus,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) {
                  setState(() {});
                  if (v.length == 6) _verify();
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (var i = 0; i < 6; i++)
                Container(
                  width: 46,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: i == _c.text.length ? AppColors.gold : AppColors.line, width: i == _c.text.length ? 1.8 : 1),
                  ),
                  child: Text(i < _c.text.length ? _c.text[i] : '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        _left > 0
            ? Text.rich(TextSpan(children: [
                TextSpan(text: tr('Resend OTP in ')),
                TextSpan(text: '00:${_left.toString().padLeft(2, '0')}', style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700))
              ]))
            : TextButton(onPressed: _resend, child: Text(tr('Resend OTP'))),
        if (_devOtp != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tr('Test mode OTP: {otp}', {'otp': _devOtp}), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ),
        const SizedBox(height: 16),
        GoldButton('Verify & Continue', busy: _busy, onPressed: _verify),
      ]),
    );
  }
}

/// After the first login: Birth Details → Stay Updated → Terms & Privacy.
class SetupFlow extends StatelessWidget {
  const SetupFlow({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<Session>().account;
    if (a['needs_profile'] == true) return const BirthDetailsScreen();
    return const TermsScreen();
  }
}

Future<void> _saveOnboard(BuildContext context, Map<String, dynamic> data) async {
  final r = asMap(await Api.post('/app/onboard', data));
  if (context.mounted) context.read<Session>().updateAccount(r);
}

/// "Your Birth Details".
class BirthDetailsScreen extends StatefulWidget {
  const BirthDetailsScreen({super.key});

  @override
  State<BirthDetailsScreen> createState() => _BirthDetailsScreenState();
}

class _BirthDetailsScreenState extends State<BirthDetailsScreen> {
  late final _name = TextEditingController(text: context.read<Session>().name);
  DateTime? _date;
  TimeOfDay? _time;
  Map<String, dynamic>? _place;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_name.text.trim().isEmpty || _date == null) {
      showSnack(context, tr('Please enter your name and date of birth'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await _saveOnboard(context, {
        'name': _name.text.trim(),
        'birth_date': DateFormat('yyyy-MM-dd').format(_date!),
        if (_time != null) 'birth_time': '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
        if (_place != null) ...{'birth_place': _place!['name'], 'lat': _place!['lat'], 'lon': _place!['lon'], 'city': _place!['name'].toString().split(',').first},
      });
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const NotifyScreen()));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row(IconData icon, String title, String sub, Widget field) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 17, backgroundColor: const Color(0xFFFFF1DD), child: Icon(icon, size: 18, color: AppColors.goldDeep)),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: AppText.display(size: 16)),
              Text(tr(sub), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ]),
          const SizedBox(height: 8),
          field,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return _OnboardFrame(
      art: 2,
      artHeight: .24,
      showBack: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title('Your Birth Details', sub: 'Your birth details help us generate an accurate horoscope, kundli and personalized insights.'),
        _row(Icons.person_outline, 'Your Name', 'As you would like to be called',
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(hintText: tr('Full name')))),
        _row(
          Icons.calendar_month_outlined,
          'Date of Birth',
          'Select your date of birth',
          InkWell(
            onTap: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime(1900), lastDate: DateTime.now(), initialDate: _date ?? DateTime(1995));
              if (d != null) setState(() => _date = d);
            },
            child: InputDecorator(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.event), suffixIcon: Icon(Icons.keyboard_arrow_down)),
              child: Text(_date == null ? tr('Select date') : DateFormat('d MMMM yyyy').format(_date!)),
            ),
          ),
        ),
        _row(
          Icons.schedule,
          'Time of Birth',
          'Select the exact time of birth',
          InkWell(
            onTap: () async {
              final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 10, minute: 30));
              if (t != null) setState(() => _time = t);
            },
            child: InputDecorator(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.access_time)),
              child: Text(_time == null ? tr('Select time') : _time!.format(context)),
            ),
          ),
        ),
        _row(Icons.place_outlined, 'Place of Birth', 'Enter the city where you were born', PlaceField(onSelected: (p) => _place = p)),
        const NoteBox(kind: 'info', text: 'Please enter accurate birth time and place for more precise astrology results.'),
        const SizedBox(height: 18),
        GoldButton('Continue', busy: _busy, onPressed: _continue),
      ]),
    );
  }
}

/// "Stay Updated": notification permission.
class NotifyScreen extends StatelessWidget {
  const NotifyScreen({super.key});

  Future<void> _choose(BuildContext context, bool allow) async {
    if (allow) await Permission.notification.request();
    if (!context.mounted) return;
    try {
      await _saveOnboard(context, {'notify': allow});
    } catch (_) {}
    if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return _OnboardFrame(
      art: 3,
      child: Column(children: [
        _title('Stay Updated', sub: 'Get important alerts, consultation reminders, horoscope updates and exclusive offers.'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.1,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final (icon, label, color) in [
              (Icons.wb_sunny_outlined, 'Daily Horoscope', AppColors.violet),
              (Icons.event_available, 'Appointment Reminders', AppColors.danger),
              (Icons.percent, 'Special Offers', AppColors.orange),
              (Icons.chat_bubble_outline, 'Messages from Astrologers', AppColors.info),
            ])
              AstroCard(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  CircleAvatar(radius: 18, backgroundColor: color, child: Icon(icon, color: Colors.white, size: 18)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr(label), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 22),
        GoldButton('Allow Notifications', onPressed: () => _choose(context, true)),
        TextButton(onPressed: () => _choose(context, false), child: Text(tr('Not Now'), style: const TextStyle(color: AppColors.muted))),
      ]),
    );
  }
}

/// "Terms & Privacy": agree to continue.
class TermsScreen extends StatefulWidget {
  const TermsScreen({super.key});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  bool _agree = false;
  bool _busy = false;

  Future<void> _continue() async {
    setState(() => _busy = true);
    try {
      await _saveOnboard(context, {'accept_terms': true});
      AppState.instance.refresh();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _OnboardFrame(
      art: 1,
      artHeight: .26,
      child: Column(children: [
        _title('Terms & Privacy', sub: 'Your privacy and trust are important to us.'),
        AstroCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            MenuRow(
                icon: Icons.description_outlined,
                color: AppColors.goldDeep,
                title: 'Terms & Conditions',
                subtitle: 'The rules and guidelines for using Astrovani',
                onTap: () => push(context, const PageScreen('terms'))),
            MenuRow(
                icon: Icons.shield_outlined,
                color: AppColors.violet,
                title: 'Privacy Policy',
                subtitle: 'How we collect, use and protect your information',
                onTap: () => push(context, const PageScreen('privacy'))),
            MenuRow(
                icon: Icons.sync,
                color: AppColors.info,
                title: 'Refund & Cancellation Policy',
                subtitle: 'Our refund, cancellation and service policies',
                onTap: () => push(context, const PageScreen('refund'))),
          ]),
        ),
        const SizedBox(height: 12),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _agree,
          onChanged: (v) => setState(() => _agree = v ?? false),
          title: Text(tr('I have read and agree to the Terms & Conditions, Privacy Policy and Refund & Cancellation Policy.'), style: const TextStyle(fontSize: 12.5)),
        ),
        const SizedBox(height: 10),
        GoldButton('I Agree & Continue', busy: _busy, onPressed: _agree ? _continue : null),
      ]),
    );
  }
}

/// Email login and sign-up. New accounts confirm their email with a 6-digit code (when required in admin).
class EmailAuthScreen extends StatefulWidget {
  const EmailAuthScreen({super.key});

  @override
  State<EmailAuthScreen> createState() => _EmailAuthScreenState();
}

class _EmailAuthScreenState extends State<EmailAuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _signUp = false;
  bool _hide = true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    String? problem;
    if (_signUp && _name.text.trim().isEmpty) {
      problem = 'Please enter your name';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      problem = 'Please enter a valid email address';
    } else if (_password.text.length < 6) {
      problem = 'Password must be at least 6 characters';
    } else if (_signUp && _password.text != _confirm.text) {
      problem = 'Passwords do not match';
    }
    if (problem != null) {
      showSnack(context, tr(problem), error: true);
      return;
    }
    setState(() => _busy = true);
    final session = context.read<Session>();
    try {
      Map<String, dynamic>? pending;
      if (_signUp) {
        final r = asMap(await Api.post('/app/email/register', {'name': _name.text.trim(), 'email': email, 'password': _password.text}));
        if (r['needs_verification'] == true) {
          pending = r;
        } else {
          await session.applyLogin(r);
        }
      } else {
        pending = await session.login(email, _password.text);
      }
      if (!mounted) return;
      if (pending != null) {
        push(context, EmailCodeScreen(email: pending['email']?.toString() ?? email, devOtp: pending['dev_otp']?.toString(), onLoggedIn: finishLogin));
      } else {
        finishLogin(context);
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _OnboardFrame(
      art: 2,
      child: Column(children: [
        _title(_signUp ? 'Create your account' : 'Login with Email', sub: _signUp ? 'Sign up with your email address.' : 'Enter the email and password of your account.'),
        SegmentTabs(
          padding: EdgeInsets.zero,
          labels: const ['Login', 'Sign up'],
          index: _signUp ? 1 : 0,
          onChanged: (i) => setState(() => _signUp = i == 1),
        ),
        const SizedBox(height: 16),
        if (_signUp) ...[
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: tr('Full name'), prefixIcon: const Icon(Icons.person_outline)),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: InputDecoration(hintText: tr('Email address'), prefixIcon: const Icon(Icons.mail_outline)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: _hide,
          decoration: InputDecoration(
            hintText: tr('Password'),
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(onPressed: () => setState(() => _hide = !_hide), icon: Icon(_hide ? Icons.visibility_off : Icons.visibility)),
          ),
        ),
        if (_signUp) ...[
          const SizedBox(height: 12),
          TextField(controller: _confirm, obscureText: _hide, decoration: InputDecoration(hintText: tr('Confirm password'), prefixIcon: const Icon(Icons.lock_outline))),
          const SizedBox(height: 18),
        ] else
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => push(context, ForgotPasswordScreen(email: _email.text.trim(), onLoggedIn: finishLogin)),
              child: Text(tr('Forgot password?'), style: TextStyle(color: AppColors.orange)),
            ),
          ),
        GoldButton(_signUp ? 'Create Account' : 'Login', busy: _busy, onPressed: _submit),
      ]),
    );
  }
}
