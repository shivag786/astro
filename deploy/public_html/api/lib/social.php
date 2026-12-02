<?php
declare(strict_types=1);

/*
 * Community, live & safety:
 * - community feed: posts by users / astrologers / admin, likes, comments, shares, delete, pinned posts
 * - blocking (users ↔ users, users ↔ astrologers) applied to the feed, live chat, chat and calls
 * - live: floating reactions, digital gifts (wallet → astrologer earnings), host moderation (delete, mute, block, comments off)
 * - gifts in chat
 * - anti-spam: banned words, links / phone numbers, rate limits, duplicates, auto-hide after N reports, post approval
 * Admin: Community & Safety settings + the Community resources (posts, comments, live chat, gifts, gift history, blocks).
 */

const SOCIAL_DEFAULTS = [
    'community_user_posts' => '1',      // users may post in communities they joined
    'community_post_approval' => '0',   // user posts wait for admin approval
    'gifts_enabled' => '1',
    'gift_commission_percent' => '',    // empty: the astrologer's normal commission
    'spam_banned_words' => '',          // comma separated
    'spam_block_links' => '1',
    'spam_block_phone' => '1',
    'spam_max_per_minute' => '6',       // comments / live messages per minute (chat allows 3×)
    'spam_auto_hide_reports' => '3',    // hide a post / comment after this many reports (0 = never)
    'live_reactions' => '❤️,🙏,🔥,👏,🌸,🕉️',
];

const GIFT_ANIMATIONS = ['float' => 'Float up', 'burst' => 'Burst', 'rain' => 'Rain', 'spin' => 'Spin', 'glow' => 'Glow'];

function social_setting(string $key): string
{
    $v = app_setting($key, '');
    return $v !== '' ? $v : SOCIAL_DEFAULTS[$key];
}

function live_reactions(): array
{
    return array_values(array_filter(array_map('trim', explode(',', social_setting('live_reactions')))));
}

/** Added to /app/dharm/config. */
function community_config(): array
{
    return ['community' => [
        'user_posts' => social_setting('community_user_posts') === '1',
        'post_approval' => social_setting('community_post_approval') === '1',
        'gifts' => social_setting('gifts_enabled') === '1',
        'reactions' => live_reactions(),
        'premium' => app_setting('premium_enabled', '1') === '1',
    ]] + cms_config();
}

/* ================= anti-spam ================= */

/**
 * Checks text someone is about to publish. [$scope]: post | comment | live | chat.
 * Fails with a friendly message; returns the trimmed text.
 */
function spam_guard(array $me, string $text, string $scope, array $ctx = []): string
{
    $text = trim($text);
    if ($text === '') fail('Please write something first');

    $lower = mb_strtolower($text);
    foreach (array_filter(array_map('trim', explode(',', mb_strtolower(social_setting('spam_banned_words'))))) as $w) {
        if (mb_strpos($lower, $w) !== false) fail('Your message has words that are not allowed here. Please keep it respectful 🙏');
    }
    if (social_setting('spam_block_links') === '1' && preg_match('~(https?://|www\.|wa\.me/|t\.me/|bit\.ly|\b[a-z0-9-]{2,}\.(com|in|net|org|io|me|co|xyz|link|info|app|site|online)\b)~i', $text)) {
        fail('Links are not allowed here, for everyone\'s safety.');
    }
    if (social_setting('spam_block_phone') === '1' && preg_match('/(?:\+?91[\s-]*)?(?<!\d)[6-9](?:[\s-]*\d){9}(?!\d)/', $text)) {
        fail('Please don\'t share phone numbers here. Keep conversations inside the app for your safety.');
    }

    $max = (int)social_setting('spam_max_per_minute');
    [$count, $dupe] = spam_recent($me, $scope, $text, $ctx);
    $limit = match ($scope) { 'chat' => $max * 3, 'post' => max(1, intdiv($max, 2)), default => $max };
    if ($max > 0 && $count >= $limit) fail('You are sending messages too fast. Please wait a moment.', 429);
    if ($dupe) fail('You just sent the same message. Please don\'t repeat it.', 429);
    return $text;
}

/** [count in the last minute (posts: 10 minutes), same text sent in the last 2 minutes?] */
function spam_recent(array $me, string $scope, string $text, array $ctx): array
{
    $type = $me['role'];
    $id = $me['id'];
    switch ($scope) {
        case 'post':
            $col = $type === 'user' ? 'user_id' : 'astrologer_id';
            $count = (int)q("SELECT COUNT(*) FROM community_posts WHERE $col = ? AND created_at > (NOW() - INTERVAL 10 MINUTE)", [$id])->fetchColumn();
            $dupe = (bool)q("SELECT 1 FROM community_posts WHERE $col = ? AND body = ? AND created_at > (NOW() - INTERVAL 1 DAY) LIMIT 1", [$id, $text])->fetch();
            return [$count, $dupe];
        case 'comment':
            $count = (int)q('SELECT COUNT(*) FROM post_comments WHERE owner_type = ? AND owner_id = ? AND created_at > (NOW() - INTERVAL 1 MINUTE)', [$type, $id])->fetchColumn();
            $dupe = (bool)q('SELECT 1 FROM post_comments WHERE owner_type = ? AND owner_id = ? AND body = ? AND created_at > (NOW() - INTERVAL 2 MINUTE) LIMIT 1', [$type, $id, $text])->fetch();
            return [$count, $dupe];
        case 'live':
            $count = (int)q("SELECT COUNT(*) FROM live_comments WHERE sender_type = ? AND sender_id = ? AND kind = 'comment' AND created_at > (NOW() - INTERVAL 1 MINUTE)", [$type, $id])->fetchColumn();
            $dupe = (bool)q("SELECT 1 FROM live_comments WHERE sender_type = ? AND sender_id = ? AND kind = 'comment' AND body = ? AND created_at > (NOW() - INTERVAL 2 MINUTE) LIMIT 1", [$type, $id, $text])->fetch();
            return [$count, $dupe];
        case 'chat':
            $conv = (int)($ctx['conversation_id'] ?? 0);
            $count = (int)q('SELECT COUNT(*) FROM messages WHERE conversation_id = ? AND sender_type = ? AND created_at > (NOW() - INTERVAL 1 MINUTE)', [$conv, $type])->fetchColumn();
            // Repeating the very last message straight away (double send / copy-paste spam)
            $last = q('SELECT body, created_at FROM messages WHERE conversation_id = ? AND sender_type = ? ORDER BY id DESC LIMIT 1', [$conv, $type])->fetch();
            $dupe = $last && $last['body'] === $text && strtotime($last['created_at']) > time() - 30 && mb_strlen($text) > 3;
            return [$count, $dupe];
    }
    return [0, false];
}

/* ================= blocking ================= */

