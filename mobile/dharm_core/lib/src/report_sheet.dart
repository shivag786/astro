import 'package:flutter/material.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// "Report" sheet: users report an astrologer, astrologers report a user (the server knows which from the login).
/// With [contentType] ('post' / 'comment' / 'live_comment' / 'message') and [contentId] it reports that content and its writer.
/// The admin reviews it under Admin → Reports. Returns true when the report was sent.
Future<bool> showReportSheet(BuildContext context, {int targetId = 0, required String name, int? conversationId, String? contentType, int? contentId}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: _ReportSheet(targetId: targetId, name: name, conversationId: conversationId, contentType: contentType, contentId: contentId),
    ),
  );
  return sent == true;
}

class _ReportSheet extends StatefulWidget {
  final int targetId;
  final String name;
  final int? conversationId;
  final String? contentType;
  final int? contentId;

  const _ReportSheet({required this.targetId, required this.name, this.conversationId, this.contentType, this.contentId});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  List<Map<String, dynamic>> _reasons = [];
  String? _reason;
  final _details = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.get('/app/report/reasons').then((r) {
      if (mounted) setState(() => _reasons = asMapList(asMap(r)['items']));
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_reason == null) {
      showSnack(context, tr('Please choose a reason'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('/app/report', {
        'target_id': widget.targetId,
        'reason': _reason,
        'details': _details.text.trim(),
        if (widget.conversationId != null) 'conversation_id': widget.conversationId,
        if (widget.contentType != null) 'content_type': widget.contentType,
        if (widget.contentId != null) 'content_id': widget.contentId,
      }));
      if (!mounted) return;
      Navigator.pop(context, true);
      showSnack(context, tr(r['message']?.toString() ?? 'Thank you. Our team will review this report.'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              widget.contentType == null
                  ? tr('Report {name}', {'name': widget.name})
                  : tr(switch (widget.contentType) { 'post' => 'Report post', 'comment' => 'Report comment', _ => 'Report message' }),
              style: AppText.display(size: 21)),
          const SizedBox(height: 4),
          Text(tr('Tell us what went wrong. Your report is private — {name} will not see who reported them.', {'name': widget.name}),
              style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 12),
          if (_reasons.isEmpty) const SkeletonList(count: 3, itemHeight: 44, avatar: false, padding: EdgeInsets.symmetric(vertical: 8)),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v),
            child: Column(children: [
              for (final r in _reasons)
                RadioListTile<String>(value: r['key'].toString(), title: Text(tr(r['label'].toString())), dense: true, contentPadding: EdgeInsets.zero),
            ]),
          ),
          TextField(
            controller: _details,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(hintText: tr('What happened? (optional, required for "Something else")')),
          ),
          const SizedBox(height: 6),
          GradientButton('Submit report', icon: Icons.flag_outlined, busy: _busy, onPressed: _submit),
        ]),
      ),
    );
  }
}
