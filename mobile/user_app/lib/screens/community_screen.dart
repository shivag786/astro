import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../actions.dart';
import '../widgets/page.dart';
import 'live_screens.dart';
import 'pandit_screens.dart';

/// Community: a feed of posts from the communities you joined (like, comment, share), and the community list.
class CommunityScreen extends StatefulWidget {
  final bool active;

  const CommunityScreen({super.key, this.active = true});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(() => setState(() {}));
  final _feed = GlobalKey<CommunityFeedViewState>();
  bool _canPost = false;
  String _scope = 'joined';

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _compose() async {
    if (!await requireLogin(context) || !mounted) return;
    final post = await push<Map<String, dynamic>>(context, const ComposePostScreen());
    if (post != null && post.isNotEmpty) _feed.currentState?.insert(post);
  }

  void _openCommunity(Map<String, dynamic> c) => push(context, CommunityDetailScreen(id: asInt(c['id'])));

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final showFab = _tabs.index == 0 && _canPost && session.config.userPosts;
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          const SliverToBoxAdapter(
            child: AstroHeader(
              title: 'Community',
              titleAccent: 'Satsang',
              subtitle: 'Share, learn and grow together with devotees and astrologers.',
              compact: true,
              actions: [WalletAction()],
            ),
          ),
          SliverPersistentHeader(pinned: true, delegate: _TabsHeader(TabBar(controller: _tabs, tabs: [Tab(text: tr('Feed')), Tab(text: tr('Communities'))]))),
        ],
        body: TabBarView(controller: _tabs, children: [
          CommunityFeedView(
            key: _feed,
            scope: _scope,
            onCanPost: (v) {
              if (mounted && v != _canPost) setState(() => _canPost = v);
            },
            onOpenCommunity: _openCommunity,
            onOpenAuthor: (a) => openAstrologer(context, asInt(a['id'])),
            header: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: SegmentTabs(
                  padding: EdgeInsets.zero,
                  labels: const ['My communities', 'Everyone'],
                  index: _scope == 'joined' ? 0 : 1,
                  onChanged: (i) => setState(() => _scope = i == 0 ? 'joined' : 'all'),
                ),
              ),
              if (_canPost && session.config.userPosts) _ComposePrompt(onTap: _compose),
            ],
            emptyTitle: 'No posts yet',
            emptySubtitle: 'Join a community to see posts from devotees and astrologers here.',
            emptyAction: SizedBox(width: 220, child: OutlinedButton(onPressed: () => _tabs.animateTo(1), child: Text(tr('Find communities')))),
          ),
          const _CommunityList(),
        ]),
      ),
      floatingActionButton: AnimatedScale(
        scale: showFab ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutBack,
        child: FloatingActionButton.extended(
          heroTag: 'compose-post',
          backgroundColor: AppColors.orange,
          foregroundColor: Colors.white,
          onPressed: showFab ? _compose : null,
          icon: const Icon(Icons.edit_outlined),
          label: Text(tr('Post')),
        ),
      ),
    );
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  final TabBar bar;

  _TabsHeader(this.bar);

  @override
  double get minExtent => bar.preferredSize.height;
  @override
  double get maxExtent => bar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(color: AppColors.bg, child: bar);

  @override
  bool shouldRebuild(_TabsHeader old) => old.bar != bar;
}

/// "What's on your mind?" row that opens the composer.
class _ComposePrompt extends StatelessWidget {
  final VoidCallback onTap;

  const _ComposePrompt({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: AstroCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          Avatar(photo: s.account['photo']?.toString(), name: s.name, size: 38),
          const SizedBox(width: 10),
          Expanded(child: Text(tr('Share something with the community…'), style: const TextStyle(color: AppColors.muted))),
          const Icon(Icons.photo_outlined, color: AppColors.green),
        ]),
      ),
    );
  }
}

/// Communities tab: my communities, discover, live now.
class _CommunityList extends StatefulWidget {
  const _CommunityList();

  @override
  State<_CommunityList> createState() => _CommunityListState();
}

class _CommunityListState extends State<_CommunityList> {
  Map<String, dynamic>? _d;
  String? _error;
  bool _discover = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/communities'));
      if (mounted) {
        setState(() {
          _d = r;
          _error = null;
          if (asMapList(r['mine']).isEmpty) _discover = true;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncBody(
      loading: _d == null,
      error: _d == null ? _error : null,
      onRetry: _load,
      builder: () {
        final mine = asMapList(_d!['mine']);
        final discover = asMapList(_d!['discover']);
        final live = asMapList(_d!['live']);
        final list = _discover ? discover : mine;
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            SegmentTabs(
              padding: EdgeInsets.zero,
              labels: [tr('My Communities'), tr('Discover')],
              index: _discover ? 1 : 0,
              onChanged: (i) => setState(() => _discover = i == 1),
            ),
            if (live.isNotEmpty) ...[
              const SectionHeader('Live Now'),
              SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: live.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => LiveCard(item: live[i], width: 220, height: 150),
                ),
              ),
            ],
            SectionHeader(_discover ? 'Discover Communities' : 'My Communities'),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 30),
                child: EmptyView(
                  icon: Icons.groups_outlined,
                  title: _discover ? 'No new communities' : 'You have not joined any community',
                  action: _discover ? null : SizedBox(width: 200, child: OutlinedButton(onPressed: () => setState(() => _discover = true), child: Text(tr('Discover')))),
                ),
              ),
            for (final (i, c) in list.indexed)
              FadeSlideIn(index: i, child: Padding(padding: const EdgeInsets.only(bottom: 10), child: CommunityTile(community: c, onChanged: _load))),
          ]),
        );
      },
    );
  }
}