function is_blocked_between(string $aType, int $aId, string $bType, int $bId): bool
{
    return (bool)q('SELECT 1 FROM user_blocks WHERE (blocker_type = ? AND blocker_id = ? AND blocked_type = ? AND blocked_id = ?)
                    OR (blocker_type = ? AND blocker_id = ? AND blocked_type = ? AND blocked_id = ?) LIMIT 1',
        [$aType, $aId, $bType, $bId, $bType, $bId, $aType, $aId])->fetch();
}

/** Fails when either side blocked the other (chat, calls). */
function block_guard(array $me, string $otherType, int $otherId): void
{
    if ($me['role'] === 'guest') return;
    if (is_blocked_between($me['role'], $me['id'], $otherType, $otherId)) {
        fail('You can\'t contact this account because one of you has blocked the other.', 403);
    }
}

/** People hidden from [$me]: everyone they blocked and everyone who blocked them. ['user' => [ids], 'astrologer' => [ids]] */
function hidden_people(array $me): array
{
    $out = ['user' => [], 'astrologer' => []];
    if ($me['role'] === 'guest') return $out;
    foreach (q('SELECT blocked_type AS t, blocked_id AS i FROM user_blocks WHERE blocker_type = ? AND blocker_id = ?
                UNION SELECT blocker_type, blocker_id FROM user_blocks WHERE blocked_type = ? AND blocked_id = ?',
        [$me['role'], $me['id'], $me['role'], $me['id']])->fetchAll() as $r) {
        if (isset($out[$r['t']])) $out[$r['t']][] = (int)$r['i'];
    }
    return $out;
}

/** SQL condition hiding rows whose author is a hidden person. Columns: [$typeCol], [$idCol]. */
function hidden_sql(array $hidden, string $typeCol, string $idCol): string
{
    $parts = [];
    foreach ($hidden as $type => $ids) {
        if ($ids) $parts[] = "($typeCol = '$type' AND $idCol IN (" . implode(',', array_map('intval', $ids)) . '))';
    }
    return $parts ? ' AND NOT (' . implode(' OR ', $parts) . ')' : '';
}

function person_name(string $type, int $id): ?array
{
    $row = $type === 'user'
        ? q('SELECT id, name, photo, NULL AS is_verified FROM app_users WHERE id = ?', [$id])->fetch()
        : q('SELECT id, name, photo, is_verified FROM astrologers WHERE id = ?', [$id])->fetch();
    return $row ? ['type' => $type, 'id' => (int)$row['id'], 'name' => $row['name'] ?: 'Devotee', 'photo' => $row['photo'], 'verified' => (bool)$row['is_verified']] : null;
}

/** GET /app/blocks */
function h_app_blocks(): void
{
    $me = app_auth();
    $items = [];
    foreach (q('SELECT * FROM user_blocks WHERE blocker_type = ? AND blocker_id = ? ORDER BY created_at DESC', [$me['role'], $me['id']])->fetchAll() as $b) {
        $p = person_name($b['blocked_type'], (int)$b['blocked_id']);
        if ($p) $items[] = $p + ['blocked_at' => iso($b['created_at'])];
    }
    json_out(['items' => $items]);
}

/** POST /app/blocks {target_type, target_id} — block; POST /app/blocks/remove — unblock. */
function h_app_block(): void
{
    $me = app_auth();
    [$type, $id] = block_target($me);
    q('INSERT IGNORE INTO user_blocks (blocker_type, blocker_id, blocked_type, blocked_id, created_at) VALUES (?, ?, ?, ?, NOW())', [$me['role'], $me['id'], $type, $id]);
    log_activity($me['role'], $me['id'], 'blocked', "$type #$id");
    json_out(['ok' => true, 'blocked' => true, 'message' => 'Blocked. You will no longer see their posts or messages.']);
}

function h_app_unblock(): void
{
    $me = app_auth();
    [$type, $id] = block_target($me);
    q('DELETE FROM user_blocks WHERE blocker_type = ? AND blocker_id = ? AND blocked_type = ? AND blocked_id = ?', [$me['role'], $me['id'], $type, $id]);
    json_out(['ok' => true, 'blocked' => false]);
}

function block_target(array $me): array
{
    $b = body();
    $type = ($b['target_type'] ?? '') === 'astrologer' ? 'astrologer' : 'user';
    $id = (int)($b['target_id'] ?? 0);
    if ($me['role'] === 'astrologer' && $type === 'astrologer') fail('Astrologers can block users only');
    if ($type === $me['role'] && $id === $me['id']) fail('You cannot block yourself');
    if (!person_name($type, $id)) fail('Account not found', 404);
    return [$type, $id];
}

/* ================= community feed ================= */

const POST_SELECT = 'SELECT p.*, c.name AS community_name, c.image AS community_image, c.astrologer_id AS community_host
                     FROM community_posts p JOIN communities c ON c.id = p.community_id';

function post_author(array $p): array
{
    if ($p['author_type'] === 'astrologer' && $p['astrologer_id']) {
        $a = person_name('astrologer', (int)$p['astrologer_id']);
        if ($a) return $a + ['is_host' => (int)$p['astrologer_id'] === (int)($p['community_host'] ?? 0)];
    }
    if ($p['author_type'] === 'user' && $p['user_id']) {
        $u = person_name('user', (int)$p['user_id']);
        if ($u) return $u + ['is_host' => false];
    }
    return ['type' => 'admin', 'id' => 0, 'name' => $p['community_name'] ?? 'Astrovani', 'photo' => $p['community_image'] ?? null, 'verified' => true, 'is_host' => true];
}

function post_out(array $p, array $me): array
{
    $author = post_author($p);
    $mine = $me['role'] !== 'guest' && $author['type'] === $me['role'] && $author['id'] === $me['id'];
    $host = $me['role'] === 'astrologer' && (int)($p['community_host'] ?? 0) === $me['id'];
    $liked = $me['role'] !== 'guest' && (bool)q('SELECT 1 FROM post_likes WHERE post_id = ? AND owner_type = ? AND owner_id = ?', [$p['id'], $me['role'], $me['id']])->fetch();
    return [
        'id' => (int)$p['id'],
        'community' => ['id' => (int)$p['community_id'], 'name' => $p['community_name'] ?? '', 'image' => $p['community_image'] ?? null],
        'author' => $author,
        'body' => $p['body'], 'image' => $p['image'],
        'likes' => (int)$p['likes_count'], 'comments' => (int)$p['comments_count'], 'shares' => (int)$p['shares_count'],
        'liked' => $liked, 'mine' => $mine, 'can_delete' => $mine || $host, 'can_moderate' => $host,
        'can_report' => !$mine && $author['type'] !== 'admin' && $me['role'] !== 'guest',
        'status' => $p['status'], 'pinned' => (bool)$p['is_pinned'],
        'created_at' => iso($p['created_at']),
    ];
}

