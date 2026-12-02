import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'models.dart';
import 'motion.dart';
import 'report_sheet.dart';
import 'safety.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

/// Community feed shared by both apps: post cards (like, comment, share, report, block, delete, pin),
/// the comments sheet, the "Create post" screen and a paginated feed view.

typedef MapCallback = void Function(Map<String, dynamic> value);

// ---------------------------------------------------------------------------------------------
// Feed view
// ---------------------------------------------------------------------------------------------

class CommunityFeedView extends StatefulWidget {
  /// Only posts of this community; otherwise the joined communities (scope 'joined') or all ('all').
  final int? communityId;
  final String scope;
  final List<Widget> header;
  final ValueChanged<bool>? onCanPost;
  final MapCallback? onOpenCommunity;
  final MapCallback? onOpenAuthor;
  final String emptyTitle;
  final String? emptySubtitle;
  final Widget? emptyAction;
  final EdgeInsets padding;

  const CommunityFeedView({
    super.key,
    this.communityId,
    this.scope = 'joined',
    this.header = const [],
    this.onCanPost,
    this.onOpenCommunity,
    this.onOpenAuthor,
    this.emptyTitle = 'No posts yet',
    this.emptySubtitle,
    this.emptyAction,
    this.padding = const EdgeInsets.only(bottom: 90),
  });

  @override
  State<CommunityFeedView> createState() => CommunityFeedViewState();
}

class CommunityFeedViewState extends State<CommunityFeedView> {
  List<Map<String, dynamic>>? _items;
  int? _next;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(CommunityFeedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (old.communityId != widget.communityId || old.scope != widget.scope) {
      setState(() => _items = null);
      reload();
    }
  }

  Map<String, dynamic> get _query => {'community_id': widget.communityId, 'scope': widget.scope};

