import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'motion.dart';
import 'models.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

/// What to do after a login from one of these screens. Default: back to the app's first screen.
typedef AfterLogin = void Function(BuildContext context);

void _popToRoot(BuildContext context) => Navigator.of(context).popUntil((r) => r.isFirst);

/// "Verify your email": 6-digit code sent to [email]; on success the person is logged in.
class EmailCodeScreen extends StatefulWidget {
  final String email;
  final String? devOtp;
  final AfterLogin? onLoggedIn;

  const EmailCodeScreen({super.key, required this.email, this.devOtp, this.onLoggedIn});

  @override
  State<EmailCodeScreen> createState() => _EmailCodeScreenState();
}

class _EmailCodeScreenState extends State<EmailCodeScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _devOtp;
  int _left = 30;
  Timer? _t;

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
    _code.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    final session = context.read<Session>();
    try {
      final r = asMap(await Api.post('/app/email/send-code', {'email': widget.email, 'role': session.role, 'purpose': 'verify'}));
      if (!mounted) return;
      setState(() => _devOtp = r['dev_otp']?.toString() ?? _devOtp);
      _tick();
      showSnack(context, tr('Code sent again'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != 6) {
      showSnack(context, tr('Please enter the 6-digit code'), error: true);
      return;
    }
    setState(() => _busy = true);
    final session = context.read<Session>();
    try {
      final r = asMap(await Api.post('/app/email/verify', {'email': widget.email, 'role': session.role, 'code': _code.text}));
      await session.applyLogin(r);
      if (mounted) (widget.onLoggedIn ?? _popToRoot)(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Verify your email'))),
      body: ListView(padding: const EdgeInsets.all(22), children: [
        Icon(Icons.mark_email_unread_outlined, size: 56, color: AppColors.gold),
        const SizedBox(height: 12),
        Text(tr('We have sent a 6-digit code to'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        Text(widget.email, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 4),
        Text(tr('Check your spam folder if you do not see it.'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 20),
        _CodeField(controller: _code, onComplete: _verify),
        if (_devOtp != null) _TestCode(_devOtp!),
        const SizedBox(height: 20),
        GradientButton('Verify & Continue', busy: _busy, onPressed: _verify),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: _left > 0 ? null : _resend,
            child: Text(_left > 0 ? tr('Resend code in {s}s', {'s': '$_left'}) : tr('Resend code')),
          ),
        ),
      ]),
    );
  }
}

/// "Forgot password": email → code → new password. Logs in when done and signs out other devices.
class ForgotPasswordScreen extends StatefulWidget {
  final String? email;
  final AfterLogin? onLoggedIn;

  const ForgotPasswordScreen({super.key, this.email, this.onLoggedIn});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email?.contains('@') == true ? widget.email : '');
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  bool _hide = true;
  String? _devOtp;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showSnack(context, tr('Please enter a valid email address'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/email/send-code', {'email': email, 'role': context.read<Session>().role, 'purpose': 'reset'}));
      if (!mounted) return;
      setState(() {
        _sent = true;
        _devOtp = r['dev_otp']?.toString();
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_code.text.length != 6) {
      showSnack(context, tr('Please enter the 6-digit code'), error: true);
      return;
    }
    if (_password.text.length < 6) {
      showSnack(context, tr('Password must be at least 6 characters'), error: true);
      return;
    }
    if (_password.text != _confirm.text) {
      showSnack(context, tr('Passwords do not match'), error: true);
      return;
    }
    setState(() => _busy = true);
    final session = context.read<Session>();
    try {
      final r = asMap(await Api.post('/app/password/reset', {
        'email': _email.text.trim(),
        'role': session.role,
        'code': _code.text,
        'password': _password.text,
      }));
      await session.applyLogin(r);
      if (!mounted) return;
      showSnack(context, tr('Password changed. You are now logged in.'));
      (widget.onLoggedIn ?? _popToRoot)(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Forgot password'))),
      body: ListView(padding: const EdgeInsets.all(22), children: [
        Icon(Icons.lock_reset, size: 56, color: AppColors.gold),
        const SizedBox(height: 12),
        Text(
          tr(_sent
              ? 'If an account uses this email, we have sent it a 6-digit code. Enter it with your new password.'
              : 'Enter the email of your account and we will send you a code to set a new password.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _email,
          enabled: !_sent,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(hintText: tr('Email address'), prefixIcon: const Icon(Icons.mail_outline)),
        ),
        if (_sent) ...[
          const SizedBox(height: 16),
          _CodeField(controller: _code),
          if (_devOtp != null) _TestCode(_devOtp!),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            obscureText: _hide,
            decoration: InputDecoration(
              hintText: tr('New password'),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(onPressed: () => setState(() => _hide = !_hide), icon: Icon(_hide ? Icons.visibility_off : Icons.visibility)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
              controller: _confirm, obscureText: _hide, decoration: InputDecoration(hintText: tr('Confirm new password'), prefixIcon: const Icon(Icons.lock_outline))),
        ],
        const SizedBox(height: 22),
        GradientButton(_sent ? 'Set New Password' : 'Send Code', busy: _busy, onPressed: _sent ? _reset : _send),
        if (_sent)
          Center(
            child: TextButton(
              onPressed: _busy ? null : () => setState(() => _sent = false),
              child: Text(tr('Use a different email')),
            ),
          ),
      ]),
    );
  }
}

/// "Devices & sessions": where this account is logged in, with log out per device or everywhere else.
class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async => asMapList(asMap(await Api.get('/app/sessions'))['items']);

  void _reload() => setState(() => _future = _load());

  Future<bool> _confirm(String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(title)),
        content: Text(tr(message)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Log out'), style: const TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _revoke(Map<String, dynamic> s) async {
    final current = s['current'] == true;
    if (!await _confirm(current ? 'Log out of this device?' : 'Log out this device?',
        current ? 'You will need to log in again on this phone.' : 'That device will need to log in again.')) {
      return;
    }
    if (!mounted) return;
    final session = context.read<Session>();
    try {
      if (current) {
        await session.logout();
        if (mounted) _popToRoot(context);
        return;
      }
      await Api.post('/app/sessions/${s['id']}/revoke');
      if (mounted) showSnack(context, tr('Device logged out'));
      _reload();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _revokeOthers() async {
    if (!await _confirm('Log out all other devices?', 'Every other phone or tablet using this account will need to log in again.')) return;
    try {
      await Api.post('/app/sessions/revoke-others');
      if (mounted) showSnack(context, tr('Other devices logged out'));
      _reload();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  static String _ago(DateTime? d) {
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 5) return tr('Active now');
    if (diff.inHours < 1) return tr('{n} min ago', {'n': '${diff.inMinutes}'});
    if (diff.inDays < 1) return tr('{n} hours ago', {'n': '${diff.inHours}'});
    return tr('{n} days ago', {'n': '${diff.inDays}'});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Devices & sessions'))),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(children: [ErrorView(message: snap.error.toString(), onRetry: _reload)]);
            }
            if (!snap.hasData) return const SkeletonList();
            final items = snap.data!;
            final others = items.where((s) => s['current'] != true).length;
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(tr('You are logged in on these devices. Log out any device you do not recognise.'), style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              for (final s in items)
                AstroCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: (s['current'] == true ? AppColors.green : AppColors.info).withAlpha(24), shape: BoxShape.circle),
                      child: Icon(Icons.smartphone, color: s['current'] == true ? AppColors.green : AppColors.info),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s['device']?.toString() ?? tr('Unknown device'),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          s['current'] == true ? tr('This device') : _ago(asDate(s['last_used_at'])),
                          style: TextStyle(
                              color: s['current'] == true ? AppColors.green : AppColors.muted, fontSize: 12, fontWeight: s['current'] == true ? FontWeight.w600 : null),
                        ),
                        if ((s['ip'] ?? '').toString().isNotEmpty) Text('IP ${s['ip']}', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                      ]),
                    ),
                    TextButton(onPressed: () => _revoke(s), child: Text(tr('Log out'), style: const TextStyle(color: AppColors.danger))),
                  ]),
                ),
              if (others > 0) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger), minimumSize: const Size.fromHeight(48)),
                  onPressed: _revokeOthers,
                  icon: const Icon(Icons.logout),
                  label: Text(tr('Log out all other devices')),
                ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}