/** Posts the viewer may see: visible ones (+ their own pending ones), not from blocked people. */
function post_visibility_sql(array $me): array
{
    $sql = " AND p.is_active = 1 AND c.is_active = 1 AND (p.status = 'visible'";
    $args = [];
    if ($me['role'] === 'user') { $sql .= " OR (p.status = 'pending' AND p.user_id = ?)"; $args[] = $me['id']; }
    $sql .= ')';
    $h = hidden_people($me);
    if ($h['user']) $sql .= ' AND (p.user_id IS NULL OR p.user_id NOT IN (' . implode(',', $h['user']) . '))';
    if ($h['astrologer']) $sql .= " AND NOT (p.author_type = 'astrologer' AND p.astrologer_id IN (" . implode(',', $h['astrologer']) . '))';
    return [$sql, $args];
}

/** GET /app/feed?community_id=&scope=joined|all&before_id= */
function h_app_feed(): void
{
    $me = app_viewer();
    [$vis, $args] = post_visibility_sql($me);
    $where = 'WHERE 1' . $vis;
    $communityId = (int)($_GET['community_id'] ?? 0);
    $scope = 'all';
    if ($communityId) {
        $where .= ' AND p.community_id = ?';
        $args[] = $communityId;
        $scope = 'community';
    } elseif (($_GET['scope'] ?? 'joined') === 'joined' && $me['role'] !== 'guest') {
        $ids = $me['role'] === 'user'
            ? q('SELECT community_id FROM community_members WHERE user_id = ?', [$me['id']])->fetchAll(PDO::FETCH_COLUMN)
            : q('SELECT id FROM communities WHERE astrologer_id = ?', [$me['id']])->fetchAll(PDO::FETCH_COLUMN);
        if ($ids) {
            $where .= ' AND p.community_id IN (' . implode(',', array_map('intval', $ids)) . ')';
            $scope = 'joined';
        }
    }
    $before = (int)($_GET['before_id'] ?? 0);
    if ($before) { $where .= ' AND p.id < ?'; $args[] = $before; }
    $order = $communityId && !$before ? 'p.is_pinned DESC, p.id DESC' : 'p.id DESC';
    $rows = q(POST_SELECT . " $where ORDER BY $order LIMIT 20", $args)->fetchAll();
    $items = array_map(fn($p) => post_out($p, $me), $rows);
    json_out([
        'items' => $items, 'scope' => $scope,
        'next_before_id' => count($rows) === 20 ? min(array_map(fn($p) => (int)$p['id'], $rows)) : null,
        'can_post' => feed_can_post($me, $communityId),
    ]);
}

/** Whether [$me] may write a post (in [$communityId], or anywhere when 0). */
function feed_can_post(array $me, int $communityId): bool
{
    if ($me['role'] === 'astrologer') {
        return (bool)q('SELECT 1 FROM communities WHERE astrologer_id = ? AND is_active = 1' . ($communityId ? ' AND id = ' . $communityId : '') . ' LIMIT 1', [$me['id']])->fetch();
    }
    if ($me['role'] !== 'user' || social_setting('community_user_posts') !== '1') return false;
    return (bool)q('SELECT 1 FROM community_members m JOIN communities c ON c.id = m.community_id WHERE m.user_id = ? AND c.is_active = 1' . ($communityId ? ' AND m.community_id = ' . $communityId : '') . ' LIMIT 1', [$me['id']])->fetch();
}

/** Communities [$me] can post in (compose screen). GET /app/feed/communities */
function h_app_feed_communities(): void
{
    $me = app_auth();
    $rows = $me['role'] === 'astrologer'
        ? q('SELECT * FROM communities WHERE astrologer_id = ? AND is_active = 1 ORDER BY id', [$me['id']])->fetchAll()
        : (social_setting('community_user_posts') === '1'
            ? q('SELECT c.* FROM communities c JOIN community_members m ON m.community_id = c.id WHERE m.user_id = ? AND c.is_active = 1 ORDER BY c.sort_order, c.id', [$me['id']])->fetchAll()
            : []);
    json_out(['items' => array_map(fn($c) => ['id' => (int)$c['id'], 'name' => $c['name'], 'image' => $c['image']], $rows),
        'approval' => $me['role'] === 'user' && social_setting('community_post_approval') === '1']);
}

function load_post(int $id, array $me): array
{
    [$vis, $args] = post_visibility_sql($me);
    $p = q(POST_SELECT . ' WHERE p.id = ?' . $vis, array_merge([$id], $args))->fetch();
    if (!$p) fail('This post is no longer available', 404);
    return $p;
}

/** POST /app/posts {community_id, body, image?} (JSON or multipart with an "image" file) */
function h_app_create_post(): void
{
    $me = app_auth();
    $b = body();
    $communityId = (int)($b['community_id'] ?? 0);
    if (!q('SELECT 1 FROM communities WHERE id = ? AND is_active = 1', [$communityId])->fetch()) fail('Please choose a community');
    if (!feed_can_post($me, $communityId)) {
        fail($me['role'] === 'astrologer' ? 'You can post only in your own community' : (social_setting('community_user_posts') !== '1'
            ? 'Posting is turned off right now' : 'Join this community to post in it'), 403);
    }
    $text = spam_guard($me, (string)($b['body'] ?? ''), 'post');
    if (mb_strlen($text) > 3000) fail('Post is too long (max 3000 characters)');
    $files = uploaded_files('image');
    $image = $files ? save_image($files[0], 'community') : null;
    $pending = $me['role'] === 'user' && social_setting('community_post_approval') === '1';
    q('INSERT INTO community_posts (community_id, author_type, astrologer_id, user_id, body, image, status, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, NOW())', [
        $communityId, $me['role'], $me['role'] === 'astrologer' ? $me['id'] : null, $me['role'] === 'user' ? $me['id'] : null,
        $text, $image, $pending ? 'pending' : 'visible',
    ]);
    $post = q(POST_SELECT . ' WHERE p.id = ?', [db()->lastInsertId()])->fetch();
    json_out(['post' => post_out($post, $me), 'message' => $pending ? 'Thanks! Your post will appear after a quick review.' : 'Posted'], 201);
}

