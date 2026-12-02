<?php
declare(strict_types=1);

/*
 * DharmSetu app API (user app + pandit app).
 * All content is managed from the admin panel (see resources.php).
 */

const LIVE_VIEWER_WINDOW = 30; // seconds

/* ================= helpers ================= */

function youtube_id(?string $url): ?string
{
    if (!$url) return null;
    if (preg_match('~(?:youtu\.be/|v=|/embed/|/live/|/shorts/)([A-Za-z0-9_-]{11})~', $url, $m)) return $m[1];
    return null;
}

function money($v): float
{
    return round((float)$v, 2);
}

function temple_public(array $t, bool $full = false): array
{
    $out = [
        'id' => (int)$t['id'], 'name' => $t['name'], 'deity' => $t['deity'], 'city' => $t['city'], 'state' => $t['state'],
        'image' => $t['image'], 'open_time' => $t['open_time'], 'close_time' => $t['close_time'],
        'open_now' => temple_open_now($t['open_time'] ?? null, $t['close_time'] ?? null),
        'is_live' => (bool)$t['is_live'] && youtube_id($t['live_url']) !== null,
        'rating' => round((float)$t['rating'], 1), 'rating_count' => (int)$t['rating_count'],
        'followers_count' => (int)$t['followers_count'], 'is_featured' => (bool)$t['is_featured'],
        'accepts_donation' => (bool)$t['accepts_donation'],
    ];
    if ($full) {
        $out += [
            'address' => $t['address'], 'description' => $t['description'], 'map_url' => $t['map_url'],
            'live_url' => $t['live_url'], 'youtube_id' => youtube_id($t['live_url']),
            'images' => array_values(array_filter([$t['image'], $t['image2'] ?? null, $t['image3'] ?? null, $t['image4'] ?? null])),
            'lat' => $t['lat'] !== null ? (float)$t['lat'] : null, 'lon' => $t['lon'] !== null ? (float)$t['lon'] : null,
            'phone' => $t['phone'] ?? null, 'timings_note' => $t['timings_note'] ?? null,
            'facilities' => array_values(array_filter(array_map('trim', explode(',', (string)($t['facilities'] ?? ''))))),
        ];
    }
    return $out;
}

/** "05:00 AM" / "11:00 PM" → open right now? (null when the times are missing or not readable) */
function temple_open_now(?string $open, ?string $close): ?bool
{
    $o = $open ? strtotime('today ' . $open) : false;
    $c = $close ? strtotime('today ' . $close) : false;
    if (!$o || !$c) return null;
    $now = time();
    return $c > $o ? ($now >= $o && $now < $c) : ($now >= $o || $now < $c);
}

function pooja_public(array $p): array
{
    return [
        'id' => (int)$p['id'], 'name' => $p['name'], 'category' => $p['category'], 'description' => $p['description'],
        'image' => $p['image'], 'price' => money($p['price']), 'duration_minutes' => (int)$p['duration_minutes'],
        'temple_id' => $p['temple_id'] ? (int)$p['temple_id'] : null, 'temple_name' => $p['temple_name'] ?? null,
        'astrologer_id' => $p['astrologer_id'] ? (int)$p['astrologer_id'] : null, 'pandit_name' => $p['pandit_name'] ?? null,
        'packages' => pooja_packages($p), 'benefits' => text_lines($p['benefits'] ?? null), 'includes' => text_lines($p['includes'] ?? null),
        'is_featured' => (bool)($p['is_featured'] ?? false),
    ];
}

function is_following(int $userId, string $type, int $id): bool
{
    return (bool)q('SELECT 1 FROM follows WHERE user_id = ? AND target_type = ? AND target_id = ?', [$userId, $type, $id])->fetch();
}

function upi_link(float $amount, string $note): ?string
{
    $upi = app_setting('upi_id', '');
    if ($upi === '') return null;
    return 'upi://pay?' . http_build_query([
        'pa' => $upi, 'pn' => app_setting('upi_name', 'DharmSetu'), 'am' => number_format($amount, 2, '.', ''),
        'cu' => 'INR', 'tn' => mb_substr($note, 0, 60),
    ], '', '&', PHP_QUERY_RFC3986);
}

function live_viewers(int $sessionId): int
{
    return (int)q('SELECT COUNT(*) FROM live_presence WHERE session_id = ? AND last_seen >= (NOW() - INTERVAL ' . LIVE_VIEWER_WINDOW . ' SECOND)', [$sessionId])->fetchColumn();
}

function session_public(array $s, ?array $me = null): array
{
    $host = null;
    if ($s['astrologer_id']) {
        $a = q('SELECT id, name, designation, photo FROM astrologers WHERE id = ?', [$s['astrologer_id']])->fetch();
        if ($a) $host = ['type' => 'astrologer', 'id' => (int)$a['id'], 'name' => $a['name'], 'subtitle' => $a['designation'], 'photo' => $a['photo']];
    }
    $temple = $s['temple_id'] ? q('SELECT id, name, image FROM temples WHERE id = ?', [$s['temple_id']])->fetch() : null;
    if (!$host && $temple) $host = ['type' => 'temple', 'id' => (int)$temple['id'], 'name' => $temple['name'], 'subtitle' => 'Temple', 'photo' => $temple['image']];

    return [
        'id' => (int)$s['id'], 'kind' => 'session', 'title' => $s['title'], 'description' => $s['description'],
        'source' => $s['source'], 'youtube_url' => $s['youtube_url'], 'youtube_id' => youtube_id($s['youtube_url']),
        'thumbnail' => $s['thumbnail'] ?: ($temple['image'] ?? null), 'status' => $s['status'],
        'host' => $host, 'temple_id' => $s['temple_id'] ? (int)$s['temple_id'] : null,
        'community_id' => $s['community_id'] ? (int)$s['community_id'] : null,
        'viewers' => live_viewers((int)$s['id']), 'started_at' => iso($s['started_at']),
    ];
}