class CommunityTile extends StatefulWidget {
  final Map<String, dynamic> community;
  final VoidCallback? onChanged;

  const CommunityTile({super.key, required this.community, this.onChanged});

  @override
  State<CommunityTile> createState() => _CommunityTileState();
}

class _CommunityTileState extends State<CommunityTile> {
  late bool _member = widget.community['is_member'] == true;
  late int _members = asInt(widget.community['members_count']);

  Future<void> _join() async {
    if (!await requireLogin(context) || !mounted) return;
    try {
      final r = asMap(await Api.post('/app/communities/${widget.community['id']}/join'));
      setState(() {
        _member = r['is_member'] == true;
        _members = asInt(r['members_count']);
      });
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.community;
    final live = c['live_session_id'] != null;
    return AstroCard(
      padding: const EdgeInsets.all(12),
      onTap: () => push(context, CommunityDetailScreen(id: asInt(c['id']))),
      child: Row(children: [
        NetImage(c['image']?.toString(), width: 60, height: 60, radius: 14, placeholderIcon: Icons.groups),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(tr('{n} members', {'n': compactCount(_members)}), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 4),
            AvatarStack(names: asStrings(c['member_avatars']), size: 20),
          ]),
        ),
        if (live)
          const Tag('Live', color: AppColors.live, solid: true)
        else if (!_member)
          SizedBox(
            height: 34,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 16)),
              onPressed: _join,
              child: Text(tr('Join')),
            ),
          )
        else
          const Icon(Icons.chevron_right, color: AppColors.muted),
      ]),
    );
  }
}

/// One community: about, join / leave, live satsang, host, and its posts.
class CommunityDetailScreen extends StatefulWidget {
  final int id;

  const CommunityDetailScreen({super.key, required this.id});

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen> {
  Map<String, dynamic>? _c;
  String? _error;
  bool _canPost = false;
  final _feed = GlobalKey<CommunityFeedViewState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/communities/${widget.id}'));
      if (mounted) {
        setState(() {
          _c = r;
          _canPost = r['can_post'] == true;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _join() async {
    if (!await requireLogin(context) || !mounted) return;
    try {
      await Api.post('/app/communities/${widget.id}/join');
      await _load();
      _feed.currentState?.reload();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _compose() async {
    final post = await push<Map<String, dynamic>>(context, ComposePostScreen(communityId: widget.id));
    if (post != null && post.isNotEmpty) _feed.currentState?.insert(post);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final userPosts = context.watch<Session>().config.userPosts;
    if (c == null) {
      return Scaffold(
        body: Column(children: [
          const AstroHeader(compact: true),
          Expanded(
              child: LoadingOrError(
                  error: _error,
                  onRetry: () {
                    setState(() => _error = null);
                    _load();
                  })),
        ]),
      );
    }
    final pandit = asMap(c['pandit']);
    final member = c['is_member'] == true;
    return Scaffold(
      body: CommunityFeedView(
        key: _feed,
        communityId: widget.id,
        onCanPost: (v) {
          if (mounted && v != _canPost) setState(() => _canPost = v);
        },
        onOpenAuthor: (a) => openAstrologer(context, asInt(a['id'])),
        emptyTitle: 'No posts yet',
        emptySubtitle: member ? 'Be the first to share something 🙏' : 'Join to take part in the conversation.',
        header: [
          AstroHeader(
            compact: true,
            bottomPadding: 18,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
              child: Row(children: [
                NetImage(c['image']?.toString(), width: 72, height: 72, radius: 18, placeholderIcon: Icons.groups),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c['name']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(size: 21, color: Colors.white)),
                    const SizedBox(height: 2),
                    Text(tr('{n} members', {'n': compactCount(asInt(c['members_count']))}), style: const TextStyle(color: Colors.white70)),
                  ]),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ((c['description'] ?? '').toString().isNotEmpty) ...[
                Text(c['description'].toString(), style: const TextStyle(height: 1.5)),
                const SizedBox(height: 12),
              ],
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: member
                    ? OutlinedButton.icon(key: const ValueKey('joined'), onPressed: _join, icon: const Icon(Icons.check), label: Text(tr('Joined — tap to leave')))
                    : GradientButton('Join Community', key: const ValueKey('join'), icon: Icons.group_add, onPressed: _join),
              ),
              if (c['live_session_id'] != null) ...[
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.live),
                  onPressed: () => openLive(context, {'id': c['live_session_id'], 'kind': 'session'}),
                  icon: const Icon(Icons.live_tv),
                  label: Text(tr('Join Live Satsang')),
                ),
              ],
              if (pandit.isNotEmpty) ...[
                const SizedBox(height: 6),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Avatar(photo: pandit['photo']?.toString(), name: pandit['name']?.toString() ?? '', size: 44),
                  title: Text(pandit['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('Community host')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => push(context, PanditProfileScreen(id: asInt(pandit['id']))),
                ),
              ],
            ]),
          ),
          const AstroSection('Posts'),
          if (_canPost && userPosts) _ComposePrompt(onTap: _compose),
        ],
      ),
      floatingActionButton: _canPost && userPosts
          ? FloatingActionButton(
              heroTag: 'compose-community', backgroundColor: AppColors.orange, foregroundColor: Colors.white, onPressed: _compose, child: const Icon(Icons.edit_outlined))
          : null,
    );
  }
}