/** POST /app/posts/{id}/like — toggles. */
function h_app_like_post(string $id): void
{
    $me = app_auth();
    $p = load_post((int)$id, $me);
    $had = (bool)q('SELECT 1 FROM post_likes WHERE post_id = ? AND owner_type = ? AND owner_id = ?', [$p['id'], $me['role'], $me['id']])->fetch();
    if ($had) q('DELETE FROM post_likes WHERE post_id = ? AND owner_type = ? AND owner_id = ?', [$p['id'], $me['role'], $me['id']]);
    else q('INSERT IGNORE INTO post_likes (post_id, owner_type, owner_id, created_at) VALUES (?, ?, ?, NOW())', [$p['id'], $me['role'], $me['id']]);
    q('UPDATE community_posts SET likes_count = (SELECT COUNT(*) FROM post_likes WHERE post_id = ?) WHERE id = ?', [$p['id'], $p['id']]);
    json_out(['liked' => !$had, 'likes' => (int)q('SELECT likes_count FROM community_posts WHERE id = ?', [$p['id']])->fetchColumn()]);
}

/** POST /app/posts/{id}/share — counts the share and returns the text to share. */
function h_app_share_post(string $id): void
{
    $me = app_viewer();
    $p = load_post((int)$id, $me);
    q('UPDATE community_posts SET shares_count = shares_count + 1 WHERE id = ?', [$p['id']]);
    $app = app_setting('dharm_app_name', 'Astrovani') ?: 'Astrovani';
    $link = trim(app_setting('app_share_link', '') ?: app_setting('play_store_url', ''));
    $author = post_author($p)['name'];
    $text = mb_strimwidth((string)$p['body'], 0, 400, '…') . "\n\n— $author, {$p['community_name']} on $app" . ($link ? "\n$link" : '');
    json_out(['text' => $text, 'shares' => (int)$p['shares_count'] + 1]);
}

/** POST /app/posts/{id}/delete — the author, or the astrologer who runs the community. */
function h_app_delete_post(string $id): void
{
    $me = app_auth();
    $p = load_post((int)$id, $me);
    $out = post_out($p, $me);
    if (!$out['can_delete']) fail('You can delete only your own posts', 403);
    q("UPDATE community_posts SET is_active = 0, status = 'hidden' WHERE id = ?", [$p['id']]);
    json_out(['ok' => true]);
}

/** POST /app/posts/{id}/pin — community host pins / unpins. */
function h_app_pin_post(string $id): void
{
    $me = app_auth('astrologer');
    $p = load_post((int)$id, $me);
    if ((int)$p['community_host'] !== $me['id']) fail('Only the community host can pin posts', 403);
    q('UPDATE community_posts SET is_pinned = 1 - is_pinned WHERE id = ?', [$p['id']]);
    json_out(['pinned' => !$p['is_pinned']]);
}

function comment_out(array $c, array $me, array $post): array
{
    $mine = $me['role'] !== 'guest' && $c['owner_type'] === $me['role'] && (int)$c['owner_id'] === $me['id'];
    $p = person_name($c['owner_type'], (int)$c['owner_id']);
    $postAuthor = post_author($post);
    $host = $me['role'] === 'astrologer' && (int)($post['community_host'] ?? 0) === $me['id'];
    $postMine = $me['role'] !== 'guest' && $postAuthor['type'] === $me['role'] && $postAuthor['id'] === $me['id'];
    return [
        'id' => (int)$c['id'], 'body' => $c['body'], 'created_at' => iso($c['created_at']),
        'author' => ($p ?? ['type' => $c['owner_type'], 'id' => (int)$c['owner_id'], 'name' => $c['name'], 'photo' => null, 'verified' => false])
            + ['is_host' => $c['owner_type'] === 'astrologer' && (int)$c['owner_id'] === (int)($post['community_host'] ?? 0)],
        'mine' => $mine, 'can_delete' => $mine || $host || $postMine, 'can_report' => !$mine && $me['role'] !== 'guest',
    ];
}

/** GET /app/posts/{id}/comments?after_id= */
function h_app_post_comments(string $id): void
{
    $me = app_viewer();
    $p = load_post((int)$id, $me);
    $sql = "SELECT * FROM post_comments WHERE post_id = ? AND status = 'visible'" . hidden_sql(hidden_people($me), 'owner_type', 'owner_id');
    $after = (int)($_GET['after_id'] ?? 0);
    $rows = $after
        ? q("$sql AND id > ? ORDER BY id ASC LIMIT 100", [$p['id'], $after])->fetchAll()
        : array_reverse(q("$sql ORDER BY id DESC LIMIT 100", [$p['id']])->fetchAll());
    json_out(['items' => array_map(fn($c) => comment_out($c, $me, $p), $rows), 'comments' => (int)$p['comments_count']]);
}

/** POST /app/posts/{id}/comments {body} */
function h_app_add_comment(string $id): void
{
    $me = app_auth();
    $p = load_post((int)$id, $me);
    if ($p['status'] !== 'visible') fail('Comments open once the post is approved');
    $author = post_author($p);
    if ($author['type'] !== 'admin') block_guard($me, $author['type'], $author['id']);
    $text = spam_guard($me, (string)(body()['body'] ?? ''), 'comment');
    if (mb_strlen($text) > 1000) fail('Comment is too long (max 1000 characters)');
    q('INSERT INTO post_comments (post_id, owner_type, owner_id, name, body, created_at) VALUES (?, ?, ?, ?, ?, NOW())',
        [$p['id'], $me['role'], $me['id'], $me['row']['name'] ?: 'Devotee', $text]);
    $c = q('SELECT * FROM post_comments WHERE id = ?', [db()->lastInsertId()])->fetch();
    q("UPDATE community_posts SET comments_count = (SELECT COUNT(*) FROM post_comments WHERE post_id = ? AND status = 'visible') WHERE id = ?", [$p['id'], $p['id']]);

    // Tell the post's author (not for their own comments)
    if (in_array($author['type'], ['user', 'astrologer'], true) && !($author['type'] === $me['role'] && $author['id'] === $me['id'])) {
        notify_event($author['type'] === 'user' ? 'post_comment' : 'astro_post_comment', $author['type'], $author['id'],
            ['from' => $me['row']['name'] ?: 'Someone', 'comment' => mb_strimwidth($text, 0, 120, '…'), 'community' => $p['community_name']],
            ['dedupe' => "pc:{$p['id']}:" . intdiv(time(), 600), 'data' => ['type' => 'community', 'post_id' => (string)$p['id'], 'community_id' => (string)$p['community_id']]]);
    }
    json_out(['comment' => comment_out($c, $me, $p), 'comments' => (int)$p['comments_count'] + 1], 201);
}

/** POST /app/comments/{id}/delete — the writer, the post author or the community host. */
function h_app_delete_comment(string $id): void
{
    $me = app_auth();
    $c = q('SELECT * FROM post_comments WHERE id = ?', [(int)$id])->fetch();
    if (!$c) fail('Comment not found', 404);
    $p = load_post((int)$c['post_id'], $me);
    if (!comment_out($c, $me, $p)['can_delete']) fail('You can delete only your own comments', 403);
    q("UPDATE post_comments SET status = 'hidden' WHERE id = ?", [$c['id']]);
    q("UPDATE community_posts SET comments_count = (SELECT COUNT(*) FROM post_comments WHERE post_id = ? AND status = 'visible') WHERE id = ?", [$p['id'], $p['id']]);
    json_out(['ok' => true]);
}

