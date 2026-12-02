import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'gifts.dart';
import 'i18n.dart';
import 'lifecycle.dart';
import 'models.dart';
import 'motion.dart';
import 'report_sheet.dart';
import 'safety.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

/// Live counters reported by [LiveChatPanel] on every refresh.
class LiveStats {
  final int viewers;
  final int likes;
  final double giftsTotal;
  final bool commentsEnabled;
  final bool muted;

  const LiveStats({this.viewers = 0, this.likes = 0, this.giftsTotal = 0, this.commentsEnabled = true, this.muted = false});
}

/// Real-time comment stream for a live session (polls `after_id`): comments, gifts (gold bubbles + [onGift] animation),
/// floating reactions ([onReaction]), messages removed by the host / admin, and long-press actions:
/// the host deletes, mutes or blocks a viewer; viewers report a message.
/// [overlay] = white text over video; otherwise a normal light list.
class LiveChatPanel extends StatefulWidget {
  final int sessionId;
  final bool overlay;
  final bool isHost;
  final void Function(int viewers)? onViewers;
  final ValueChanged<LiveStats>? onStats;
  final VoidCallback? onEnded;
  final ValueChanged<String>? onReaction;
  final ValueChanged<LiveComment>? onGift;

  /// Reaction emojis viewers can tap (empty: no reaction bar).
  final List<String> reactions;
  final Widget? trailingAction; // e.g. donate button
  final Widget? leadingAction; // e.g. gift button

  const LiveChatPanel({
    super.key,
    required this.sessionId,
    this.overlay = false,
    this.isHost = false,
    this.onViewers,
    this.onStats,
    this.onEnded,
    this.onReaction,
    this.onGift,
    this.reactions = const [],
    this.trailingAction,
    this.leadingAction,
  });

  @override
  State<LiveChatPanel> createState() => LiveChatPanelState();
}

class LiveChatPanelState extends State<LiveChatPanel> {
  final _input = TextEditingController();
  final List<LiveComment> _items = [];
  PollTimer? _timer;
  bool _polling = false;
  bool _sending = false;
  bool _ended = false;
  bool _commentsEnabled = true;
  bool _muted = false;
  int _lastId = 0;
  bool _firstLoad = true;

  @override
  void initState() {
    super.initState();
    _fetch();
    final ms = context.read<Session>().config.livePollMs;
    _timer = PollTimer(Duration(milliseconds: ms), () => _fetch());
  }

  @override
  void dispose() {
    _timer?.dispose();
    _input.dispose();
    super.dispose();
  }

  /// Refresh now (e.g. right after sending a gift).
  Future<void> refresh() => _fetch();