  Future<void> reload() async {
    try {
      final r = asMap(await Api.get('/app/feed', query: _query));
      if (!mounted) return;
      setState(() {
        _items = asMapList(r['items']);
        _next = r['next_before_id'] == null ? null : asInt(r['next_before_id']);
        _error = null;
      });
      widget.onCanPost?.call(r['can_post'] == true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _more() async {
    if (_loadingMore || _next == null) return;
    setState(() => _loadingMore = true);
    try {
      final r = asMap(await Api.get('/app/feed', query: {..._query, 'before_id': _next}));
      if (!mounted) return;
      setState(() {
        final known = _items!.map((p) => p['id']).toSet();
        _items!.addAll(asMapList(r['items']).where((p) => !known.contains(p['id'])));
        _next = r['next_before_id'] == null ? null : asInt(r['next_before_id']);
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  /// Shows a post the person just wrote at the top.
  void insert(Map<String, dynamic> post) {
    if (_items == null) return;
    setState(() => _items!.insert(0, post));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final children = <Widget>[...widget.header];
    if (items == null) {
      children.add(_error != null
          ? ErrorView(
              message: _error,
              onRetry: () {
                setState(() => _error = null);
                reload();
              })
          : const SkeletonList(count: 3, itemHeight: 150));
    } else if (items.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 20),
        child: EmptyView(icon: Icons.dynamic_feed_outlined, title: widget.emptyTitle, subtitle: widget.emptySubtitle, action: widget.emptyAction),
      ));
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _more();
          return false;
        },
        child: ListView.builder(
          padding: widget.padding,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: children.length + (items?.length ?? 0) + (_loadingMore ? 1 : 0),
          itemBuilder: (_, i) {
            if (i < children.length) return children[i];
            final k = i - children.length;
            if (items == null || k >= items.length) return const SkeletonList(count: 1, itemHeight: 120);
            final p = items[k];
            return FadeSlideIn(
              key: ValueKey('post-${p['id']}'),
              index: k % 6,
              child: PostCard(
                post: p,
                showCommunity: widget.communityId == null,
                onOpenCommunity: widget.onOpenCommunity,
                onOpenAuthor: widget.onOpenAuthor,
                onChanged: (updated) => setState(() {
                  if (updated == null) {
                    items.removeAt(k);
                  } else {
                    items[k] = updated;
                  }
                }),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Post card
// ---------------------------------------------------------------------------------------------

class PostCard extends StatefulWidget {
  final Map<String, dynamic> post;

  /// Called with the updated post, or null when it was deleted / hidden for this person.
  final ValueChanged<Map<String, dynamic>?>? onChanged;
  final bool showCommunity;
  final MapCallback? onOpenCommunity;
  final MapCallback? onOpenAuthor;

  const PostCard({super.key, required this.post, this.onChanged, this.showCommunity = true, this.onOpenCommunity, this.onOpenAuthor});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> with SingleTickerProviderStateMixin {
  late Map<String, dynamic> _p = Map.of(widget.post);
  bool _expanded = false;
  late final AnimationController _heart = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didUpdateWidget(PostCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.post, widget.post)) _p = Map.of(widget.post);
  }

  @override
  void dispose() {
    _heart.dispose();
    super.dispose();
  }

  int get _id => asInt(_p['id']);
  Map<String, dynamic> get _author => asMap(_p['author']);

  void _update(Map<String, dynamic> changes) {
    setState(() => _p.addAll(changes));
    widget.onChanged?.call(_p);
  }

  Future<void> _like({bool fromDoubleTap = false}) async {
    if (!await requireLogin(context) || !mounted) return;
    if (fromDoubleTap) _heart.forward(from: 0);
    if (fromDoubleTap && _p['liked'] == true) return;
    HapticFeedback.lightImpact();
    final was = _p['liked'] == true;
    _update({'liked': !was, 'likes': asInt(_p['likes']) + (was ? -1 : 1)});
    try {
      final r = asMap(await Api.post('/app/posts/$_id/like'));
      if (mounted) _update({'liked': r['liked'] == true, 'likes': asInt(r['likes'])});
    } on ApiException catch (e) {
      if (!mounted) return;
      _update({'liked': was, 'likes': asInt(_p['likes']) + (was ? 1 : -1)});
      showSnack(context, e.message, error: true);
    }
  }

  Future<void> _share() async {
    try {
      final r = asMap(await Api.post('/app/posts/$_id/share'));
      if (!mounted) return;
      _update({'shares': asInt(r['shares'])});
      await SharePlus.instance.share(ShareParams(text: r['text']?.toString() ?? _p['body']?.toString() ?? ''));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _comments() async {
    final count = await showComments(context, _p);
    if (count != null && mounted) _update({'comments': count});
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this post?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete'), style: const TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.post('/app/posts/$_id/delete');
      if (!mounted) return;
      showSnack(context, tr('Post deleted'));
      widget.onChanged?.call(null);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _pin() async {
    try {
      final r = asMap(await Api.post('/app/posts/$_id/pin'));
      if (!mounted) return;
      _update({'pinned': r['pinned'] == true});
      showSnack(context, tr(r['pinned'] == true ? 'Pinned to the top of your community' : 'Unpinned'));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  void _menu() {
    final a = _author;
    final role = context.read<Session>().role;
    final canBlock = _p['can_report'] == true && (a['type'] == 'user' || (a['type'] == 'astrologer' && role == 'user'));
    showActionSheet(context, [
      if (_p['can_moderate'] == true) SafetyAction(Icons.push_pin_outlined, _p['pinned'] == true ? 'Unpin post' : 'Pin to top', _pin),
      if (_p['can_delete'] == true) SafetyAction(Icons.delete_outline, 'Delete post', _delete, danger: true),
      if (_p['can_report'] == true)
        SafetyAction(Icons.flag_outlined, 'Report post', () async {
          if (await showReportSheet(context, name: a['name']?.toString() ?? '', contentType: 'post', contentId: _id)) widget.onChanged?.call(null);
        }),
      if (canBlock)
        SafetyAction(Icons.block, 'Block {name}'.replaceAll('{name}', a['name']?.toString() ?? ''), () async {
          if (await confirmBlock(context, type: a['type'].toString(), id: asInt(a['id']), name: a['name']?.toString() ?? '')) widget.onChanged?.call(null);
        }, danger: true),
      SafetyAction(Icons.ios_share, 'Share', _share),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final a = _author;
    final community = asMap(_p['community']);
    final body = _p['body']?.toString() ?? '';
    final image = (_p['image'] ?? '').toString();
    final liked = _p['liked'] == true;
    final long = body.length > 280 || '\n'.allMatches(body).length > 6;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SectionCard(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Author row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 0),
            child: Row(children: [
              GestureDetector(
                onTap: a['type'] == 'astrologer' && widget.onOpenAuthor != null ? () => widget.onOpenAuthor!(a) : null,
                child: Avatar(photo: a['photo']?.toString(), name: a['name']?.toString() ?? '', size: 42),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                        child: Text(a['name']?.toString() ?? '',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                    if (a['verified'] == true && a['type'] == 'astrologer') ...[const SizedBox(width: 4), const VerifiedTick(size: 15)],
                    if (a['is_host'] == true && a['type'] != 'admin') ...[const SizedBox(width: 6), Tag('Host', color: AppColors.orange)],
                  ]),
                  const SizedBox(height: 1),
                  Row(children: [
                    if (widget.showCommunity && community.isNotEmpty) ...[
                      Flexible(
                        child: GestureDetector(
                          onTap: widget.onOpenCommunity == null ? null : () => widget.onOpenCommunity!(community),
                          child: Text(community['name']?.toString() ?? '',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.orangeDark, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const Text('  ·  ', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                    ],
                    Text(timeAgo(asDate(_p['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ]),
              ),
              if (_p['pinned'] == true) Padding(padding: const EdgeInsets.only(right: 2), child: Icon(Icons.push_pin, size: 17, color: AppColors.orange)),
              IconButton(tooltip: tr('More'), onPressed: _menu, icon: const Icon(Icons.more_horiz, color: AppColors.muted)),
            ]),
          ),
          if (_p['status'] == 'pending')
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Tag('Waiting for review — only you can see it', color: AppColors.goldDeep, icon: Icons.hourglass_top),
            ),
          // Body
          if (body.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: GestureDetector(
                onTap: long ? () => setState(() => _expanded = !_expanded) : null,
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  alignment: Alignment.topCenter,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(body,
                        maxLines: _expanded || !long ? null : 6,
                        overflow: _expanded || !long ? null : TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, height: 1.5)),
                    if (long) Text(tr(_expanded ? 'Show less' : 'Read more'), style: TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w600, fontSize: 13)),
                  ]),
                ),
              ),
            ),
          // Image (double-tap to like)
          if (image.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: GestureDetector(
                onDoubleTap: () => _like(fromDoubleTap: true),
                onTap: () => showDialog(
                  context: context,
                  builder: (_) => Dialog(
                      backgroundColor: Colors.transparent, insetPadding: const EdgeInsets.all(8), child: InteractiveViewer(child: NetImage(image, fit: BoxFit.contain))),
                ),
                child: Stack(alignment: Alignment.center, children: [
                  AspectRatio(aspectRatio: 4 / 3, child: NetImage(image, width: double.infinity, radius: 14, placeholderIcon: Icons.image_outlined)),
                  AnimatedBuilder(
                    animation: _heart,
                    builder: (_, __) {
                      final t = _heart.value;
                      if (t == 0 || t == 1) return const SizedBox.shrink();
                      final scale = t < .3 ? Curves.easeOutBack.transform(t / .3) * 1.2 : 1.2 - (t - .3) * .3;
                      return Opacity(
                        opacity: t < .7 ? 1 : (1 - (t - .7) / .3),
                        child: Transform.scale(
                          scale: scale,
                          child: Icon(Icons.favorite, color: Colors.white, size: 96, shadows: [Shadow(color: Colors.black.withAlpha(90), blurRadius: 20)]),
                        ),
                      );
                    },
                  ),
                ]),
              ),
            ),
          // Counts
          if (asInt(_p['likes']) > 0 || asInt(_p['comments']) > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(children: [
                if (asInt(_p['likes']) > 0) ...[
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                    child: const Icon(Icons.favorite, size: 11, color: Colors.white),
                  ),
                  const SizedBox(width: 5),
                  Text(compactCount(asInt(_p['likes'])), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ],
                const Spacer(),
                if (asInt(_p['comments']) > 0)
                  GestureDetector(
                    onTap: _comments,
                    child: Text(tr('{n} comments', {'n': compactCount(asInt(_p['comments']))}), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  ),
                if (asInt(_p['shares']) > 0)
                  Text('  ·  ${tr('{n} shares', {'n': compactCount(asInt(_p['shares']))})}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ]),
            ),
          const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 0), child: Divider(height: 1)),
          // Actions
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(children: [
              _ActionButton(
                icon: liked ? Icons.favorite : Icons.favorite_border,
                label: 'Like',
                color: liked ? AppColors.danger : AppColors.muted,
                active: liked,
                onTap: _p['status'] == 'pending' ? null : _like,
              ),
              _ActionButton(icon: Icons.mode_comment_outlined, label: 'Comment', color: AppColors.muted, onTap: _p['status'] == 'pending' ? null : _comments),
              _ActionButton(icon: Icons.share_outlined, label: 'Share', color: AppColors.muted, onTap: _p['status'] == 'pending' ? null : _share),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool active;
  final VoidCallback? onTap;

  const _ActionButton({required this.icon, required this.label, required this.color, this.active = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
              child: Icon(icon, key: ValueKey(active), size: 21, color: onTap == null ? AppColors.line : color),
            ),
            const SizedBox(width: 6),
            Text(tr(label), style: TextStyle(color: onTap == null ? AppColors.line : color, fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Comments
// ---------------------------------------------------------------------------------------------

/// Opens the comments of [post]. Returns the new comment count.
Future<int?> showComments(BuildContext context, Map<String, dynamic> post) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (_, controller) => _CommentsSheet(post: post, controller: controller),
      ),
    ),
  );
}

class _CommentsSheet extends StatefulWidget {
  final Map<String, dynamic> post;
  final ScrollController controller;

  const _CommentsSheet({required this.post, required this.controller});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _input = TextEditingController();
  List<Map<String, dynamic>>? _items;
  String? _error;
  bool _sending = false;
  late int _count = asInt(widget.post['comments']);

  int get _postId => asInt(widget.post['id']);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/posts/$_postId/comments'));
      if (mounted) setState(() => _items = asMapList(r['items']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _sending = true);
    try {
      final r = asMap(await Api.post('/app/posts/$_postId/comments', {'body': text}));
      if (!mounted) return;
      _input.clear();
      setState(() {
        _items = [...?_items, asMap(r['comment'])];
        _count = asInt(r['comments']);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (widget.controller.hasClients) {
          widget.controller.animateTo(widget.controller.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _actions(Map<String, dynamic> c) {
    final a = asMap(c['author']);
    final role = context.read<Session>().role;
    final canBlock = c['can_report'] == true && (a['type'] == 'user' || (a['type'] == 'astrologer' && role == 'user'));
    final actions = [
      SafetyAction(Icons.copy, 'Copy text', () {
        Clipboard.setData(ClipboardData(text: c['body']?.toString() ?? ''));
        showSnack(context, tr('Copied'));
      }),
      if (c['can_delete'] == true)
        SafetyAction(Icons.delete_outline, 'Delete comment', () async {
          try {
            await Api.post('/app/comments/${c['id']}/delete');
            if (mounted) {
              setState(() {
                _items!.remove(c);
                _count = (_count - 1).clamp(0, 1 << 30);
              });
            }
          } on ApiException catch (e) {
            if (mounted) showSnack(context, e.message, error: true);
          }
        }, danger: true),
      if (c['can_report'] == true)
        SafetyAction(Icons.flag_outlined, 'Report comment', () async {
          if (await showReportSheet(context, name: a['name']?.toString() ?? '', contentType: 'comment', contentId: asInt(c['id'])) && mounted) {
            setState(() => _items!.remove(c));
          }
        }),
      if (canBlock)
        SafetyAction(Icons.block, 'Block {name}'.replaceAll('{name}', a['name']?.toString() ?? ''), () async {
          if (await confirmBlock(context, type: a['type'].toString(), id: asInt(a['id']), name: a['name']?.toString() ?? '') && mounted) {
            setState(() => _items!.removeWhere((x) => asMap(x['author'])['type'] == a['type'] && asMap(x['author'])['id'] == a['id']));
          }
        }, danger: true),
    ];
    showActionSheet(context, actions);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _count);
      },
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(children: [
            Text(tr('Comments'), style: AppText.display(size: 20)),
            const SizedBox(width: 8),
            if (_count > 0) Tag('$_count'),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: items == null
              ? (_error != null ? ErrorView(message: _error, onRetry: _load) : const SkeletonList(count: 4, itemHeight: 64))
              : items.isEmpty
                  ? ListView(controller: widget.controller, children: const [
                      SizedBox(height: 30),
                      EmptyView(icon: Icons.chat_bubble_outline, title: 'No comments yet', subtitle: 'Start the conversation 🙏'),
                    ])
                  : ListView.builder(
                      controller: widget.controller,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final c = items[i];
                        final a = asMap(c['author']);
                        return FadeSlideIn(
                          key: ValueKey('c-${c['id']}'),
                          index: i % 6,
                          child: GestureDetector(
                            onLongPress: () => _actions(c),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Avatar(photo: a['photo']?.toString(), name: a['name']?.toString() ?? '', size: 34),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
                                    decoration: BoxDecoration(color: c['mine'] == true ? AppColors.cream : AppColors.bg, borderRadius: BorderRadius.circular(14)),
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Row(children: [
                                        Flexible(
                                            child: Text(a['name']?.toString() ?? '',
                                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                                        if (a['verified'] == true && a['type'] == 'astrologer') ...[const SizedBox(width: 3), const VerifiedTick(size: 13)],
                                        if (a['is_host'] == true) ...[const SizedBox(width: 5), Tag('Host', color: AppColors.orange)],
                                        const Spacer(),
                                        Text(timeAgo(asDate(c['created_at'])), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                                        InkWell(
                                            onTap: () => _actions(c),
                                            child: const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.more_vert, size: 16, color: AppColors.muted))),
                                      ]),
                                      const SizedBox(height: 2),
                                      Text(c['body']?.toString() ?? '', style: const TextStyle(fontSize: 14, height: 1.4)),
                                    ]),
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: tr('Write a comment…'),
                    counterText: '',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.line)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.line)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Pressable(
                child: Material(
                  color: AppColors.orange,
                  shape: const CircleBorder(),
                  child: IconButton(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Create post
// ---------------------------------------------------------------------------------------------

/// "Create post": choose a community (or [communityId]), write text, add a photo. Returns the new post.
class ComposePostScreen extends StatefulWidget {
  final int? communityId;

  const ComposePostScreen({super.key, this.communityId});

  @override
  State<ComposePostScreen> createState() => _ComposePostScreenState();
}

class _ComposePostScreenState extends State<ComposePostScreen> {
  final _text = TextEditingController();
  List<Map<String, dynamic>>? _communities;
  bool _approval = false;
  int? _communityId;
  String? _photo;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _communityId = widget.communityId;
    _text.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/feed/communities'));
      if (!mounted) return;
      setState(() {
        _communities = asMapList(r['items']);
        _approval = r['approval'] == true;
        _communityId ??= _communities!.isEmpty ? null : asInt(_communities!.first['id']);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _pick(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1800, imageQuality: 85);
    if (x != null && mounted) setState(() => _photo = x.path);
  }

  Future<void> _post() async {
    if (_communityId == null || _text.text.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final fields = {'community_id': '$_communityId', 'body': _text.text.trim()};
      final r = asMap(_photo == null ? await Api.post('/app/posts', fields) : await Api.upload('/app/posts', fields: fields, files: {'image': _photo!}));
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      showSnack(context, tr(r['message']?.toString() ?? 'Posted'));
      Navigator.pop(context, asMap(r['post']));
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final list = _communities;
    final canPost = _communityId != null && _text.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Create post')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: canPost ? 1 : .5,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(84, 40)),
                onPressed: canPost && !_busy ? _post : null,
                child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(tr('Post')),
              ),
            ),
          ),
        ],
      ),
      body: list == null
          ? LoadingOrError(
              error: _error,
              onRetry: () {
                setState(() => _error = null);
                _load();
              })
          : list.isEmpty
              ? const EmptyView(icon: Icons.groups_outlined, title: 'Join a community first', subtitle: 'You can post in the communities you have joined.')
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Row(children: [
                    Avatar(photo: s.account['photo']?.toString(), name: s.name, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        if (widget.communityId == null && list.length > 1)
                          DropdownButtonFormField<int>(
                            initialValue: _communityId,
                            isDense: true,
                            decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                            items: [
                              for (final c in list) DropdownMenuItem(value: asInt(c['id']), child: Text(c['name']?.toString() ?? '', overflow: TextOverflow.ellipsis))
                            ],
                            onChanged: (v) => setState(() => _communityId = v),
                          )
                        else
                          Tag(list.firstWhere((c) => asInt(c['id']) == _communityId, orElse: () => list.first)['name']?.toString() ?? '', icon: Icons.groups),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _text,
                    autofocus: true,
                    minLines: 5,
                    maxLines: 14,
                    maxLength: 3000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(hintText: tr('Share a thought, a blessing or a question with the community…'), border: InputBorder.none, filled: false),
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                  if (_photo != null)
                    Stack(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(File(_photo!), height: 220, width: double.infinity, fit: BoxFit.cover)),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Material(
                          color: Colors.black54,
                          shape: const CircleBorder(),
                          child: IconButton(onPressed: () => setState(() => _photo = null), icon: const Icon(Icons.close, color: Colors.white, size: 20)),
                        ),
                      ),
                    ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_outlined),
                      label: Text(tr('Photo')),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(tr('Camera')),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  NoteBox(
                    icon: Icons.shield_outlined,
                    text: _approval
                        ? 'Posts are checked by our team before they appear. Please keep it respectful — links and phone numbers are not allowed.'
                        : 'Please keep it respectful. Links and phone numbers are not allowed, and posts reported by the community may be hidden.',
                  ),
                ]),
    );
  }
}