/* ================= content reports ================= */

/**
 * For POST /app/report with {content_type, content_id}: who wrote it, a text preview, and auto-hide.
 * Returns [target_type, target_id, preview] or fails.
 */
function report_content_target(array $me, string $type, int $id): array
{
    switch ($type) {
        case 'post':
            $p = q('SELECT * FROM community_posts WHERE id = ?', [$id])->fetch();
            if (!$p || $p['author_type'] === 'admin') fail('This post cannot be reported');
            return [$p['author_type'], (int)($p['author_type'] === 'user' ? $p['user_id'] : $p['astrologer_id']), $p['body']];
        case 'comment':
            $c = q('SELECT * FROM post_comments WHERE id = ?', [$id])->fetch();
            if (!$c) fail('Comment not found', 404);
            return [$c['owner_type'], (int)$c['owner_id'], $c['body']];
        case 'live_comment':
            $c = q('SELECT * FROM live_comments WHERE id = ?', [$id])->fetch();
            if (!$c) fail('Message not found', 404);
            return [$c['sender_type'], (int)$c['sender_id'], $c['body']];
        case 'message':
            $m = q('SELECT m.*, c.user_id, c.astrologer_id FROM messages m JOIN conversations c ON c.id = m.conversation_id WHERE m.id = ?', [$id])->fetch();
            $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
            if (!$m || (int)$m[$col] !== $me['id'] || $m['sender_type'] === 'system') fail('Message not found', 404);
            return [$m['sender_type'], (int)($m['sender_type'] === 'user' ? $m['user_id'] : $m['astrologer_id']), $m['body']];
    }
    fail('Unknown content');
}

/** After a content report: hide the post / comment once enough different people reported it. */
function report_auto_hide(string $type, int $id): void
{
    $limit = (int)social_setting('spam_auto_hide_reports');
    $count = (int)q("SELECT COUNT(DISTINCT reporter_type, reporter_id) FROM reports WHERE content_type = ? AND content_id = ?", [$type, $id])->fetchColumn();
    if ($type === 'post') q('UPDATE community_posts SET reports_count = ? WHERE id = ?', [$count, $id]);
    if ($type === 'comment') q('UPDATE post_comments SET reports_count = ? WHERE id = ?', [$count, $id]);
    if ($limit <= 0 || $count < $limit) return;
    if ($type === 'post') q("UPDATE community_posts SET status = 'hidden' WHERE id = ? AND status = 'visible'", [$id]);
    if ($type === 'comment') {
        q("UPDATE post_comments SET status = 'hidden' WHERE id = ?", [$id]);
        $postId = (int)q('SELECT post_id FROM post_comments WHERE id = ?', [$id])->fetchColumn();
        q("UPDATE community_posts SET comments_count = (SELECT COUNT(*) FROM post_comments WHERE post_id = ? AND status = 'visible') WHERE id = ?", [$postId, $postId]);
    }
    if ($type === 'live_comment') q("UPDATE live_comments SET status = 'hidden', hidden_at = NOW() WHERE id = ?", [$id]);
}

/** Admin "Hide content" from a report. */
function hide_reported_content(?string $type, ?int $id): void
{
    if (!$type || !$id) return;
    match ($type) {
        'post' => q("UPDATE community_posts SET status = 'hidden' WHERE id = ?", [$id]),
        'comment' => q("UPDATE post_comments SET status = 'hidden' WHERE id = ?", [$id]),
        'live_comment' => q("UPDATE live_comments SET status = 'hidden', hidden_at = NOW() WHERE id = ?", [$id]),
        default => null,
    };
}

/* ================= live: reactions, gifts, moderation ================= */

function live_session_or_fail(int $id): array
{
    $s = q('SELECT * FROM live_sessions WHERE id = ?', [$id])->fetch();
    if (!$s) fail('Live session not found', 404);
    return $s;
}

/** Extra fields for GET /app/live/{id}: gifts allowed, reactions, likes, comments on/off, am I muted / host. */
function live_social_payload(array $s, array $me): array
{
    $host = $me['role'] === 'astrologer' && (int)$s['astrologer_id'] === $me['id'];
    return [
        'can_gift' => social_setting('gifts_enabled') === '1' && $s['astrologer_id'] && !$host,
        'reactions' => live_reactions(),
        'likes' => (int)$s['likes_count'],
        'gifts_total' => money($s['gifts_total']),
        'comments_enabled' => (bool)$s['comments_enabled'],
        'muted' => $me['role'] === 'user' && live_is_muted((int)$s['id'], $me['id'], $s),
        'is_host' => $host,
    ];
}

function live_is_muted(int $sessionId, int $userId, array $s): bool
{
    if (q('SELECT 1 FROM live_mutes WHERE session_id = ? AND user_id = ?', [$sessionId, $userId])->fetch()) return true;
    return $s['astrologer_id'] && is_blocked_between('user', $userId, 'astrologer', (int)$s['astrologer_id']);
}

/** Checks before a viewer comments in a live session (muted, blocked, comments off, spam). Returns the text. */
function live_comment_guard(array $s, array $me, string $text): string
{
    $host = $me['role'] === 'astrologer' && (int)$s['astrologer_id'] === $me['id'];
    if (!$host) {
        if (!$s['comments_enabled']) fail('The host has turned off comments for now');
        if ($me['role'] === 'user' && live_is_muted((int)$s['id'], $me['id'], $s)) fail('The host has muted you in this live session');
    }
    return spam_guard($me, $text, 'live');
}

/** POST /app/live/{id}/react {emoji} */
function h_app_live_react(string $id): void
{
    $me = app_auth();
    $s = live_session_or_fail((int)$id);
    if ($s['status'] !== 'live') fail('This live session has ended');
    $emoji = trim((string)(body()['emoji'] ?? ''));
    if (!in_array($emoji, live_reactions(), true)) $emoji = live_reactions()[0] ?? '❤️';
    // Up to 15 reactions per 10 seconds per person reach the others; extra taps only animate locally.
    $recent = (int)q("SELECT COUNT(*) FROM live_comments WHERE session_id = ? AND sender_type = ? AND sender_id = ? AND kind = 'reaction' AND created_at > (NOW() - INTERVAL 10 SECOND)",
        [$s['id'], $me['role'], $me['id']])->fetchColumn();
    if ($recent < 15) {
        q("INSERT INTO live_comments (session_id, sender_type, sender_id, name, body, kind, created_at) VALUES (?, ?, ?, ?, ?, 'reaction', NOW())",
            [$s['id'], $me['role'], $me['id'], $me['row']['name'] ?: 'Devotee', $emoji]);
        q('UPDATE live_sessions SET likes_count = likes_count + 1 WHERE id = ?', [$s['id']]);
    }
    json_out(['ok' => true, 'likes' => (int)q('SELECT likes_count FROM live_sessions WHERE id = ?', [$s['id']])->fetchColumn()]);
}