  Future<void> _fetch() async {
    if (_polling) return;
    _polling = true;
    try {
      final r = asMap(await Api.get('/app/live/${widget.sessionId}/comments', query: {'after_id': _lastId}));
      if (!mounted) return;
      final incoming = asMapList(r['comments']).map(LiveComment.fromJson).toList();
      final removed = (r['removed'] as List? ?? const []).map(asInt).toSet();
      final first = _firstLoad;
      _firstLoad = false;
      final known = _items.map((e) => e.id).toSet();
      final fresh = incoming.where((c) => !known.contains(c.id)).toList();
      for (final c in fresh) {
        if (c.id > _lastId) _lastId = c.id;
        if (first) continue; // don't replay old reactions / gifts when opening the live
        if (c.kind == 'reaction' && !c.mine) widget.onReaction?.call(c.body);
        if (c.kind == 'gift' && !c.mine) widget.onGift?.call(c);
      }
      final latest = asInt(r['latest_id']);
      if (latest > _lastId) _lastId = latest;
      setState(() {
        _items.addAll(fresh.where((c) => c.kind != 'reaction'));
        if (removed.isNotEmpty) _items.removeWhere((c) => removed.contains(c.id));
        if (_items.length > 200) _items.removeRange(0, _items.length - 200);
        _commentsEnabled = r['comments_enabled'] != false;
        _muted = r['muted'] == true;
      });
      widget.onViewers?.call(asInt(r['viewers']));
      widget.onStats?.call(LiveStats(
        viewers: asInt(r['viewers']),
        likes: asInt(r['likes']),
        giftsTotal: asDouble(r['gifts_total']),
        commentsEnabled: _commentsEnabled,
        muted: _muted,
      ));
      if (r['status'] == 'ended' && !_ended) {
        _ended = true;
        widget.onEnded?.call();
      }
    } catch (_) {
    } finally {
      _polling = false;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _sending = true);
    try {
      await Api.post('/app/live/${widget.sessionId}/comments', {'body': text});
      _input.clear();
      await _fetch();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _react(String emoji) async {
    if (!await requireLogin(context) || !mounted) return;
    HapticFeedback.selectionClick();
    widget.onReaction?.call(emoji); // instant, the server copy is skipped for me
    Api.post('/app/live/${widget.sessionId}/react', {'emoji': emoji}).catchError((_) => null);
  }

  Future<void> _moderate(LiveComment c, String action) async {
    try {
      await Api.post('/app/live/${widget.sessionId}/moderate', {'action': action, 'comment_id': c.id});
      if (!mounted) return;
      showSnack(context, tr(switch (action) { 'delete' => 'Message removed', 'mute' => '{name} muted', _ => '{name} blocked' }, {'name': c.name}));
      _fetch();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _actions(LiveComment c) {
    if (c.mine || c.kind == 'join') return;
    final actions = <SafetyAction>[
      SafetyAction(Icons.copy, 'Copy text', () {
        Clipboard.setData(ClipboardData(text: c.body));
        showSnack(context, tr('Copied'));
      }),
      if (widget.isHost && c.fromUser) ...[
        SafetyAction(Icons.delete_outline, 'Remove message', () => _moderate(c, 'delete')),
        SafetyAction(Icons.volume_off_outlined, 'Mute {name} in this live'.replaceAll('{name}', c.name), () => _moderate(c, 'mute')),
        SafetyAction(Icons.block, 'Block {name}'.replaceAll('{name}', c.name), () => _moderate(c, 'block'), danger: true),
      ],
      if (!widget.isHost && !c.isHost)
        SafetyAction(Icons.flag_outlined, 'Report message', () async {
          if (await showReportSheet(context, name: c.name, contentType: 'live_comment', contentId: c.id) && mounted) setState(() => _items.remove(c));
        }),
    ];
    showActionSheet(context, actions, title: '${c.name}: ${c.body}');
  }

  String get _hint {
    if (_ended) return tr('Live has ended');
    if (_muted) return tr('The host has muted you');
    if (!_commentsEnabled && !widget.isHost) return tr('Comments are turned off');
    return tr('Type a message…');
  }

  @override
  Widget build(BuildContext context) {
    final overlay = widget.overlay;
    final textColor = overlay ? Colors.white : AppColors.ink;
    final canType = !_ended && !_muted && (_commentsEnabled || widget.isHost);

    final list = ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      itemCount: _items.length,
      itemBuilder: (_, i) {
        final c = _items[_items.length - 1 - i];
        final gift = c.kind == 'gift';
        final donation = c.kind == 'donation';
        final special = gift || donation;
        return FadeSlideIn(
          key: ValueKey(c.id),
          offset: 10,
          child: GestureDetector(
            onLongPress: () => _actions(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Avatar(name: c.name, size: 30),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: special ? LinearGradient(colors: [AppColors.gold.withAlpha(overlay ? 230 : 120), AppColors.orange.withAlpha(overlay ? 200 : 70)]) : null,
                      color: special ? null : (overlay ? Colors.black.withAlpha(90) : Colors.white),
                      borderRadius: BorderRadius.circular(14),
                      border: overlay || special ? null : Border.all(color: AppColors.line),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                              child: Text(c.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.w800, color: special ? AppColors.brown : (overlay ? Colors.white70 : AppColors.muted))),
                            ),
                            if (c.isHost) ...[const SizedBox(width: 4), Tag('Host', color: AppColors.saffron, solid: true)],
                          ]),
                          Text(c.body, style: TextStyle(color: special ? AppColors.brown : textColor, fontWeight: special ? FontWeight.w800 : FontWeight.w500)),
                        ]),
                      ),
                      if (gift) ...[
                        const SizedBox(width: 8),
                        GiftIcon(
                            icon: c.gift['icon']?.toString() ?? '🎁', image: (c.gift['image'] ?? '').toString().isEmpty ? null : c.gift['image'].toString(), size: 30),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );

    return Column(children: [
      Expanded(
        child: _items.isEmpty ? Center(child: Text(tr('Say Jai Shri Ram 🙏'), style: TextStyle(color: overlay ? Colors.white70 : AppColors.muted))) : list,
      ),
      if (widget.reactions.isNotEmpty && !widget.isHost && !_ended)
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              for (final e in widget.reactions)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Pressable(
                    scale: .8,
                    child: Material(
                      color: overlay ? Colors.black.withAlpha(80) : AppColors.soft,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _react(e),
                        child: Padding(padding: const EdgeInsets.all(8), child: Text(e, style: const TextStyle(fontSize: 20))),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          child: Row(children: [
            if (widget.leadingAction != null) ...[widget.leadingAction!, const SizedBox(width: 6)],
            Expanded(
              child: TextField(
                controller: _input,
                enabled: canType,
                style: TextStyle(color: textColor),
                onSubmitted: (_) => _send(),
                maxLength: 300,
                decoration: InputDecoration(
                  hintText: _hint,
                  counterText: '',
                  hintStyle: TextStyle(color: overlay ? Colors.white60 : AppColors.muted),
                  fillColor: overlay ? Colors.black.withAlpha(90) : Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  enabledBorder:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: overlay ? Colors.transparent : AppColors.line)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: AppColors.saffron)),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Material(
              color: canType ? AppColors.saffron : Colors.grey,
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: canType && !_sending ? _send : null,
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, color: Colors.white),
              ),
            ),
            if (widget.trailingAction != null) ...[const SizedBox(width: 6), widget.trailingAction!],
          ]),
        ),
      ),
    ]);
  }
}
