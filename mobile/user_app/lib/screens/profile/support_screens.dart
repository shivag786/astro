import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../actions.dart';
import '../../widgets/page.dart';

/// Policy / information page from Admin → App Settings (terms, privacy, refund, about, faq).
class PageScreen extends StatelessWidget {
  final String pageKey;

  const PageScreen(this.pageKey, {super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/pages/$pageKey'),
      builder: (context, d, _) {
        final body = (d['body'] ?? '').toString();
        return AstroPage(
          title: d['title'].toString(),
          actions: const [],
          content: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: AstroCard(
                padding: const EdgeInsets.all(18),
                child: body.isEmpty
                    ? Text(tr('This page will be updated soon.'), style: const TextStyle(color: AppColors.muted))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (d['updated_at'] != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(tr('Last updated {date}', {'date': fullDate(asDate(d['updated_at']))}),
                                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                          ),
                        for (final para in body.split(RegExp(r'\n\s*\n')))
                          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(para.trim(), style: const TextStyle(height: 1.6, fontSize: 14))),
                      ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "Help & Support": contact, raise a complaint, FAQs, my tickets.
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final phone = context.read<Session>().config.supportPhone;
    return AstroPage(
      title: 'Help & Support',
      subtitle: 'We are here to help you 24×7.',
      actions: const [],
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: AstroCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              if (phone.isNotEmpty)
                MenuRow(icon: Icons.call_outlined, color: AppColors.green, title: 'Contact Us', subtitle: phone, onTap: () => openExternal(context, 'tel:$phone')),
              if (phone.isNotEmpty)
                MenuRow(
                    icon: Icons.chat_outlined,
                    color: AppColors.green,
                    title: 'WhatsApp Support',
                    subtitle: 'Chat with our support team',
                    onTap: () => openExternal(context, 'https://wa.me/${phone.replaceAll(RegExp(r'\D'), '')}')),
              MenuRow(
                  icon: Icons.report_outlined,
                  color: AppColors.orange,
                  title: 'Raise a Complaint',
                  subtitle: 'Report an issue or share your feedback',
                  onTap: () => push(context, const RaiseComplaintScreen())),
              MenuRow(
                  icon: Icons.confirmation_number_outlined,
                  color: AppColors.info,
                  title: 'My Tickets',
                  subtitle: 'Status of your complaints',
                  onTap: () => push(context, const MyTicketsScreen())),
              MenuRow(
                  icon: Icons.help_outline,
                  color: AppColors.violet,
                  title: 'FAQs',
                  subtitle: 'Find answers to commonly asked questions',
                  onTap: () => push(context, const FaqScreen())),
              MenuRow(
                  icon: Icons.gavel_outlined,
                  color: AppColors.muted,
                  title: 'Legal & policies',
                  subtitle: 'Terms, privacy, refunds, shipping and more',
                  onTap: () => push(context, const LegalPagesScreen())),
            ]),
          ),
        ),
      ],
    );
  }
}

class RaiseComplaintScreen extends StatefulWidget {
  final String? subject;

  const RaiseComplaintScreen({super.key, this.subject});

  @override
  State<RaiseComplaintScreen> createState() => _RaiseComplaintScreenState();
}

class _RaiseComplaintScreenState extends State<RaiseComplaintScreen> {
  late final _subject = TextEditingController(text: widget.subject);
  final _message = TextEditingController();
  String _priority = 'medium';
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      await Api.post('/app/support', {'subject': _subject.text.trim(), 'message': _message.text.trim(), 'priority': _priority});
      if (!mounted) return;
      showSnack(context, tr('Thank you! Our team will get back to you soon.'));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AstroPage(
      title: 'Raise a Complaint',
      subtitle: 'Tell us what went wrong. We usually reply within a few hours.',
      actions: const [],
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(children: [
            TextField(controller: _subject, decoration: InputDecoration(labelText: tr('Subject'))),
            const SizedBox(height: 12),
            TextField(controller: _message, maxLines: 6, decoration: InputDecoration(labelText: tr('Describe your issue'), alignLabelWithHint: true)),
            const SizedBox(height: 12),
            Row(children: [
              Text(tr('Priority'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 12),
              for (final p in ['low', 'medium', 'high'])
                Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(tr(p[0].toUpperCase() + p.substring(1))), selected: _priority == p, onSelected: (_) => setState(() => _priority = p))),
            ]),
          ]),
        ),
      ],
      bottom: GradientButton('Submit', icon: Icons.send, busy: _busy, onPressed: _send),
    );
  }
}