/** Live temples (YouTube) + live sessions, as one list for "Live Darshan". */
function live_now(int $limit = 20): array
{
    $out = [];
    foreach (q("SELECT * FROM live_sessions WHERE status = 'live' ORDER BY started_at DESC LIMIT $limit")->fetchAll() as $s) {
        $out[] = session_public($s);
    }
    foreach (q("SELECT * FROM temples WHERE is_active = 1 AND is_live = 1 ORDER BY sort_order LIMIT $limit")->fetchAll() as $t) {
        if (!youtube_id($t['live_url'])) continue;
        $out[] = [
            'id' => (int)$t['id'], 'kind' => 'temple', 'title' => $t['name'], 'description' => 'Live Darshan',
            'source' => 'youtube', 'youtube_url' => $t['live_url'], 'youtube_id' => youtube_id($t['live_url']),
            'thumbnail' => $t['image'], 'status' => 'live',
            'host' => ['type' => 'temple', 'id' => (int)$t['id'], 'name' => $t['name'], 'subtitle' => $t['city'], 'photo' => $t['image']],
            'temple_id' => (int)$t['id'], 'community_id' => null, 'viewers' => null, 'started_at' => null,
        ];
    }
    return $out;
}

function community_public(array $c, int $userId): array
{
    $live = q("SELECT id FROM live_sessions WHERE community_id = ? AND status = 'live' ORDER BY id DESC LIMIT 1", [$c['id']])->fetchColumn();
    $host = $c['astrologer_id'] ? q('SELECT id, name, photo FROM astrologers WHERE id = ?', [$c['astrologer_id']])->fetch() : null;
    return [
        'id' => (int)$c['id'], 'name' => $c['name'], 'description' => $c['description'], 'image' => $c['image'] ?: ($host['photo'] ?? null),
        'members_count' => (int)$c['members_count'], 'is_member' => (bool)($c['is_member'] ?? false),
        'live_session_id' => $live ? (int)$live : null,
        'pandit' => $host ? ['id' => (int)$host['id'], 'name' => $host['name'], 'photo' => $host['photo']] : null,
        'temple_id' => $c['temple_id'] ? (int)$c['temple_id'] : null,
        'member_avatars' => array_column(q('SELECT u.name FROM community_members m JOIN app_users u ON u.id = m.user_id WHERE m.community_id = ? ORDER BY m.created_at DESC LIMIT 4', [$c['id']])->fetchAll(), 'name'),
    ];
}

/* ================= config & home ================= */

function h_dharm_config(): void
{
    $s = all_settings();
    $agora = cfg('agora') ?: [];
    json_out([
        'app_name' => $s['dharm_app_name'] ?? 'Astrovani',
        'tagline' => $s['dharm_tagline'] ?? '',
        'splash_quote' => $s['dharm_splash_quote'] ?? '',
        'onboard_title' => $s['dharm_onboard_title'] ?? '',
        'onboard_text' => $s['dharm_onboard_text'] ?? '',
        'onboard_image' => $s['dharm_onboard_image'] ?? '',
        'logo' => $s['logo'] ?? '',
        'currency_symbol' => $s['currency_symbol'] ?? '₹',
        'support_phone' => ($s['app_support_phone'] ?? '') ?: ($s['contact_phone'] ?? ''),
        'free_mode' => ($s['consult_free_mode'] ?? '1') === '1',
        'agora_app_id' => $agora['app_id'] ?? '',
        'upi_enabled' => !empty($s['upi_id']),
        'donation_amounts' => array_values(array_filter(array_map('intval', explode(',', $s['donation_amounts'] ?? '101,501,1001,5001')))),
        'donation_note' => $s['donation_note'] ?? '',
        'skills' => ASTRO_SKILLS,
        'languages' => ASTRO_LANGUAGES,
        'signs' => array_map(fn($k, $v) => ['key' => $k, 'label' => $v], array_keys(SIGNS), SIGNS),
        'poll' => ['chat_ms' => 1500, 'astro_ms' => 3000, 'call_ms' => 2000, 'live_ms' => 2500],
    ] + astrovani_config() + login_config() + appearance_config() + push_config() + community_config());
}

function h_dharm_home(): void
{
    $me = app_viewer();
    $banners = q('SELECT * FROM banners WHERE is_active = 1 ORDER BY sort_order, id DESC LIMIT 8')->fetchAll();
    $temples = q('SELECT * FROM temples WHERE is_active = 1 ORDER BY is_featured DESC, sort_order, followers_count DESC LIMIT 8')->fetchAll();
    $pandits = q('SELECT ' . ASTRO_SELECT . ' FROM astrologers a WHERE a.is_visible = 1 ORDER BY online_now DESC, a.followers_count DESC, a.sort_order LIMIT 8')->fetchAll();
    $poojas = q('SELECT p.*, t.name AS temple_name FROM poojas p LEFT JOIN temples t ON t.id = p.temple_id WHERE p.is_active = 1 ORDER BY p.sort_order, p.id DESC LIMIT 6')->fetchAll();
    $tracks = q('SELECT * FROM media_tracks WHERE is_active = 1 ORDER BY plays DESC, sort_order LIMIT 6')->fetchAll();

    $out = [
        'user_name' => $me['row']['name'],
        'banners' => array_map(fn($b) => [
            'id' => (int)$b['id'], 'title' => $b['title'], 'subtitle' => $b['subtitle'], 'image' => $b['image'],
            'button_text' => $b['button_text'] ?: 'View Now', 'link_type' => $b['link_type'],
            'link_id' => $b['link_id'] ? (int)$b['link_id'] : null, 'link_url' => $b['link_url'],
        ], $banners),
        'live' => array_slice(live_now(), 0, 8),
        'temples' => array_map('temple_public', $temples),
        'pandits' => array_map('astro_public', $pandits),
        'poojas' => array_map('pooja_public', $poojas),
        'tracks' => array_map('track_public', $tracks),
    ];
    $out['banners'] = tr_items($out['banners'], ['title', 'subtitle', 'button_text']);
    $out['live'] = tr_items($out['live'], ['title', 'description']);
    $out['temples'] = tr_items($out['temples'], ['name', 'deity', 'city']);
    $out['pandits'] = tr_items($out['pandits'], ['designation', 'short_bio']);
    $out['poojas'] = tr_items($out['poojas'], ['name', 'temple_name']);
    $out['tracks'] = tr_items($out['tracks'], ['title', 'deity']);
    json_out($out);
}