/// Asks the person to type DELETE, deletes the account on the server and logs out.
Future<void> confirmDeleteAccount(BuildContext context, {String? message, VoidCallback? onDeleted}) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setLocal) => AlertDialog(
        title: Text(tr('Delete account?')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(message ?? 'Your account and its data will be permanently deleted. This cannot be undone.')),
          const SizedBox(height: 14),
          Text(tr('Type DELETE to confirm'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 6),
          TextField(
              controller: c,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setLocal(() {}),
              decoration: const InputDecoration(hintText: 'DELETE')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancel'))),
          TextButton(
            onPressed: c.text.trim().toUpperCase() == 'DELETE' ? () => Navigator.pop(d, true) : null,
            child: Text(tr('Delete forever'), style: TextStyle(color: c.text.trim().toUpperCase() == 'DELETE' ? AppColors.danger : AppColors.muted)),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final session = context.read<Session>();
  try {
    await Api.post('/app/account/delete', {'confirm': 'DELETE'});
    onDeleted?.call();
    await session.logout();
    if (context.mounted) showSnack(context, tr('Your account has been deleted'));
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  }
}

/// White "Continue with Google" button. [onResult] gets the server answer (see [Session.googleSignIn]).
class GoogleLoginButton extends StatefulWidget {
  final void Function(Map<String, dynamic> result) onResult;

  const GoogleLoginButton({super.key, required this.onResult});

  @override
  State<GoogleLoginButton> createState() => _GoogleLoginButtonState();
}

class _GoogleLoginButtonState extends State<GoogleLoginButton> {
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    try {
      final r = await context.read<Session>().googleSignIn();
      if (r != null && mounted) widget.onResult(r);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: _busy ? null : _go,
      child: _busy
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
          : Row(mainAxisSize: MainAxisSize.min, children: [
              const Text('G', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
              const SizedBox(width: 10),
              Text(tr('Continue with Google'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            ]),
    );
  }
}

/// "──── or ────" between login options.
class OrDivider extends StatelessWidget {
  final Color color;

  const OrDivider({super.key, this.color = AppColors.muted});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(children: [
          Expanded(child: Divider(color: color.withAlpha(90))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(tr('or'), style: TextStyle(color: color, fontSize: 12.5))),
          Expanded(child: Divider(color: color.withAlpha(90))),
        ]),
      );
}

class _CodeField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback? onComplete;

  const _CodeField({required this.controller, this.onComplete});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        maxLength: 6,
        textAlign: TextAlign.center,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 24, letterSpacing: 10, fontWeight: FontWeight.w700),
        decoration: const InputDecoration(counterText: '', hintText: '------', prefixIcon: Icon(Icons.password)),
        onChanged: (v) {
          if (v.length == 6) onComplete?.call();
        },
      );
}

class _TestCode extends StatelessWidget {
  final String code;

  const _TestCode(this.code);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(tr('Test mode code: {otp}', {'otp': code}), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      );
}