function gift_public(array $g): array
{
    return ['id' => (int)$g['id'], 'name' => $g['name'], 'icon' => $g['icon'], 'image' => $g['image'], 'price' => money($g['price']), 'animation' => $g['animation']];
}

/** GET /app/gifts — catalogue + wallet balance. */
function h_app_gifts(): void
{
    $me = app_viewer();
    $balance = 0.0;
    if ($me['role'] === 'user') $balance = round((float)$me['row']['wallet_balance'] + (float)$me['row']['bonus_balance'], 2);
    json_out([
        'enabled' => social_setting('gifts_enabled') === '1',
        'items' => array_map('gift_public', q('SELECT * FROM gifts WHERE is_active = 1 ORDER BY sort_order, price, id')->fetchAll()),
        'balance' => $balance,
    ]);
}

/**
 * Takes the gift price from the user's wallet and records the astrologer's share.
 * Returns the gift row. Fails with 402 when the balance is too low.
 */
function send_gift(array $me, int $giftId, int $astroId, ?int $liveId, ?int $convId): array
{
    if (social_setting('gifts_enabled') !== '1') fail('Gifts are turned off right now');
    $g = q('SELECT * FROM gifts WHERE id = ? AND is_active = 1', [$giftId])->fetch();
    if (!$g) fail('This gift is not available', 404);
    block_guard($me, 'astrologer', $astroId);
    $price = round((float)$g['price'], 2);
    $pct = social_setting('gift_commission_percent');
    $commission = $pct !== '' && is_numeric($pct) ? max(0, min(100, (float)$pct)) : commission_for($astroId);
    $astroName = (string)q('SELECT name FROM astrologers WHERE id = ?', [$astroId])->fetchColumn();

    db()->beginTransaction();
    try {
        if ($price > 0 && !wallet_debit($me['id'], $price, 'gift', "Gift {$g['icon']} {$g['name']} to $astroName", null, 'gift', (int)$g['id'], false)) {
            db()->rollBack();
            fail('Not enough balance in your wallet. Please recharge to send this gift.', 402);
        }
        q('INSERT INTO gift_sends (gift_id, gift_name, icon, user_id, astrologer_id, live_session_id, conversation_id, price, astro_earning, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())',
            [$g['id'], $g['name'], $g['icon'], $me['id'], $astroId, $liveId, $convId, $price, round($price * (1 - $commission / 100), 2)]);
        db()->commit();
    } catch (Throwable $e) {
        if (db()->inTransaction()) db()->rollBack();
        throw $e;
    }
    log_activity('user', $me['id'], 'gift_sent', "{$g['name']} ₹$price to astrologer #$astroId");
    return $g;
}

/** POST /app/live/{id}/gift {gift_id} */
function h_app_live_gift(string $id): void
{
    $me = app_auth('user');
    $s = live_session_or_fail((int)$id);
    if ($s['status'] !== 'live') fail('This live session has ended');
    if (!$s['astrologer_id']) fail('Gifts can be sent only to an astrologer\'s live session');
    $g = send_gift($me, (int)(body()['gift_id'] ?? 0), (int)$s['astrologer_id'], (int)$s['id'], null);
    q("INSERT INTO live_comments (session_id, sender_type, sender_id, name, body, kind, amount, gift_id, extra, created_at) VALUES (?, 'user', ?, ?, ?, 'gift', ?, ?, ?, NOW())", [
        $s['id'], $me['id'], $me['row']['name'] ?: 'Devotee', "sent {$g['name']} {$g['icon']}", $g['price'], $g['id'],
        json_encode(['icon' => $g['icon'], 'image' => $g['image'], 'animation' => $g['animation'], 'name' => $g['name']], JSON_UNESCAPED_UNICODE),
    ]);
    q('UPDATE live_sessions SET gifts_total = gifts_total + ? WHERE id = ?', [$g['price'], $s['id']]);
    json_out(['ok' => true, 'gift' => gift_public($g), 'balance' => wallet_balance_of($me['id'])], 201);
}

/** POST /app/conversations/{id}/gift {gift_id} — appears in the chat as a gift message. */
function h_app_chat_gift(string $id): void
{
    $me = app_auth('user');
    $conv = my_conversation($me, (int)$id);
    $g = send_gift($me, (int)(body()['gift_id'] ?? 0), (int)$conv['astrologer_id'], null, (int)$conv['id']);
    $msg = add_message((int)$conv['id'], 'user', '[gift]' . json_encode(['name' => $g['name'], 'icon' => $g['icon'], 'image' => $g['image'], 'animation' => $g['animation'], 'price' => money($g['price'])], JSON_UNESCAPED_UNICODE));
    notify_event('astro_gift_received', 'astrologer', (int)$conv['astrologer_id'], ['from' => $me['row']['name'] ?: 'A user', 'gift' => "{$g['icon']} {$g['name']}", 'amount' => money($g['price'])],
        ['data' => ['type' => 'chat', 'conversation_id' => (string)$conv['id']]]);
    json_out(['message' => $msg, 'gift' => gift_public($g), 'balance' => wallet_balance_of($me['id'])], 201);
}

function wallet_balance_of(int $userId): float
{
    return round((float)q('SELECT wallet_balance + bonus_balance FROM app_users WHERE id = ?', [$userId])->fetchColumn(), 2);
}

/** POST /app/live/{id}/moderate {action: delete|mute|unmute|block|comments_off|comments_on, comment_id?} — host only. */
function h_app_live_moderate(string $id): void
{
    $me = app_auth('astrologer');
    $s = live_session_or_fail((int)$id);
    if ((int)$s['astrologer_id'] !== $me['id']) fail('Only the host can moderate this live session', 403);
    $b = body();
    $action = (string)($b['action'] ?? '');
    if (in_array($action, ['comments_off', 'comments_on'], true)) {
        q('UPDATE live_sessions SET comments_enabled = ? WHERE id = ?', [$action === 'comments_on' ? 1 : 0, $s['id']]);
        json_out(['ok' => true, 'comments_enabled' => $action === 'comments_on']);
    }
    $c = q('SELECT * FROM live_comments WHERE id = ? AND session_id = ?', [(int)($b['comment_id'] ?? 0), $s['id']])->fetch();
    if (!$c) fail('Message not found', 404);
    $userId = $c['sender_type'] === 'user' ? (int)$c['sender_id'] : 0;
    switch ($action) {
        case 'delete':
            q("UPDATE live_comments SET status = 'hidden', hidden_at = NOW() WHERE id = ?", [$c['id']]);
            break;
        case 'mute':
        case 'block':
            if (!$userId) fail('Only viewers can be muted or blocked');
            q('INSERT IGNORE INTO live_mutes (session_id, user_id, created_at) VALUES (?, ?, NOW())', [$s['id'], $userId]);
            // Their messages disappear for everyone
            q("UPDATE live_comments SET status = 'hidden', hidden_at = NOW() WHERE session_id = ? AND sender_type = 'user' AND sender_id = ? AND kind = 'comment' AND status = 'visible'", [$s['id'], $userId]);
            if ($action === 'block') {
                q("INSERT IGNORE INTO user_blocks (blocker_type, blocker_id, blocked_type, blocked_id, created_at) VALUES ('astrologer', ?, 'user', ?, NOW())", [$me['id'], $userId]);
            }
            break;
        case 'unmute':
            q('DELETE FROM live_mutes WHERE session_id = ? AND user_id = ?', [$s['id'], $userId]);
            break;
        default:
            fail('Unknown action');
    }
    json_out(['ok' => true]);
}

