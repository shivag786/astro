import 'dart:io';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../widgets.dart';

/// Registration data collected over the three steps.
class _Reg {
  final Map<String, String> fields = {};
  Set<String> skills = {};
  Set<String> languages = {'Hindi'};
  final Map<String, String> files = {}; // doc key -> local path
}

class _StepBar extends StatelessWidget {
  final int step;

  const _StepBar(this.step);

  @override
  Widget build(BuildContext context) {
    const labels = ['Basic Info', 'Professional', 'Documents'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(children: [
        for (var i = 0; i < 3; i++) ...[
          Column(children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: i <= step ? AppColors.orange : AppColors.line,
              child: i < step
                  ? const Icon(Icons.check, size: 15, color: Colors.white)
                  : Text('${i + 1}', style: TextStyle(fontSize: 12, color: i <= step ? Colors.white : AppColors.muted)),
            ),
            const SizedBox(height: 3),
            Text(tr(labels[i]), style: TextStyle(fontSize: 10.5, color: i <= step ? AppColors.orange : AppColors.muted)),
          ]),
          if (i < 2) Expanded(child: Container(height: 2, margin: const EdgeInsets.only(bottom: 16), color: i < step ? AppColors.orange : AppColors.line)),
        ],
      ]),
    );
  }
}

/// Step 1 – "Join as Astrologer".
class RegisterScreen extends StatefulWidget {
  final String? phone;
  final String? email;
  final String? name;

  const RegisterScreen({super.key, this.phone, this.email, this.name});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _reg = _Reg();
  late final _c = {
    'name': TextEditingController(text: widget.name),
    'phone': TextEditingController(text: widget.phone),
    'email': TextEditingController(text: widget.email),
    'password': TextEditingController(),
  };
  bool _agree = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    final v = {for (final e in _c.entries) e.key: e.value.text.trim()};
    if (v.values.any((x) => x.isEmpty)) {
      showSnack(context, tr('Please fill all the fields'), error: true);
      return;
    }
    if (v['password']!.length < 6) {
      showSnack(context, tr('Password must be at least 6 characters'), error: true);
      return;
    }
    if (!_agree) {
      showSnack(context, tr('Please accept the terms to continue'), error: true);
      return;
    }
    _reg.fields.addAll(v);
    push(context, _ProfessionalScreen(reg: _reg));
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String k, String label, IconData icon, {TextInputType? type, bool obscure = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(controller: _c[k], keyboardType: type, obscureText: obscure, decoration: InputDecoration(labelText: tr(label), prefixIcon: Icon(icon))),
        );
    return PanditPage(
      title: 'Join as',
      titleAccent: 'Astrologer',
      subtitle: 'Share your knowledge and guide millions of seekers.',
      content: [
        const _StepBar(0),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(children: [
            field('name', 'Full Name', Icons.person_outline),
            field('phone', 'Mobile Number', Icons.phone_android, type: TextInputType.phone),
            field('email', 'Email Address', Icons.mail_outline, type: TextInputType.emailAddress),
            field('password', 'Password', Icons.lock_outline, obscure: true),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _agree,
              onChanged: (v) => setState(() => _agree = v ?? false),
              title: Text(tr('I agree to the Terms & Conditions and Privacy Policy'), style: const TextStyle(fontSize: 13)),
            ),
          ]),
        ),
      ],
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        GradientButton('Next', trailingIcon: Icons.arrow_forward, onPressed: _next),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Already have an account? Login'))),
      ]),
    );
  }
}

/// Step 2 – "Personal & Professional Details".
class _ProfessionalScreen extends StatefulWidget {
  final _Reg reg;

  const _ProfessionalScreen({required this.reg});

  @override
  State<_ProfessionalScreen> createState() => _ProfessionalScreenState();
}

class _ProfessionalScreenState extends State<_ProfessionalScreen> {
  final _exp = TextEditingController();
  final _city = TextEditingController();
  final _bio = TextEditingController();
  final _chat = TextEditingController(text: '20');
  final _audio = TextEditingController(text: '25');
  final _video = TextEditingController(text: '30');
  String _gender = 'male';
  DateTime? _dob;
  String? _photo;