/* ================= temples & follow ================= */

function h_dharm_temples(): void
{
    app_viewer();
    $where = ['is_active = 1'];
    $args = [];
    $tab = $_GET['tab'] ?? 'all';
    if ($tab === 'featured') $where[] = 'is_featured = 1';
    if ($tab === 'live') $where[] = "is_live = 1 AND live_url IS NOT NULL AND live_url <> ''";
    if (!empty($_GET['city'])) {
        $where[] = 'city = ?';
        $args[] = $_GET['city'];
    }
    if (!empty($_GET['q'])) {
        $where[] = '(name LIKE ? OR city LIKE ? OR deity LIKE ?)';
        $like = '%' . $_GET['q'] . '%';
        array_push($args, $like, $like, $like);
    }
    $order = $tab === 'popular' ? 'followers_count DESC, rating DESC' : 'is_featured DESC, sort_order, id DESC';
    $rows = q('SELECT * FROM temples WHERE ' . implode(' AND ', $where) . " ORDER BY $order LIMIT 200", $args)->fetchAll();
    json_out([
        'items' => tr_items(array_map('temple_public', $rows), ['name', 'deity', 'city', 'state']),
        'cities' => array_column(q("SELECT DISTINCT city FROM temples WHERE is_active = 1 AND city IS NOT NULL AND city <> '' ORDER BY city")->fetchAll(), 'city'),
    ]);
}