class MyTicketsScreen extends StatelessWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/support'),
      builder: (context, d, reload) => AstroPage(
        title: 'My Tickets',
        actions: const [],
        onRefresh: reload,
        content: [
          const SizedBox(height: 12),
          if (asMapList(d['items']).isEmpty) const EmptyView(icon: Icons.confirmation_number_outlined, title: 'No tickets yet'),
          for (final t in asMapList(d['items']))
            AstroCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(t['subject'].toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
                  StatusPill(t['status'] == 'resolved' || t['status'] == 'closed' ? 'completed' : 'pending', label: t['status'].toString().replaceAll('_', ' ')),
                ]),
                Text(dateTimeLabel(asDate(t['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                const SizedBox(height: 6),
                Text(t['message'].toString(), style: const TextStyle(fontSize: 13)),
                if ((t['admin_reply'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  NoteBox(kind: 'success', title: 'Support reply', text: t['admin_reply'].toString()),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}

/// FAQs from Admin → App Content → FAQs: search, grouped by category, tap to expand.
class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  Map<String, dynamic>? _d;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/faqs'));
      if (mounted) setState(() => _d = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final q = _q.trim().toLowerCase();
    final groups = <Map<String, dynamic>>[];
    for (final g in d == null ? const <Map<String, dynamic>>[] : asMapList(d['groups'])) {
      final items = asMapList(g['items']).where((i) => q.isEmpty || '${i['question']} ${i['answer']}'.toLowerCase().contains(q)).toList();
      if (items.isNotEmpty) groups.add({'category': g['category'], 'items': items});
    }
    final page = (d?['page'] ?? '').toString().trim();
    return AstroPage(
      title: 'FAQs',
      subtitle: 'Answers to the questions we hear most.',
      actions: const [],
      content: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: TypingSearchBar(hints: const ['refund', 'wallet', 'receipt', 'birth details', 'delete account'], onChanged: (v) => setState(() => _q = v)),
        ),
        if (d == null)
          LoadingOrError(
              error: _error,
              onRetry: () {
                setState(() => _error = null);
                _load();
              })
        else if (groups.isEmpty && page.isEmpty)
          EmptyView(icon: Icons.help_outline, title: q.isEmpty ? 'No FAQs yet' : 'No matching questions', subtitle: 'Contact support and we will help you.')
        else ...[
          for (final g in groups) ...[
            AstroSection(g['category'].toString()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AstroCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, f) in (g['items'] as List<Map<String, dynamic>>).indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        title: Text(f['question']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        expandedAlignment: Alignment.centerLeft,
                        children: [Text(f['answer']?.toString() ?? '', style: const TextStyle(height: 1.55, color: AppColors.muted))],
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ],
          if (page.isNotEmpty && q.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: AstroCard(padding: const EdgeInsets.all(16), child: Text(page, style: const TextStyle(height: 1.6))),
            ),
        ],
      ],
    );
  }
}

/// Every published legal page (Admin → App Content → Legal pages).
class LegalPagesScreen extends StatelessWidget {
  const LegalPagesScreen({super.key});

  static const _icons = {
    'terms': Icons.description_outlined,
    'privacy': Icons.privacy_tip_outlined,
    'refund': Icons.replay,
    'shipping': Icons.local_shipping_outlined,
    'disclaimer': Icons.info_outline,
    'guidelines': Icons.groups_outlined,
    'about': Icons.temple_hindu_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Loader(
      load: () => Api.get('/app/pages'),
      builder: (context, d, reload) {
        final items = asMapList(d['items']);
        return AstroPage(
          title: 'Legal &',
          titleAccent: 'policies',
          actions: const [],
          onRefresh: reload,
          content: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: items.isEmpty
                  ? const EmptyView(icon: Icons.description_outlined, title: 'Coming soon')
                  : AstroCard(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        for (final p in items)
                          MenuRow(
                            icon: _icons[p['key']] ?? Icons.description_outlined,
                            color: AppColors.info,
                            title: p['title'].toString(),
                            subtitle: p['updated_at'] != null ? tr('Updated {date}', {'date': shortTime(asDate(p['updated_at']))}) : null,
                            onTap: () => push(context, PageScreen(p['key'].toString())),
                          ),
                      ]),
                    ),
            ),
          ],
        );
      },
    );
  }
}