/* ================= astrologer gift earnings ================= */

function gift_earnings(int $astroId, ?string $since = null): float
{
    return (float)q('SELECT COALESCE(SUM(astro_earning), 0) FROM gift_sends WHERE astrologer_id = ?' . ($since ? ' AND created_at >= ?' : ''),
        $since ? [$astroId, $since] : [$astroId])->fetchColumn();
}

/* ================= admin: Community & Safety ================= */

function h_admin_community_settings(): void
{
    require_admin();
    $s = all_settings();
    $out = [];
    foreach (SOCIAL_DEFAULTS as $k => $d) $out[$k] = array_key_exists($k, $s) ? (string)$s[$k] : $d;
    $today = date('Y-m-d 00:00:00');
    $out['stats'] = [
        'posts_today' => (int)q('SELECT COUNT(*) FROM community_posts WHERE created_at >= ?', [$today])->fetchColumn(),
        'pending_posts' => (int)q("SELECT COUNT(*) FROM community_posts WHERE status = 'pending' AND is_active = 1")->fetchColumn(),
        'hidden_posts' => (int)q("SELECT COUNT(*) FROM community_posts WHERE status = 'hidden' AND is_active = 1")->fetchColumn(),
        'comments_today' => (int)q('SELECT COUNT(*) FROM post_comments WHERE created_at >= ?', [$today])->fetchColumn(),
        'open_content_reports' => (int)q("SELECT COUNT(*) FROM reports WHERE content_type IS NOT NULL AND status IN ('open','reviewing')")->fetchColumn(),
        'blocks' => (int)q('SELECT COUNT(*) FROM user_blocks')->fetchColumn(),
        'gifts_month' => money(q('SELECT COALESCE(SUM(price), 0) FROM gift_sends WHERE created_at >= ?', [date('Y-m-01 00:00:00')])->fetchColumn()),
        'gift_count_month' => (int)q('SELECT COUNT(*) FROM gift_sends WHERE created_at >= ?', [date('Y-m-01 00:00:00')])->fetchColumn(),
    ];
    json_out($out);
}

function h_admin_community_save_settings(): void
{
    require_admin();
    $b = body();
    foreach (SOCIAL_DEFAULTS as $k => $d) {
        if (!array_key_exists($k, $b)) continue;
        $v = trim((string)$b[$k]);
        if (in_array($k, ['community_user_posts', 'community_post_approval', 'gifts_enabled', 'spam_block_links', 'spam_block_phone'], true)) {
            $v = in_array($v, ['1', 'true', 'on'], true) ? '1' : '0';
        } elseif (in_array($k, ['spam_max_per_minute', 'spam_auto_hide_reports'], true)) {
            if (!ctype_digit($v) || (int)$v > 1000) fail('Limits must be whole numbers (0 turns the check off)');
        } elseif ($k === 'gift_commission_percent') {
            if ($v !== '' && (!is_numeric($v) || (float)$v < 0 || (float)$v > 100)) fail('Gift commission must be between 0 and 100, or empty');
        } elseif ($k === 'live_reactions') {
            $list = array_values(array_unique(array_filter(array_map('trim', explode(',', $v)))));
            if (!$list) fail('Add at least one live reaction emoji');
            $v = implode(',', array_slice($list, 0, 8));
        } elseif ($k === 'spam_banned_words') {
            $v = implode(', ', array_values(array_unique(array_filter(array_map(fn($w) => mb_strtolower(trim($w)), explode(',', $v))))));
        }
        set_setting($k, mb_substr($v, 0, 4000));
    }
    h_admin_community_settings();
}

/** Admin approves / hides a post quickly: POST /admin/community/posts/{id} {status}. */
function h_admin_community_post_status(string $id): void
{
    require_admin();
    $status = (string)(body()['status'] ?? '');
    if (!in_array($status, ['visible', 'hidden'], true)) fail('Invalid status');
    q('UPDATE community_posts SET status = ? WHERE id = ?', [$status, (int)$id]);
    json_out(['ok' => true]);
}