function h_dharm_temple(string $id): void
{
    $me = app_viewer();
    $t = q('SELECT * FROM temples WHERE id = ? AND is_active = 1', [(int)$id])->fetch();
    if (!$t) fail('Temple not found', 404);
    $out = temple_public($t, true);
    $out['schedule'] = array_map(fn($s) => ['name' => $s['name'], 'time' => $s['time_label']],
        q('SELECT * FROM temple_schedule WHERE temple_id = ? ORDER BY sort_order, id', [$t['id']])->fetchAll());
    $out['poojas'] = array_map('pooja_public', q('SELECT p.*, a.name AS pandit_name FROM poojas p LEFT JOIN astrologers a ON a.id = p.astrologer_id
        WHERE p.temple_id = ? AND p.is_active = 1 ORDER BY p.sort_order, p.id DESC', [$t['id']])->fetchAll());
    $out['pandits'] = array_map('astro_public', q('SELECT ' . ASTRO_SELECT . ' FROM astrologers a WHERE a.temple_id = ? AND a.is_visible = 1 ORDER BY online_now DESC', [$t['id']])->fetchAll());
    $out['is_following'] = $me['role'] === 'user' && is_following($me['id'], 'temple', (int)$t['id']);
    $out['donation_categories'] = (int)q('SELECT COUNT(*) FROM donation_categories WHERE is_active = 1 AND (temple_id IS NULL OR temple_id = ?)', [$t['id']])->fetchColumn();
    $out['recent_donors'] = donor_feed(['temple_id' => (int)$t['id']], 5);
    $session = q("SELECT * FROM live_sessions WHERE temple_id = ? AND status = 'live' ORDER BY id DESC LIMIT 1", [$t['id']])->fetch();
    $out['live_session'] = $session ? session_public($session) : null;
    $out = tr_item($out, ['name', 'deity', 'city', 'state', 'address', 'description']);
    $out['schedule'] = tr_items($out['schedule'], ['name']);
    $out['poojas'] = tr_items($out['poojas'], ['name', 'description']);
    $out['pandits'] = tr_items($out['pandits'], ['designation', 'short_bio']);
    json_out($out);
}

function h_dharm_follow(): void
{
    $me = app_auth('user');
    $b = body();
    $type = $b['type'] ?? '';
    $id = (int)($b['id'] ?? 0);
    $table = ['astrologer' => 'astrologers', 'temple' => 'temples'][$type] ?? null;
    if (!$table || !q("SELECT id FROM $table WHERE id = ?", [$id])->fetch()) fail('Not found', 404);

    if (is_following($me['id'], $type, $id)) {
        q('DELETE FROM follows WHERE user_id = ? AND target_type = ? AND target_id = ?', [$me['id'], $type, $id]);
        $following = false;
    } else {
        q('INSERT IGNORE INTO follows (user_id, target_type, target_id) VALUES (?, ?, ?)', [$me['id'], $type, $id]);
        $following = true;
    }
    q("UPDATE $table SET followers_count = (SELECT COUNT(*) FROM follows WHERE target_type = ? AND target_id = ?) WHERE id = ?", [$type, $id, $id]);
    json_out(['following' => $following, 'followers_count' => (int)q("SELECT followers_count FROM $table WHERE id = ?", [$id])->fetchColumn()]);
}

function followers_list(string $type, int $id): array
{
    $rows = q('SELECT u.id, u.name, u.last_seen_at, f.created_at FROM follows f JOIN app_users u ON u.id = f.user_id
               WHERE f.target_type = ? AND f.target_id = ? ORDER BY f.created_at DESC LIMIT 200', [$type, $id])->fetchAll();
    return array_map(fn($r) => [
        'id' => (int)$r['id'], 'name' => $r['name'], 'followed_at' => iso($r['created_at']), 'last_seen_at' => iso($r['last_seen_at']),
    ], $rows);
}

function h_dharm_astro_followers(string $id): void
{
    app_viewer();
    $total = (int)q("SELECT COUNT(*) FROM follows WHERE target_type = 'astrologer' AND target_id = ?", [(int)$id])->fetchColumn();
    json_out(['total' => $total, 'items' => followers_list('astrologer', (int)$id)]);
}

/* ================= e-pooja & bookings ================= */

function h_dharm_poojas(): void
{
    app_viewer();
    $where = ['p.is_active = 1'];
    $args = [];
    if (!empty($_GET['category'])) {
        $where[] = 'p.category = ?';
        $args[] = $_GET['category'];
    }
    if (!empty($_GET['temple_id'])) {
        $where[] = 'p.temple_id = ?';
        $args[] = (int)$_GET['temple_id'];
    }
    $rows = q('SELECT p.*, t.name AS temple_name, a.name AS pandit_name FROM poojas p
               LEFT JOIN temples t ON t.id = p.temple_id LEFT JOIN astrologers a ON a.id = p.astrologer_id
               WHERE ' . implode(' AND ', $where) . ' ORDER BY p.sort_order, p.id DESC LIMIT 200', $args)->fetchAll();
    json_out(['items' => tr_items(array_map('pooja_public', $rows), ['name', 'description', 'temple_name'])]);
}

function booking_public(array $b): array
{
    return [
        'id' => (int)$b['id'], 'pooja_name' => $b['pooja_name'], 'pooja_id' => $b['pooja_id'] ? (int)$b['pooja_id'] : null,
        'temple_name' => $b['temple_name'] ?? null, 'pandit_name' => $b['pandit_name'] ?? null,
        'devotee_name' => $b['devotee_name'], 'gotra' => $b['gotra'], 'phone' => $b['phone'],
        'booking_date' => $b['booking_date'], 'notes' => $b['notes'], 'amount' => money($b['amount']),
        'status' => $b['status'], 'payment_status' => $b['payment_status'], 'created_at' => iso($b['created_at']),
        'booking_code' => $b['booking_code'] ?? null, 'package_name' => $b['package_name'] ?? null, 'method' => $b['method'] ?? null,
        'paid_at' => iso($b['paid_at'] ?? null), 'video_url' => $b['video_url'] ?? null, 'admin_note' => $b['admin_note'] ?? null,
        'upi_link' => $b['payment_status'] === 'unpaid' && (float)$b['amount'] > 0 && ($b['method'] ?? null) === null ? upi_link((float)$b['amount'], 'Pooja booking #' . $b['id']) : null,
    ];
}

const BOOKING_SELECT = 'SELECT b.*, t.name AS temple_name, a.name AS pandit_name FROM pooja_bookings b
    LEFT JOIN temples t ON t.id = b.temple_id LEFT JOIN astrologers a ON a.id = b.astrologer_id';

function h_dharm_create_booking(): void
{
    $me = app_auth('user');
    $b = body();
    $p = q('SELECT * FROM poojas WHERE id = ? AND is_active = 1', [(int)($b['pooja_id'] ?? 0)])->fetch();
    if (!$p) fail('Pooja not available', 404);
    $name = str_in($b, 'devotee_name', 120);
    $phone = str_in($b, 'phone', 30);
    $date = str_in($b, 'booking_date', 10);
    if (!$name) fail('Please enter the devotee name');
    if (!$phone || !preg_match('/^[0-9+\-\s()]{7,20}$/', $phone)) fail('Please enter a valid phone number');
    if (!$date || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $date) || $date < date('Y-m-d')) fail('Please choose a valid pooja date');

    q('INSERT INTO pooja_bookings (user_id, pooja_id, pooja_name, temple_id, astrologer_id, devotee_name, gotra, phone, booking_date, notes, amount)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', [
        $me['id'], $p['id'], $p['name'], $p['temple_id'], $p['astrologer_id'], $name, str_in($b, 'gotra', 80), $phone, $date,
        str_in($b, 'notes', 1000), $p['price'],
    ]);
    $id = (int)db()->lastInsertId();
    notify_event('pooja_booked', 'user', $me['id'], ['pooja' => $p['name'], 'date' => date('d M Y', strtotime($date)), 'amount' => number_format((float)$p['price'])],
        ['dedupe' => 'pooja_new:' . $id, 'data' => ['type' => 'pooja']]);
    json_out(booking_public(q(BOOKING_SELECT . ' WHERE b.id = ?', [$id])->fetch()), 201);
}

function h_dharm_bookings(): void
{
    $me = app_auth('user');
    json_out(['items' => array_map('booking_public', q(BOOKING_SELECT . ' WHERE b.user_id = ? ORDER BY b.id DESC LIMIT 100', [$me['id']])->fetchAll())]);
}

function h_dharm_booking_payment(string $id): void
{
    $me = app_auth('user');
    $ref = str_in(body(), 'payment_ref', 80);
    if (!$ref) fail('Please enter the UPI transaction / UTR number');
    q("UPDATE pooja_bookings SET payment_status = 'submitted', payment_ref = ? WHERE id = ? AND user_id = ? AND payment_status = 'unpaid'", [$ref, (int)$id, $me['id']]);
    json_out(booking_public(q(BOOKING_SELECT . ' WHERE b.id = ? AND b.user_id = ?', [(int)$id, $me['id']])->fetch()));
}

/* ================= donations ================= */

function donation_public(array $d): array
{
    return [
        'id' => (int)$d['id'], 'purpose' => $d['purpose'], 'amount' => money($d['amount']), 'temple_name' => $d['temple_name'] ?? null,
        'payment_status' => $d['payment_status'], 'created_at' => iso($d['created_at']),
        'upi_link' => $d['payment_status'] === 'unpaid' ? upi_link((float)$d['amount'], 'Donation #' . $d['id']) : null,
    ];
}

function h_dharm_donate(): void
{
    $me = app_auth('user');
    $b = body();
    $amount = (float)($b['amount'] ?? 0);
    if ($amount < 1 || $amount > 1000000) fail('Please enter a valid amount');
    $templeId = !empty($b['temple_id']) ? (int)$b['temple_id'] : null;
    if ($templeId && !q('SELECT id FROM temples WHERE id = ?', [$templeId])->fetch()) $templeId = null;
    $sessionId = !empty($b['live_session_id']) ? (int)$b['live_session_id'] : null;
    $session = $sessionId ? q('SELECT * FROM live_sessions WHERE id = ?', [$sessionId])->fetch() : null;
    $showName = !isset($b['show_name']) || !empty($b['show_name']);
    $name = str_in($b, 'donor_name', 120) ?: $me['row']['name'];

    $purpose = str_in($b, 'purpose', 160);
    if (!$purpose) {
        $purpose = $session ? 'Live: ' . $session['title'] : ($templeId ? 'Temple Seva' : 'General Seva');
    }

    q('INSERT INTO donations (user_id, temple_id, astrologer_id, live_session_id, purpose, amount, donor_name, show_name, message)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', [
        $me['id'], $templeId ?: ($session['temple_id'] ?? null), $session['astrologer_id'] ?? null, $session ? (int)$session['id'] : null,
        $purpose, $amount, $name, $showName ? 1 : 0, str_in($b, 'message', 500),
    ]);
    $id = (int)db()->lastInsertId();

    if ($session) {
        q("INSERT INTO live_comments (session_id, sender_type, sender_id, name, body, kind, amount, created_at) VALUES (?, 'user', ?, ?, ?, 'donation', ?, NOW())",
            [$session['id'], $me['id'], $showName ? $name : 'A devotee', 'offered ₹' . (int)$amount . ' 🙏', $amount]);
    }
    json_out(donation_public(q('SELECT d.*, t.name AS temple_name FROM donations d LEFT JOIN temples t ON t.id = d.temple_id WHERE d.id = ?', [$id])->fetch()), 201);
}

function h_dharm_donations(): void
{
    $me = app_auth('user');
    $rows = q('SELECT d.*, t.name AS temple_name FROM donations d LEFT JOIN temples t ON t.id = d.temple_id WHERE d.user_id = ? ORDER BY d.id DESC LIMIT 100', [$me['id']])->fetchAll();
    json_out(['items' => array_map('donation_public', $rows)]);
}

function h_dharm_donation_payment(string $id): void
{
    $me = app_auth('user');
    $ref = str_in(body(), 'payment_ref', 80);
    if (!$ref) fail('Please enter the UPI transaction / UTR number');
    q("UPDATE donations SET payment_status = 'submitted', payment_ref = ? WHERE id = ? AND user_id = ? AND payment_status = 'unpaid'", [$ref, (int)$id, $me['id']]);
    json_out(donation_public(q('SELECT d.*, t.name AS temple_name FROM donations d LEFT JOIN temples t ON t.id = d.temple_id WHERE d.id = ? AND d.user_id = ?', [(int)$id, $me['id']])->fetch()));
}

/* ================= mantra & bhajan ================= */

function track_public(array $t): array
{
    return [
        'id' => (int)$t['id'], 'title' => $t['title'], 'category' => $t['category'], 'deity' => $t['deity'], 'artist' => $t['artist'],
        'audio' => $t['audio'], 'image' => $t['image'], 'duration' => $t['duration'], 'lyrics' => $t['lyrics'], 'plays' => (int)$t['plays'],
    ];
}

function h_dharm_media(): void
{
    app_viewer();
    $where = ['is_active = 1'];
    $args = [];
    if (!empty($_GET['category'])) {
        $where[] = 'category = ?';
        $args[] = $_GET['category'];
    }
    if (!empty($_GET['q'])) {
        $where[] = '(title LIKE ? OR deity LIKE ? OR artist LIKE ?)';
        $like = '%' . $_GET['q'] . '%';
        array_push($args, $like, $like, $like);
    }
    $rows = q('SELECT * FROM media_tracks WHERE ' . implode(' AND ', $where) . ' ORDER BY sort_order, plays DESC, id DESC LIMIT 300', $args)->fetchAll();
    json_out(['items' => tr_items(array_map('track_public', $rows), ['title', 'deity'])]);
}

function h_dharm_media_play(string $id): void
{
    app_viewer();
    q('UPDATE media_tracks SET plays = plays + 1 WHERE id = ?', [(int)$id]);
    json_out(['ok' => true]);
}

/* ================= horoscope ================= */

function h_dharm_horoscope(): void
{
    app_viewer();
    $date = $_GET['date'] ?? date('Y-m-d');
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) $date = date('Y-m-d');
    $items = [];
    foreach (SIGNS as $key => $label) {
        $h = q("SELECT * FROM horoscopes WHERE sign = ? AND period = 'daily' AND for_date <= ? ORDER BY for_date DESC LIMIT 1", [$key, $date])->fetch();
        $items[] = [
            'sign' => $key, 'label' => $label, 'date' => $h['for_date'] ?? null, 'prediction' => $h['prediction'] ?? null,
            'lucky_color' => $h['lucky_color'] ?? null, 'lucky_number' => $h['lucky_number'] ?? null,
        ];
    }
    json_out(['date' => $date, 'items' => tr_items($items, ['prediction', 'lucky_color'])]);
}

/* ================= communities ================= */

function h_dharm_communities(): void
{
    $me = app_viewer();
    $rows = q('SELECT c.*, (m.user_id IS NOT NULL) AS is_member FROM communities c
               LEFT JOIN community_members m ON m.community_id = c.id AND m.user_id = ?
               WHERE c.is_active = 1 ORDER BY c.sort_order, c.members_count DESC', [$me['id']])->fetchAll();
    $all = tr_items(array_map(fn($c) => community_public($c, $me['id']), $rows), ['name', 'description']);
    json_out([
        'mine' => array_values(array_filter($all, fn($c) => $c['is_member'])),
        'discover' => array_values(array_filter($all, fn($c) => !$c['is_member'])),
        'live' => tr_items(live_now(10), ['title']),
    ]);
}

function post_public(array $p): array
{
    $author = null;
    if ($p['author_type'] === 'astrologer' && $p['astrologer_id']) {
        $a = q('SELECT name, photo FROM astrologers WHERE id = ?', [$p['astrologer_id']])->fetch();
        if ($a) $author = ['name' => $a['name'], 'photo' => $a['photo']];
    }
    return ['id' => (int)$p['id'], 'body' => $p['body'], 'image' => $p['image'], 'author' => $author, 'created_at' => iso($p['created_at'])];
}

function h_dharm_community(string $id): void
{
    $me = app_viewer();
    $userId = $me['role'] === 'user' ? $me['id'] : 0;
    $c = q('SELECT c.*, (m.user_id IS NOT NULL) AS is_member FROM communities c
            LEFT JOIN community_members m ON m.community_id = c.id AND m.user_id = ?
            WHERE c.id = ? AND c.is_active = 1', [$userId, (int)$id])->fetch();
    if (!$c) fail('Community not found', 404);
    $out = community_public($c, $userId);
    $out = tr_item($out, ['name', 'description']);
    [$vis, $args] = post_visibility_sql($me);
    $out['posts'] = array_map(fn($p) => post_out($p, $me), q(POST_SELECT . ' WHERE p.community_id = ?' . $vis . ' ORDER BY p.is_pinned DESC, p.id DESC LIMIT 20', array_merge([$c['id']], $args))->fetchAll());
    $out['can_post'] = feed_can_post($me, (int)$c['id']);
    json_out($out);
}

function h_dharm_join(string $id): void
{
    $me = app_auth('user');
    $c = q('SELECT id FROM communities WHERE id = ? AND is_active = 1', [(int)$id])->fetch();
    if (!$c) fail('Community not found', 404);
    $member = (bool)q('SELECT 1 FROM community_members WHERE community_id = ? AND user_id = ?', [$c['id'], $me['id']])->fetch();
    if ($member) q('DELETE FROM community_members WHERE community_id = ? AND user_id = ?', [$c['id'], $me['id']]);
    else q('INSERT IGNORE INTO community_members (community_id, user_id) VALUES (?, ?)', [$c['id'], $me['id']]);
    q('UPDATE communities SET members_count = (SELECT COUNT(*) FROM community_members WHERE community_id = ?) WHERE id = ?', [$c['id'], $c['id']]);
    json_out(['is_member' => !$member, 'members_count' => (int)q('SELECT members_count FROM communities WHERE id = ?', [$c['id']])->fetchColumn()]);
}

/* ================= live darshan / satsang ================= */

function h_dharm_live_list(): void
{
    app_viewer();
    json_out(['items' => tr_items(live_now(50), ['title', 'description'])]);
}

function live_payload(array $s, array $me): array
{
    $out = session_public($s);
    if ($s['source'] === 'agora' && $s['status'] === 'live') {
        $agora = cfg('agora') ?: [];
        $isHost = $me['role'] === 'astrologer' && (int)$s['astrologer_id'] === $me['id'];
        $uid = $isHost ? 1 : 1000 + $me['id'];
        $out['agora'] = [
            'app_id' => $agora['app_id'] ?? '', 'uid' => $uid, 'role' => $isHost ? 'host' : 'audience', 'channel' => $s['channel_name'],
            'token' => !empty($agora['app_certificate']) ? AgoraToken::rtc($agora['app_id'] ?? '', $agora['app_certificate'], (string)$s['channel_name'], $uid, 4 * 3600) : null,
        ];
    }
    $out['top_donors'] = array_map(fn($d) => ['name' => $d['name'], 'amount' => money($d['total'])],
        q("SELECT IF(show_name = 1, donor_name, 'A devotee') AS name, SUM(amount) AS total FROM donations
           WHERE live_session_id = ? AND payment_status <> 'failed' GROUP BY user_id, name ORDER BY total DESC LIMIT 10", [$s['id']])->fetchAll());
    return $out;
}

function touch_presence(int $sessionId, array $me): void
{
    if ($me['role'] !== 'user') return;
    q('INSERT INTO live_presence (session_id, user_id, last_seen) VALUES (?, ?, NOW()) ON DUPLICATE KEY UPDATE last_seen = NOW()', [$sessionId, $me['id']]);
}

function h_dharm_live(string $id): void
{
    $me = app_viewer();
    $s = q('SELECT * FROM live_sessions WHERE id = ?', [(int)$id])->fetch();
    if (!$s) fail('Live session not found', 404);
    touch_presence((int)$s['id'], $me);
    json_out(live_payload($s, $me) + live_social_payload($s, $me));
}

function h_dharm_live_comments(string $id): void
{
    $me = app_viewer();
    $s = q('SELECT * FROM live_sessions WHERE id = ?', [(int)$id])->fetch();
    if (!$s) fail('Live session not found', 404);
    touch_presence((int)$s['id'], $me);
    $after = max(0, (int)($_GET['after_id'] ?? 0));
    // Hidden messages and people the viewer blocked (or who blocked them) are left out.
    $filter = "session_id = ? AND status = 'visible'" . hidden_sql(hidden_people($me), 'sender_type', 'sender_id');
    $rows = $after
        ? q("SELECT * FROM live_comments WHERE $filter AND id > ? ORDER BY id ASC LIMIT 150", [$s['id'], $after])->fetchAll()
        // first load: recent messages only (old reactions are not replayed)
        : array_reverse(q("SELECT * FROM live_comments WHERE $filter AND kind <> 'reaction' ORDER BY id DESC LIMIT 50", [$s['id']])->fetchAll());
    $removed = array_map('intval', q("SELECT id FROM live_comments WHERE session_id = ? AND status = 'hidden' AND hidden_at > (NOW() - INTERVAL 10 MINUTE)", [$s['id']])->fetchAll(PDO::FETCH_COLUMN));
    $latest = (int)q('SELECT COALESCE(MAX(id), 0) FROM live_comments WHERE session_id = ?', [$s['id']])->fetchColumn();
    $viewers = live_viewers((int)$s['id']);
    if ($viewers > (int)$s['peak_viewers']) q('UPDATE live_sessions SET peak_viewers = ? WHERE id = ?', [$viewers, $s['id']]);
    json_out([
        'status' => $s['status'],
        'viewers' => $viewers,
        'comments' => array_map(fn($c) => [
            'id' => (int)$c['id'], 'name' => $c['name'], 'body' => $c['body'], 'kind' => $c['kind'],
            'is_host' => $c['sender_type'] === 'astrologer', 'amount' => $c['amount'] !== null ? money($c['amount']) : null,
            'mine' => $c['sender_type'] === $me['role'] && (int)$c['sender_id'] === $me['id'],
            'from_user' => $c['sender_type'] === 'user',
            'gift' => $c['kind'] === 'gift' ? json_decode((string)$c['extra'], true) : null,
            'created_at' => iso($c['created_at']),
        ], $rows),
        'removed' => $removed,
        'latest_id' => $latest,
        'likes' => (int)$s['likes_count'],
        'gifts_total' => money($s['gifts_total']),
        'comments_enabled' => (bool)$s['comments_enabled'],
        'muted' => $me['role'] === 'user' && live_is_muted((int)$s['id'], $me['id'], $s),
    ]);
}

function h_dharm_live_comment(string $id): void
{
    $me = app_auth();
    $s = q("SELECT * FROM live_sessions WHERE id = ? AND status = 'live'", [(int)$id])->fetch();
    if (!$s) fail('This live session has ended');
    $text = live_comment_guard($s, $me, (string)(body()['body'] ?? ''));
    q('INSERT INTO live_comments (session_id, sender_type, sender_id, name, body, created_at) VALUES (?, ?, ?, ?, ?, NOW())',
        [$s['id'], $me['role'], $me['id'], $me['row']['name'], mb_substr($text, 0, 300)]);
    json_out(['ok' => true, 'id' => (int)db()->lastInsertId()], 201);
}

/* ================= pandit app ================= */

function h_pandit_bookings(): void
{
    $me = app_auth('astrologer');
    $where = 'b.astrologer_id = ?';
    $args = [$me['id']];
    if (!empty($_GET['status'])) {
        $where .= ' AND b.status = ?';
        $args[] = $_GET['status'];
    }
    json_out(['items' => array_map('booking_public', q(BOOKING_SELECT . " WHERE $where ORDER BY b.booking_date ASC, b.id DESC LIMIT 200", $args)->fetchAll())]);
}

function h_pandit_update_booking(string $id): void
{
    $me = app_auth('astrologer');
    $status = body()['status'] ?? '';
    if (!in_array($status, ['confirmed', 'completed', 'cancelled'], true)) fail('Invalid status');
    q('UPDATE pooja_bookings SET status = ? WHERE id = ? AND astrologer_id = ?', [$status, (int)$id, $me['id']]);
    json_out(booking_public(q(BOOKING_SELECT . ' WHERE b.id = ?', [(int)$id])->fetch()));
}

function h_pandit_followers(): void
{
    $me = app_auth('astrologer');
    $total = (int)q("SELECT COUNT(*) FROM follows WHERE target_type = 'astrologer' AND target_id = ?", [$me['id']])->fetchColumn();
    json_out(['total' => $total, 'items' => followers_list('astrologer', $me['id'])]);
}

function h_pandit_communities(): void
{
    $me = app_auth('astrologer');
    $rows = q('SELECT * FROM communities WHERE astrologer_id = ? AND is_active = 1 ORDER BY id', [$me['id']])->fetchAll();
    json_out(['items' => array_map(fn($c) => community_public($c, 0), $rows)]);
}

function h_pandit_post(): void
{
    h_app_create_post();
}

function h_pandit_live_start(): void
{
    $me = app_auth('astrologer');
    if (empty((cfg('agora') ?: [])['app_id'])) fail('Live streaming is not configured yet (Agora App ID missing)', 503);
    $b = body();
    $title = str_in($b, 'title', 160) ?: 'Live Satsang with ' . $me['row']['name'];
    $communityId = !empty($b['community_id']) ? (int)$b['community_id'] : null;
    if ($communityId && !q('SELECT id FROM communities WHERE id = ? AND astrologer_id = ?', [$communityId, $me['id']])->fetch()) $communityId = null;
    if (!$communityId) $communityId = q('SELECT id FROM communities WHERE astrologer_id = ? AND is_active = 1 ORDER BY id LIMIT 1', [$me['id']])->fetchColumn() ?: null;

    // end any previous live session of this pandit
    q("UPDATE live_sessions SET status = 'ended', ended_at = NOW() WHERE astrologer_id = ? AND source = 'agora' AND status = 'live'", [$me['id']]);
    q("INSERT INTO live_sessions (title, description, source, astrologer_id, temple_id, community_id, status, started_at)
       VALUES (?, ?, 'agora', ?, ?, ?, 'live', NOW())", [$title, str_in($b, 'description', 500), $me['id'], $me['row']['temple_id'] ?? null, $communityId]);
    $id = (int)db()->lastInsertId();
    q('UPDATE live_sessions SET channel_name = ? WHERE id = ?', ['live_' . $id . '_' . bin2hex(random_bytes(4)), $id]);
    notify_live_started($id);
    json_out(live_payload(q('SELECT * FROM live_sessions WHERE id = ?', [$id])->fetch(), $me), 201);
}

function h_pandit_live_end(string $id): void
{
    $me = app_auth('astrologer');
    q("UPDATE live_sessions SET status = 'ended', ended_at = NOW() WHERE id = ? AND astrologer_id = ? AND status = 'live'", [(int)$id, $me['id']]);
    $s = q('SELECT * FROM live_sessions WHERE id = ?', [(int)$id])->fetch();
    json_out(['ok' => true, 'peak_viewers' => (int)($s['peak_viewers'] ?? 0)]);
}

function h_pandit_summary(): void
{
    $me = app_auth('astrologer');
    $id = $me['id'];
    json_out([
        'followers' => (int)q("SELECT COUNT(*) FROM follows WHERE target_type = 'astrologer' AND target_id = ?", [$id])->fetchColumn(),
        'pending_bookings' => (int)q("SELECT COUNT(*) FROM pooja_bookings WHERE astrologer_id = ? AND status = 'pending'", [$id])->fetchColumn(),
        'upcoming_bookings' => (int)q("SELECT COUNT(*) FROM pooja_bookings WHERE astrologer_id = ? AND status IN ('pending','confirmed') AND booking_date >= CURDATE()", [$id])->fetchColumn(),
        'communities' => (int)q('SELECT COUNT(*) FROM communities WHERE astrologer_id = ? AND is_active = 1', [$id])->fetchColumn(),
        'live_session_id' => ($l = q("SELECT id FROM live_sessions WHERE astrologer_id = ? AND source = 'agora' AND status = 'live' ORDER BY id DESC LIMIT 1", [$id])->fetchColumn()) ? (int)$l : null,
        'donations_total' => money(q("SELECT COALESCE(SUM(amount),0) FROM donations WHERE astrologer_id = ? AND payment_status IN ('submitted','paid')", [$id])->fetchColumn()),
    ]);
}

/* ================= admin: DharmSetu app settings ================= */

const DHARM_SETTING_KEYS = ['dharm_app_name', 'dharm_tagline', 'dharm_splash_quote', 'dharm_onboard_title', 'dharm_onboard_text',
    'upi_id', 'upi_name', 'donation_amounts', 'donation_note', 'donor_feed_enabled', 'donor_feed_show_amounts', 'donation_receipt_note', 'premium_enabled',
    'payment_gateway', 'commission_percent', 'min_withdrawal', 'min_recharge', 'shipping_charge', 'free_shipping_above', 'cod_max_amount',
    'welcome_bonus', 'referral_bonus', 'page_terms', 'page_privacy', 'page_refund', 'page_about', 'page_faq'];

function h_admin_dharm_settings(): void
{
    require_admin();
    $s = all_settings();
    $out = [];
    foreach (DHARM_SETTING_KEYS as $k) $out[$k] = $s[$k] ?? '';
    $out['dharm_onboard_image'] = $s['dharm_onboard_image'] ?? '';
    json_out($out + login_settings_admin($s) + appearance_settings_admin($s));
}

function h_admin_save_dharm_settings(): void
{
    require_admin();
    $b = body();
    $appearance = appearance_writes($b); // validated before anything is saved
    save_login_settings($b); // validates first: a rejected save changes nothing
    foreach ($appearance as $k => $v) set_setting($k, $v);
    foreach (DHARM_SETTING_KEYS as $k) {
        if (!array_key_exists($k, $b)) continue;
        $v = mb_substr(trim((string)$b[$k]), 0, str_starts_with($k, 'page_') ? 30000 : 1000);
        if (str_starts_with($k, 'page_') && $v !== app_setting($k, '')) set_setting($k . '_updated', date('Y-m-d H:i:s'));
        set_setting($k, $v);
    }
    $files = uploaded_files('dharm_onboard_image');
    $current = all_settings();
    if ($files) {
        delete_upload($current['dharm_onboard_image'] ?? null);
        set_setting('dharm_onboard_image', save_image($files[0], 'site'));
    } elseif (!empty($b['remove_dharm_onboard_image'])) {
        delete_upload($current['dharm_onboard_image'] ?? null);
        set_setting('dharm_onboard_image', '');
    }
    h_admin_dharm_settings();
}
