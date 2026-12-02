import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

/// "My Community": the feed of the communities this astrologer runs. Post updates with a photo,
/// pin posts, and remove comments (long-press a comment) — members' posts can be deleted from the ⋯ menu.
class MyCommunityScreen extends StatefulWidget {
  const MyCommunityScreen({super.key});

  @override
  State<MyCommunityScreen> createState() => _MyCommunityScreenState();
}

class _MyCommunityScreenState extends State<MyCommunityScreen> {
  List<Map<String, dynamic>>? _communities;
  String? _error;
  int? _id;
  final _feed = GlobalKey<CommunityFeedViewState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/pandit/communities'));
      if (!mounted) return;
      setState(() {
        _communities = asMapList(r['items']);
        _id ??= _communities!.isEmpty ? null : asInt(_communities!.first['id']);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _compose() async {
    final post = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => ComposePostScreen(communityId: _id)));
    if (post != null && post.isNotEmpty) _feed.currentState?.insert(post);
  }

  @override
  Widget build(BuildContext context) {
    final list = _communities;
    if (list == null || list.isEmpty || _id == null) {
      return Scaffold(
        body: Column(children: [
          const AstroHeader(title: 'My', titleAccent: 'Community', compact: true),
          Expanded(
            child: list == null
                ? LoadingOrError(
                    error: _error,
                    onRetry: () {
                      setState(() => _error = null);
                      _load();
                    })
                : const EmptyView(icon: Icons.groups_outlined, title: 'No community assigned', subtitle: 'Ask the admin to create a community for you.'),
          ),
        ]),
      );
    }
    final current = list.firstWhere((c) => asInt(c['id']) == _id, orElse: () => list.first);
    return Scaffold(
      body: CommunityFeedView(
        key: _feed,
        communityId: _id,
        emptyTitle: 'No posts yet',
        emptySubtitle: 'Share satsang timings, blessings and guidance with your members.',
        header: [
          AstroHeader(
            title: 'My',
            titleAccent: 'Community',
            compact: true,
            subtitle: tr('{n} members · tap ⋯ on a post to pin or delete, long-press a comment to remove it', {'n': compactCount(asInt(current['members_count']))}),
          ),
          if (list.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SegmentTabs(
                labels: [for (final c in list) c['name']?.toString() ?? ''],
                index: list.indexOf(current),
                onChanged: (i) => setState(() => _id = asInt(list[i]['id'])),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: GradientButton('Post an update', icon: Icons.edit_outlined, onPressed: _compose),
          ),
        ],
      ),
    );
  }
}
