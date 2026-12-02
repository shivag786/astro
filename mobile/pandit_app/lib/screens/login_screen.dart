import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../widgets.dart';
import 'register_screens.dart';

/// "Astrovani Astrologer Panel" login: email / mobile + password, mobile + OTP, or Google —
/// whichever are on in Admin → App Settings → Login methods.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _otp = TextEditingController();
  bool _useOtp = false;
  bool _otpSent = false;
  bool _hide = true;
  bool _busy = false;
  String? _devOtp;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final session = context.read<Session>();
    try {
      if (!_useOtp) {
        final pending = await session.login(_login.text.trim(), _password.text);
        if (pending != null && mounted) {
          push(context, EmailCodeScreen(email: pending['email']?.toString() ?? _login.text.trim(), devOtp: pending['dev_otp']?.toString()));
        }
      } else if (!_otpSent) {
        final r = asMap(await Api.post('/app/otp/send', {'phone': _login.text.trim(), 'role': 'astrologer'}));
        setState(() {
          _otpSent = true;
          _devOtp = r['dev_otp']?.toString();
        });
      } else {
        final r = asMap(await Api.post('/app/otp/verify', {'phone': _login.text.trim(), 'otp': _otp.text.trim(), 'role': 'astrologer'}));
        if (r['registered'] == false) {
          if (mounted) {
            showSnack(context, tr('No astrologer account with this number. Please register.'), error: true);
            push(context, RegisterScreen(phone: _login.text.trim()));
          }
        } else {
          await session.applyLogin(r);
        }
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _googleResult(Map<String, dynamic> r) {
    if (r['registered'] != false) return; // logged in: the app switches to the dashboard
    showSnack(context, tr('No astrologer account uses {email}. Please register.', {'email': r['email']}), error: true);
    push(context, RegisterScreen(email: r['email']?.toString(), name: r['name']?.toString()));
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<Session>().config;
    final password = config.loginEnabled('astrologer', 'email');
    final otp = config.loginEnabled('astrologer', 'mobile');
    final google = config.loginEnabled('astrologer', 'google');
    // Show the OTP form when password login is turned off.
    if (!password && otp && !_useOtp) _useOtp = true;
    if (!otp && _useOtp) _useOtp = false;
    return Scaffold(
      body: NightSky(
        wheelAlignment: const Alignment(0, -.62),
        wheelSize: 300,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 30, 24, 24), children: [
            const Center(child: BrandLogo(height: 74)),
            const SizedBox(height: 6),
            Center(child: Text(tr('ASTROLOGER PANEL'), style: TextStyle(color: AppColors.gold, letterSpacing: 4, fontSize: 12, fontWeight: FontWeight.w600))),
            const SizedBox(height: 60),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('Welcome back'), style: AppText.display(size: 24)),
                Text(tr('Login to manage your consultations and earnings'), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 16),
                if (password && otp) ...[
                  SegmentTabs(
                    padding: EdgeInsets.zero,
                    labels: const ['Password', 'OTP'],
                    index: _useOtp ? 1 : 0,
                    onChanged: (i) => setState(() {
                      _useOtp = i == 1;
                      _otpSent = false;
                    }),
                  ),
                  const SizedBox(height: 14),
                ],
                if (password || otp) ...[
                  TextField(
                    controller: _login,
                    keyboardType: _useOtp ? TextInputType.phone : TextInputType.emailAddress,
                    inputFormatters: _useOtp ? [FilteringTextInputFormatter.digitsOnly] : null,
                    decoration: InputDecoration(
                      hintText: tr(_useOtp ? 'Mobile number' : 'Email or mobile number'),
                      prefixIcon: Icon(_useOtp ? Icons.phone_android : Icons.mail_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!_useOtp)
                    TextField(
                      controller: _password,
                      obscureText: _hide,
                      decoration: InputDecoration(
                        hintText: tr('Password'),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(onPressed: () => setState(() => _hide = !_hide), icon: Icon(_hide ? Icons.visibility_off : Icons.visibility)),
                      ),
                    )
                  else if (_otpSent) ...[
                    TextField(
                      controller: _otp,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(counterText: '', hintText: tr('6-digit OTP'), prefixIcon: const Icon(Icons.password)),
                    ),
                    if (_devOtp != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(tr('Test mode OTP: {otp}', {'otp': _devOtp}), style: const TextStyle(color: AppColors.muted, fontSize: 12))),
                  ],
                  const SizedBox(height: 18),
                  if (!_useOtp)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => push(context, ForgotPasswordScreen(email: _login.text.trim())),
                        child: Text(tr('Forgot password?'), style: TextStyle(color: AppColors.orange)),
                      ),
                    ),
                  GradientButton(_useOtp ? (_otpSent ? 'Verify & Login' : 'Send OTP') : 'Login', busy: _busy, onPressed: _submit),
                ],
                if (google) ...[
                  if (password || otp) const OrDivider(),
                  GoogleLoginButton(onResult: _googleResult),
                ],
              ]),
            ),
            const SizedBox(height: 22),
            Center(child: Text(tr('New to Astrovani?'), style: const TextStyle(color: Colors.white70))),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.gold, side: BorderSide(color: AppColors.gold)),
              onPressed: () => push(context, const RegisterScreen()),
              child: Text(tr('Register as Astrologer')),
            ),
            const SizedBox(height: 12),
            const Center(child: LanguageButton(light: true)),
          ]),
        ),
      ),
    );
  }
}