  @override
  void dispose() {
    for (final c in [_exp, _city, _bio, _chat, _audio, _video]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    final r = widget.reg;
    if (_exp.text.trim().isEmpty || r.skills.isEmpty || r.languages.isEmpty) {
      showSnack(context, tr('Please add your experience, specializations and languages'), error: true);
      return;
    }
    r.fields.addAll({
      'gender': _gender,
      'city': _city.text.trim(),
      'experience_years': _exp.text.trim(),
      'bio': _bio.text.trim(),
      'short_bio': r.skills.take(2).join(' & '),
      'chat_rate': _chat.text.trim(),
      'audio_rate': _audio.text.trim(),
      'call_rate': _video.text.trim(),
      if (_dob != null) 'birth_date': DateFormat('yyyy-MM-dd').format(_dob!),
    });
    if (_photo != null) r.files['profile_photo'] = _photo!;
    push(context, _DocumentsScreen(reg: r));
  }

  @override
  Widget build(BuildContext context) {
    final cfg = context.read<Session>().config;
    final r = widget.reg;
    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 6), child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w700)));
    return PanditPage(
      title: 'Personal & Professional',
      titleAccent: 'Details',
      subtitle: 'Step 2 of 3',
      content: [
        const _StepBar(1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: GestureDetector(
                onTap: () async {
                  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 900, imageQuality: 85);
                  if (x != null) setState(() => _photo = x.path);
                },
                child: Column(children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.soft,
                    backgroundImage: _photo == null ? null : ResizeImage(FileImage(File(_photo!)), width: 300),
                    child: _photo == null ? Icon(Icons.add_a_photo_outlined, color: AppColors.orange, size: 30) : null,
                  ),
                  const SizedBox(height: 4),
                  Text(tr('Profile Photo'), style: TextStyle(color: AppColors.orange, fontSize: 12.5)),
                ]),
              ),
            ),
            label('Gender'),
            Wrap(spacing: 8, children: [
              for (final g in ['male', 'female', 'other'])
                ChoiceChip(label: Text(tr(g[0].toUpperCase() + g.substring(1))), selected: _gender == g, onSelected: (_) => setState(() => _gender = g))
            ]),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  label('Date of Birth'),
                  InkWell(
                    onTap: () async {
                      final d = await showDatePicker(context: context, firstDate: DateTime(1940), lastDate: DateTime.now(), initialDate: _dob ?? DateTime(1985));
                      if (d != null) setState(() => _dob = d);
                    },
                    child: InputDecorator(decoration: const InputDecoration(isDense: true), child: Text(_dob == null ? '—' : DateFormat('d MMM yyyy').format(_dob!))),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                label('Experience (Years)'),
                TextField(controller: _exp, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true))
              ])),
            ]),
            label('City'),
            TextField(controller: _city, decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.place_outlined))),
            label('Specializations'),
            ChipPicker(options: cfg.skills, selected: r.skills, onChanged: (v) => setState(() => r.skills = v)),
            label('Languages'),
            ChipPicker(options: cfg.languages, selected: r.languages, onChanged: (v) => setState(() => r.languages = v)),
            label('About Me'),
            TextField(controller: _bio, maxLines: 4, decoration: InputDecoration(hintText: tr('Write about your experience, qualifications and approach…'))),
            label('Consultation Charges (₹ / min)'),
            Row(children: [
              Expanded(child: TextField(controller: _chat, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Chat'), isDense: true))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _audio, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Audio'), isDense: true))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _video, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Video'), isDense: true))),
            ]),
          ]),
        ),
      ],
      bottom: GradientButton('Next', trailingIcon: Icons.arrow_forward, onPressed: _next),
    );
  }
}

/// Step 3 – "Upload Verification Documents" → submit.
class _DocumentsScreen extends StatefulWidget {
  final _Reg reg;

  const _DocumentsScreen({required this.reg});

  @override
  State<_DocumentsScreen> createState() => _DocumentsScreenState();
}

const docSlots = [
  ('id_proof', 'Government ID Proof', 'Aadhaar, PAN, Passport', Icons.badge_outlined, true),
  ('certificate', 'Certificate / Degree', 'Astrology certificate (optional)', Icons.school_outlined, false),
  ('experience_proof', 'Experience Proof (Optional)', 'Any proof of experience', Icons.work_history_outlined, false),
];

class _DocumentsScreenState extends State<_DocumentsScreen> {
  bool _busy = false;