/** Admin resources for community moderation (merged into resources()). */
function social_resources(): array
{
    $postStatus = ['visible' => 'Visible', 'pending' => 'Waiting for approval', 'hidden' => 'Hidden'];
    return [
        'post_comments' => [
            'label' => 'Post Comments', 'singular' => 'Comment', 'icon' => 'message-circle', 'group' => 'Community',
            'table' => 'post_comments', 'order' => 'id DESC', 'search' => ['body', 'name'],
            'list' => ['post_id', 'name', 'owner_type', 'body', 'reports_count', 'status', 'created_at'], 'toggles' => [], 'filters' => ['status', 'owner_type'],
            'can_create' => false,
            'help' => 'Comments on community posts. Set Status to Hidden to remove one from the app.',
            'fields' => [
                ['name' => 'post_id', 'label' => 'Post #', 'type' => 'readonly'],
                ['name' => 'name', 'label' => 'Written by', 'type' => 'readonly'],
                ['name' => 'owner_type', 'label' => 'Account type', 'type' => 'select', 'options' => ['user' => 'User', 'astrologer' => 'Astrologer'], 'readonly' => true],
                ['name' => 'body', 'label' => 'Comment', 'type' => 'textarea', 'required' => true],
                ['name' => 'status', 'label' => 'Status', 'type' => 'select', 'default' => 'visible', 'options' => ['visible' => 'Visible', 'hidden' => 'Hidden']],
                ['name' => 'reports_count', 'label' => 'Reports', 'type' => 'readonly'],
                ['name' => 'created_at', 'label' => 'Written at', 'type' => 'readonly'],
            ],
        ],
        'live_comments' => [
            'label' => 'Live Chat Messages', 'singular' => 'Live message', 'icon' => 'messages-square', 'group' => 'Community',
            'table' => 'live_comments', 'order' => 'id DESC', 'search' => ['body', 'name'],
            'list' => ['session_id', 'name', 'kind', 'body', 'amount', 'status', 'created_at'], 'toggles' => [], 'filters' => ['session_id', 'kind', 'status'],
            'can_create' => false,
            'help' => 'Comments, gifts and reactions in live sessions. Set Status to Hidden to remove a message from the live chat.',
            'fields' => [
                ['name' => 'session_id', 'label' => 'Live session', 'type' => 'ref', 'ref' => 'live_sessions', 'readonly' => true],
                ['name' => 'name', 'label' => 'From', 'type' => 'readonly'],
                ['name' => 'kind', 'label' => 'Type', 'type' => 'select', 'options' => ['comment' => 'Comment', 'gift' => 'Gift', 'reaction' => 'Reaction', 'donation' => 'Donation', 'join' => 'Joined'], 'readonly' => true],
                ['name' => 'body', 'label' => 'Message', 'type' => 'readonly'],
                ['name' => 'amount', 'label' => 'Amount', 'type' => 'readonly'],
                ['name' => 'status', 'label' => 'Status', 'type' => 'select', 'default' => 'visible', 'options' => ['visible' => 'Visible', 'hidden' => 'Hidden']],
                ['name' => 'created_at', 'label' => 'Sent at', 'type' => 'readonly'],
            ],
            'after_save' => 'hook_live_comment',
        ],
        'gifts' => [
            'label' => 'Gifts', 'singular' => 'Gift', 'icon' => 'gift', 'group' => 'Community',
            'table' => 'gifts', 'order' => 'sort_order, price, id', 'search' => ['name'],
            'list' => ['icon', 'name', 'price', 'animation', 'is_active', 'sort_order'], 'toggles' => ['is_active'], 'filters' => [],
            'help' => 'Digital gifts users send to astrologers in live sessions and chats. The price comes from the user\'s wallet; the astrologer earns it minus commission (Community & Safety settings).',
            'fields' => [
                ['name' => 'name', 'label' => 'Name', 'type' => 'text', 'required' => true],
                ['name' => 'icon', 'label' => 'Emoji', 'type' => 'text', 'required' => true, 'placeholder' => '🪔'],
                ['name' => 'image', 'label' => 'Picture (optional, shown instead of the emoji)', 'type' => 'image'],
                ['name' => 'price', 'label' => 'Price (₹)', 'type' => 'number', 'required' => true, 'default' => 11],
                ['name' => 'animation', 'label' => 'Animation', 'type' => 'select', 'default' => 'float', 'options' => GIFT_ANIMATIONS],
                ['name' => 'is_active', 'label' => 'Available', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'gift_sends' => [
            'label' => 'Gift History', 'singular' => 'Gift sent', 'icon' => 'heart-handshake', 'group' => 'Community',
            'table' => 'gift_sends', 'order' => 'id DESC', 'search' => ['gift_name'],
            'list' => ['icon', 'gift_name', 'user_id', 'astrologer_id', 'live_session_id', 'price', 'astro_earning', 'created_at'], 'toggles' => [], 'filters' => ['astrologer_id'],
            'can_create' => false,
            'fields' => [
                ['name' => 'icon', 'label' => 'Gift', 'type' => 'readonly'],
                ['name' => 'gift_name', 'label' => 'Name', 'type' => 'readonly'],
                ['name' => 'user_id', 'label' => 'From user', 'type' => 'ref', 'ref' => 'app_users', 'readonly' => true],
                ['name' => 'astrologer_id', 'label' => 'To astrologer', 'type' => 'ref', 'ref' => 'astrologers', 'readonly' => true],
                ['name' => 'live_session_id', 'label' => 'Live session', 'type' => 'ref', 'ref' => 'live_sessions', 'readonly' => true],
                ['name' => 'price', 'label' => 'Price', 'type' => 'readonly'],
                ['name' => 'astro_earning', 'label' => 'Astrologer earning', 'type' => 'readonly'],
                ['name' => 'created_at', 'label' => 'Sent at', 'type' => 'readonly'],
            ],
        ],
    ];
}

/** Admin hid a live message from the Live Chat Messages list: the apps remove it on their next refresh. */
function hook_live_comment(array $row, ?array $before): void
{
    if (($row['status'] ?? '') === 'hidden' && ($before['status'] ?? '') !== 'hidden') {
        q('UPDATE live_comments SET hidden_at = NOW() WHERE id = ?', [$row['id']]);
    }
}

/** Whether reported content is currently hidden (admin Reports page). */
function report_content_hidden(?string $type, ?int $id): ?bool
{
    if (!$type || !$id) return null;
    $status = match ($type) {
        'post' => q('SELECT status FROM community_posts WHERE id = ?', [$id])->fetchColumn(),
        'comment' => q('SELECT status FROM post_comments WHERE id = ?', [$id])->fetchColumn(),
        'live_comment' => q('SELECT status FROM live_comments WHERE id = ?', [$id])->fetchColumn(),
        default => null,
    };
    return $status === null || $status === false ? null : $status === 'hidden';
}

/* ================= chat: video sharing ================= */

/** POST /app/conversations/{id}/video (multipart "video"): stored as a message "[video]uploads/chat/...". */
function h_app_send_video(string $id): void
{
    $me = app_auth();
    my_conversation($me, (int)$id);
    $files = uploaded_files('video');
    if (!$files) fail('Please choose a video');
    $f = $files[0];
    if ($f['error'] !== UPLOAD_ERR_OK) fail('Video upload failed (it may be too large for the server)');
    $max = 25;
    if ($f['size'] > $max * 1024 * 1024) fail("Video must be under $max MB");
    $ext = strtolower(pathinfo((string)$f['name'], PATHINFO_EXTENSION));
    if (!in_array($ext, ['mp4', 'mov', '3gp', 'webm', 'm4v'], true)) fail('Please send an MP4, MOV, 3GP or WEBM video');
    $mime = function_exists('mime_content_type') ? (string)@mime_content_type($f['tmp_name']) : 'video/mp4';
    if ($mime !== '' && !str_starts_with($mime, 'video/') && $mime !== 'application/octet-stream') fail('This file is not a video');
    $dir = __DIR__ . '/../uploads/chat';
    if (!is_dir($dir)) mkdir($dir, 0755, true);
    $name = date('Ymd') . '-' . bin2hex(random_bytes(8)) . '.' . ($ext === 'mov' ? 'mov' : $ext);
    if (!move_uploaded_file($f['tmp_name'], "$dir/$name")) fail('Could not save the video', 500);
    h_app_send_message($id, "[video]uploads/chat/$name");
}