  Future<void> _pick(String key) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1800, imageQuality: 85);
    if (x != null) setState(() => widget.reg.files[key] = x.path);
  }

  Future<void> _submit() async {
    final r = widget.reg;
    if (!r.files.containsKey('id_proof')) {
      showSnack(context, tr('Please upload your Government ID proof'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final res = asMap(await Api.upload('/app/pandit/register',
          fields: {
            ...r.fields,
            'skills': r.skills.join(','),
            'languages': r.languages.join(','),
            'accept_terms': '1',
          },
          files: r.files));
      if (!mounted) return;
      await context.read<Session>().applyLogin(res);
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = widget.reg.files;
    return PanditPage(
      title: 'Upload Verification',
      titleAccent: 'Documents',
      subtitle: 'Step 3 of 3 – your documents are kept private and used only for verification.',
      content: [
        const _StepBar(2),
        for (final (key, title, sub, icon, required) in docSlots)
          AstroCard(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(children: [
              CircleAvatar(backgroundColor: AppColors.soft, child: Icon(icon, color: AppColors.orange)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${tr(title)}${required ? ' *' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(tr(sub), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              files.containsKey(key)
                  ? const StatusPill('verified', label: 'Added')
                  : OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)), onPressed: () => _pick(key), child: Text(tr('Upload'))),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: NoteBox(text: 'Accepted formats: JPG, PNG or WEBP photos of the document. Make sure all details are clearly readable.'),
        ),
      ],
      bottom: GradientButton('Submit for Verification', icon: Icons.verified_user_outlined, busy: _busy, onPressed: _submit),
    );
  }
}

/// "Verification Status" (Under Review / Rejected with reason, documents list).
class VerificationScreen extends StatelessWidget {
  const VerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/pandit/verification'),
      builder: (context, d, reload) {
        final rejected = d['status'] == 'rejected';
        return PanditPage(
          title: 'Verification',
          titleAccent: 'Status',
          showBack: false,
          onRefresh: () async {
            await reload();
            if (context.mounted) await context.read<Session>().refreshMe();
          },
          actions: [HeaderIcon(icon: Icons.logout, onTap: () => context.read<Session>().logout())],
          content: [
            const SizedBox(height: 24),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(shape: BoxShape.circle, color: (rejected ? AppColors.danger : AppColors.orange).withAlpha(24)),
                child: Icon(rejected ? Icons.error_outline : Icons.hourglass_top_rounded, size: 48, color: rejected ? AppColors.danger : AppColors.orange),
              ),
            ),
            const SizedBox(height: 14),
            Center(child: Text(tr(rejected ? 'Verification Rejected' : 'Under Review'), style: AppText.display(size: 24))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 6),
              child: Text(
                rejected
                    ? (d['reject_reason'] ?? tr('Please upload your documents again.')).toString()
                    : tr('Your documents are being verified by our team. This may take 1-3 business days.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.4),
              ),
            ),
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: EdgeInsets.zero,
              child: Column(children: [
                ListTile(
                    leading: Icon(Icons.person_outline, color: AppColors.orange),
                    title: Text(tr('Personal Details')),
                    trailing: const StatusPill('verified', label: 'Verified')),
                for (final doc in asMapList(d['documents']))
                  ListTile(
                    leading: Icon(Icons.description_outlined, color: AppColors.orange),
                    title: Text(tr(doc['label'].toString())),
                    trailing: StatusPill(
                      switch (doc['status']) { 'verified' => 'verified', 'rejected' => 'rejected', 'missing' => 'cancelled', _ => 'pending' },
                      label: switch (doc['status']) { 'verified' => 'Verified', 'rejected' => 'Rejected', 'missing' => 'Not uploaded', _ => 'Under Review' },
                    ),
                  ),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: NoteBox(kind: 'note', text: 'We will notify you once the verification is complete. Pull down to refresh the status.'),
            ),
          ],
          bottom: rejected
              ? GradientButton('Upload Documents Again', icon: Icons.upload_file, onPressed: () async {
                  final files = <String, String>{};
                  for (final (key, _, _, _, _) in docSlots) {
                    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1800, imageQuality: 85);
                    if (x == null) break;
                    files[key] = x.path;
                  }
                  if (files.isEmpty) return;
                  try {
                    await Api.upload('/app/pandit/documents', files: files);
                    reload();
                  } on ApiException catch (e) {
                    if (context.mounted) showSnack(context, e.message, error: true);
                  }
                })
              : null,
        );
      },
    );
  }
}
