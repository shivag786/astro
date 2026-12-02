<?php
declare(strict_types=1);

/* =====================================================================================
   User management & astrology profiles: activity log, family profiles, personalised
   recommendations, reports (user ↔ astrologer), blocking, and the admin user dashboard.
   ===================================================================================== */

/* ---------------- activity log ---------------- */

/** Records something that is not stored elsewhere (login, profile edit, block…) for the activity timeline. */
function log_activity(string $type, int $id, string $action, ?string $detail = null, ?string $actor = null): void
{
    try {
        q('INSERT INTO user_activity (owner_type, owner_id, action, detail, actor, ip, created_at) VALUES (?, ?, ?, ?, ?, ?, NOW())',
            [$type, $id, $action, $detail !== null ? mb_substr($detail, 0, 255) : null, $actor, client_ip()]);
    } catch (Throwable $e) {
        error_log('log_activity: ' . $e->getMessage());
    }
}

function admin_actor(): string
{
    $a = require_admin();
    return 'admin:' . $a['name'];
}

/* ---------------- zodiac knowledge for recommendations ---------------- */

/** sign => [element, ruling planet, lucky colour, lucky number, lucky day, gemstone, mantra, traits, best-matching signs, remedy, product words, pooja words] */
const SIGN_INFO = [
    'aries' => ['Fire', 'Mars', 'Red', 9, 'Tuesday', 'Red Coral', 'Om Angarakaya Namah', 'Bold, energetic and a natural leader', ['leo', 'sagittarius'], 'Offer red flowers to Lord Hanuman on Tuesdays.', ['coral', 'hanuman', 'red'], ['hanuman', 'mangal']],
    'taurus' => ['Earth', 'Venus', 'White', 6, 'Friday', 'Diamond / Opal', 'Om Shukraya Namah', 'Patient, reliable and fond of comfort', ['virgo', 'capricorn'], 'Donate white sweets or rice on Fridays.', ['opal', 'diamond', 'lakshmi'], ['lakshmi', 'shukra']],
    'gemini' => ['Air', 'Mercury', 'Green', 5, 'Wednesday', 'Emerald', 'Om Budhaya Namah', 'Curious, witty and quick to learn', ['libra', 'aquarius'], 'Feed green grass to cows on Wednesdays.', ['emerald', 'ganesh', 'green'], ['ganesh', 'budh']],
    'cancer' => ['Water', 'Moon', 'Silver', 2, 'Monday', 'Pearl', 'Om Chandraya Namah', 'Caring, intuitive and deeply emotional', ['scorpio', 'pisces'], 'Offer milk to Lord Shiva on Mondays.', ['pearl', 'shiva', 'rudraksha'], ['shiva', 'rudrabhishek']],
    'leo' => ['Fire', 'Sun', 'Gold', 1, 'Sunday', 'Ruby', 'Om Suryaya Namah', 'Confident, generous and warm-hearted', ['aries', 'sagittarius'], 'Offer water to the rising Sun every morning.', ['ruby', 'surya', 'sun'], ['surya', 'navgraha']],
    'virgo' => ['Earth', 'Mercury', 'Green', 5, 'Wednesday', 'Emerald', 'Om Budhaya Namah', 'Practical, analytical and hard-working', ['taurus', 'capricorn'], 'Chant Ganesh mantra and donate green moong on Wednesdays.', ['emerald', 'ganesh'], ['ganesh', 'budh']],
    'libra' => ['Air', 'Venus', 'Pink', 6, 'Friday', 'Diamond / White Sapphire', 'Om Shukraya Namah', 'Charming, fair-minded and diplomatic', ['gemini', 'aquarius'], 'Worship Goddess Lakshmi on Fridays.', ['diamond', 'sapphire', 'lakshmi'], ['lakshmi', 'shukra']],
    'scorpio' => ['Water', 'Mars', 'Maroon', 9, 'Tuesday', 'Red Coral', 'Om Angarakaya Namah', 'Intense, determined and loyal', ['cancer', 'pisces'], 'Recite Hanuman Chalisa on Tuesdays.', ['coral', 'hanuman', 'rudraksha'], ['hanuman', 'mangal']],
    'sagittarius' => ['Fire', 'Jupiter', 'Yellow', 3, 'Thursday', 'Yellow Sapphire', 'Om Gurave Namah', 'Optimistic, adventurous and philosophical', ['aries', 'leo'], 'Donate yellow lentils or turmeric on Thursdays.', ['yellow sapphire', 'pukhraj', 'vishnu'], ['vishnu', 'guru', 'brihaspati']],
    'capricorn' => ['Earth', 'Saturn', 'Navy Blue', 8, 'Saturday', 'Blue Sapphire', 'Om Shanaye Namah', 'Disciplined, ambitious and responsible', ['taurus', 'virgo'], 'Light a mustard-oil lamp under a peepal tree on Saturdays.', ['blue sapphire', 'neelam', 'shani'], ['shani']],
    'aquarius' => ['Air', 'Saturn', 'Electric Blue', 8, 'Saturday', 'Blue Sapphire / Amethyst', 'Om Shanaye Namah', 'Independent, inventive and humanitarian', ['gemini', 'libra'], 'Donate black sesame or blankets on Saturdays.', ['amethyst', 'sapphire', 'shani'], ['shani']],
    'pisces' => ['Water', 'Jupiter', 'Sea Green', 3, 'Thursday', 'Yellow Sapphire', 'Om Gurave Namah', 'Compassionate, artistic and spiritual', ['cancer', 'scorpio'], 'Feed bananas to cows and worship Lord Vishnu on Thursdays.', ['yellow sapphire', 'vishnu', 'tulsi'], ['vishnu', 'satyanarayan']],
];

const FAMILY_RELATIONS = ['self' => 'Self', 'spouse' => 'Spouse', 'son' => 'Son', 'daughter' => 'Daughter', 'father' => 'Father', 'mother' => 'Mother',
    'brother' => 'Brother', 'sister' => 'Sister', 'grandparent' => 'Grandparent', 'friend' => 'Friend', 'other' => 'Other'];

/** GET /app/recommendations?profile_id= : personalised guidance for the user or a family member. */
function h_app_recommendations(): void
{
    $me = app_auth('user');
    $profileId = (int)($_GET['profile_id'] ?? 0);
    if ($profileId) {
        $p = q('SELECT * FROM kundlis WHERE id = ? AND user_id = ?', [$profileId, $me['id']])->fetch();
        if (!$p) fail('Profile not found', 404);
        [$name, $birth] = [$p['name'], $p['birth_date']];
    } else {
        [$name, $birth] = [$me['row']['name'], $me['row']['birth_date']];
    }
    if (empty($birth)) {
        json_out(['needs_birth_details' => true, 'name' => $name]);
    }
    $sign = sun_sign_of($birth);
    [$element, $planet, $color, $number, $day, $gem, $mantra, $traits, $matches, $remedy, $productWords, $poojaWords] = SIGN_INFO[$sign];
    $today = date('Y-m-d');

    // astrologers: matching the user's interests (only with their consent), then online, top rated
    $skills = interest_skills($me['row']);
    $match = $skills ? '(' . implode(' OR ', array_fill(0, count($skills), 'a.skills LIKE ?')) . ')' : "(a.skills LIKE '%Vedic%' OR a.skills LIKE '%Kundli%')";
    $astros = q('SELECT ' . ASTRO_SELECT . " FROM astrologers a WHERE a.is_visible = 1 AND a.approval_status = 'approved' AND a.is_blocked = 0
                 ORDER BY $match DESC, online_now DESC, a.rating DESC, a.total_consultations DESC LIMIT 6", array_map(fn($s) => "%$s%", $skills))->fetchAll();
    // products matching the sign's gemstone / deity
    $likes = implode(' OR ', array_fill(0, count($productWords), '(p.name LIKE ? OR p.subtitle LIKE ?)'));
    $args = [];
    foreach ($productWords as $w) array_push($args, "%$w%", "%$w%");
    $products = q("SELECT p.*, c.name AS category_name FROM products p LEFT JOIN product_categories c ON c.id = p.category_id WHERE p.is_active = 1 AND ($likes)
                   ORDER BY p.is_bestseller DESC, p.sold_count DESC LIMIT 6", $args)->fetchAll();
    $plikes = implode(' OR ', array_fill(0, count($poojaWords), 'name LIKE ?'));
    $poojas = q("SELECT id, name, price, image FROM poojas WHERE is_active = 1 AND ($plikes) ORDER BY id LIMIT 4", array_map(fn($w) => "%$w%", $poojaWords))->fetchAll();

    json_out([
        'name' => $name, 'profile_id' => $profileId ?: null,
        'personalized' => (bool)$me['row']['personalize'], 'interests' => array_map(fn($k) => INTERESTS[$k][0] ?? $k, json_list($me['row']['interests'] ?? null)),
        'sign' => ['key' => $sign, 'label' => SIGNS[$sign], 'dates' => SIGN_DATES[$sign] ?? '', 'element' => $element, 'planet' => $planet, 'traits' => $traits,
            'best_matches' => array_map(fn($s) => SIGNS[$s], $matches)],
        'today' => ['date' => $today, 'prediction' => notify_horoscope_text($sign, $today)],
        'lucky' => ['color' => $color, 'number' => $number, 'day' => $day, 'gemstone' => $gem],
        'mantra' => $mantra,
        'remedy' => $remedy,
        'astrologers' => array_map('astro_public', $astros),
        'products' => array_map(fn($p) => ['id' => (int)$p['id'], 'name' => $p['name'], 'price' => (float)$p['price'], 'image' => $p['image'] ?? null], $products),
        'poojas' => array_map(fn($p) => ['id' => (int)$p['id'], 'name' => $p['name'], 'price' => (float)$p['price'], 'image' => $p['image']], $poojas),
    ]);
}

/* ---------------- family profiles (saved kundlis) ---------------- */

/** POST /app/kundli/{id}: edit a family profile. */
function h_kundli_update(string $id): void
{
    $me = app_auth('user');
    $k = q('SELECT * FROM kundlis WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$k) fail('Profile not found', 404);
    $b = body();
    $name = str_in($b, 'name', 120) ?: $k['name'];
    $date = str_in($b, 'birth_date', 10) ?: $k['birth_date'];
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) fail('Please select the date of birth');
    $time = str_in($b, 'birth_time', 5);
    $time = $time && preg_match('/^\d{2}:\d{2}$/', $time) ? $time : substr((string)$k['birth_time'], 0, 5);
    $place = str_in($b, 'place', 150) ?: $k['place'];
    $lat = num_in($b, 'lat') ?? (float)$k['lat'];
    $lon = num_in($b, 'lon') ?? (float)$k['lon'];
    $relation = isset(FAMILY_RELATIONS[$b['relation'] ?? '']) ? $b['relation'] : $k['relation'];
    q('UPDATE kundlis SET name = ?, relation = ?, gender = ?, birth_date = ?, birth_time = ?, place = ?, lat = ?, lon = ?, tz_offset = ? WHERE id = ?', [
        $name, $relation, str_in($b, 'gender', 20) ?? $k['gender'], $date, $time, $place, $lat, $lon, num_in($b, 'tz') ?? (float)$k['tz_offset'], $k['id'],
    ]);
    json_out(kundli_public(q('SELECT * FROM kundlis WHERE id = ?', [$k['id']])->fetch()));
}

/* ---------------- reports (user ↔ astrologer) ---------------- */

const REPORT_REASONS = [
    'abusive' => 'Abusive or rude behaviour', 'fraud' => 'Fraud, scam or asking for money outside the app', 'inappropriate' => 'Inappropriate or sexual content',
    'spam' => 'Spam or advertising', 'fake' => 'Fake profile or false claims', 'privacy' => 'Sharing private details', 'other' => 'Something else',
];

/** POST /app/report {target_id, reason, details, conversation_id}: users report astrologers, astrologers report users. */
function h_app_report(): void
{
    $me = app_auth();
    rate_limit('report:' . $me['role'] . ':' . $me['id'], 20, 86400, 'You have sent many reports today. Our team is reviewing them.');
    $b = body();
    $targetType = $me['role'] === 'user' ? 'astrologer' : 'user';
    $targetId = (int)($b['target_id'] ?? 0);
    // Reporting a post, comment, live message or chat message: the target is whoever wrote it.
    $contentType = in_array($b['content_type'] ?? '', ['post', 'comment', 'live_comment', 'message'], true) ? $b['content_type'] : null;
    $contentId = $contentType ? (int)($b['content_id'] ?? 0) : null;
    $contentText = null;
    if ($contentType) {
        [$targetType, $targetId, $contentText] = report_content_target($me, $contentType, (int)$contentId);
        if ($targetType === $me['role'] && $targetId === $me['id']) fail('You cannot report your own message');
        if (q('SELECT 1 FROM reports WHERE reporter_type = ? AND reporter_id = ? AND content_type = ? AND content_id = ?', [$me['role'], $me['id'], $contentType, $contentId])->fetch()) {
            fail('You already reported this. Our team is reviewing it.');
        }
    }
    $table = $targetType === 'user' ? 'app_users' : 'astrologers';
    if (!$targetId || !q("SELECT id FROM $table WHERE id = ?", [$targetId])->fetch()) fail('Not found', 404);
    $reason = isset(REPORT_REASONS[$b['reason'] ?? '']) ? $b['reason'] : fail('Please choose a reason');
    $details = trim((string)($b['details'] ?? ''));
    if ($reason === 'other' && mb_strlen($details) < 5) fail('Please tell us what happened');
    if (!$contentType && q("SELECT 1 FROM reports WHERE reporter_type = ? AND reporter_id = ? AND target_type = ? AND target_id = ? AND content_type IS NULL AND status IN ('open','reviewing') AND created_at > DATE_SUB(NOW(), INTERVAL 1 DAY)",
        [$me['role'], $me['id'], $targetType, $targetId])->fetch()) {
        fail('You already reported this account. Our team is reviewing it.');
    }
    $conv = !empty($b['conversation_id']) ? (int)$b['conversation_id'] : null;
    if ($conv) {
        $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
        if (!q("SELECT 1 FROM conversations WHERE id = ? AND $col = ?", [$conv, $me['id']])->fetch()) $conv = null;
    }
    q('INSERT INTO reports (reporter_type, reporter_id, target_type, target_id, reason, details, conversation_id, content_type, content_id, content_text) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [$me['role'], $me['id'], $targetType, $targetId, $reason, mb_substr($details, 0, 3000) ?: null, $conv, $contentType, $contentId, $contentText !== null ? mb_substr($contentText, 0, 1000) : null]);
    if ($contentType) report_auto_hide($contentType, (int)$contentId);
    log_activity($me['role'], $me['id'], 'report_filed', REPORT_REASONS[$reason] . " — $targetType #$targetId");
    json_out(['ok' => true, 'message' => 'Thank you. Our team will review this report.'], 201);
}

function h_app_report_reasons(): void
{
    json_out(['items' => array_map(fn($k, $v) => ['key' => $k, 'label' => $v], array_keys(REPORT_REASONS), REPORT_REASONS)]);
}

/* ---------------- admin: reports ---------------- */

function report_people(array $rows): array
{
    $names = ['user' => [], 'astrologer' => []];
    foreach ($rows as $r) {
        $names[$r['reporter_type']][] = (int)$r['reporter_id'];
        $names[$r['target_type']][] = (int)$r['target_id'];
    }
    $out = ['user' => [], 'astrologer' => []];
    foreach (['user' => 'SELECT id, name, phone, email, status, NULL AS photo FROM app_users', 'astrologer' => 'SELECT id, name, phone, email, is_blocked, photo FROM astrologers'] as $t => $sql) {
        $ids = array_unique($names[$t]);
        if (!$ids) continue;
        foreach (q($sql . ' WHERE id IN (' . implode(',', array_map('intval', $ids)) . ')')->fetchAll() as $p) $out[$t][(int)$p['id']] = $p;
    }
    return $out;
}

function h_admin_reports(): void
{
    require_admin();
    $where = [];
    $args = [];
    if (!empty($_GET['status'])) { $where[] = 'status = ?'; $args[] = $_GET['status']; }
    if (!empty($_GET['target_type'])) { $where[] = 'target_type = ?'; $args[] = $_GET['target_type']; }
    if (!empty($_GET['target_id'])) { $where[] = 'target_id = ?'; $args[] = (int)$_GET['target_id']; }
    $sqlWhere = $where ? 'WHERE ' . implode(' AND ', $where) : '';
    $limit = 30;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $total = (int)q("SELECT COUNT(*) FROM reports $sqlWhere", $args)->fetchColumn();
    $rows = q("SELECT * FROM reports $sqlWhere ORDER BY FIELD(status,'open','reviewing','resolved','dismissed'), id DESC LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();
    $people = report_people($rows);
    $person = function (string $t, int $id) use ($people) {
        $p = $people[$t][$id] ?? null;
        $count = (int)q("SELECT COUNT(*) FROM reports WHERE target_type = ? AND target_id = ?", [$t, $id])->fetchColumn();
        return ['type' => $t, 'id' => $id, 'name' => $p['name'] ?? "Deleted $t", 'phone' => $p['phone'] ?? null, 'email' => $p['email'] ?? null, 'photo' => $p['photo'] ?? null,
            'blocked' => $p ? ($t === 'user' ? $p['status'] === 'blocked' : (bool)$p['is_blocked']) : false, 'times_reported' => $count];
    };
    json_out([
        'items' => array_map(fn($r) => [
            'id' => (int)$r['id'], 'reason' => $r['reason'], 'reason_label' => REPORT_REASONS[$r['reason']] ?? $r['reason'], 'details' => $r['details'],
            'reporter' => $person($r['reporter_type'], (int)$r['reporter_id']), 'target' => $person($r['target_type'], (int)$r['target_id']),
            'conversation_id' => $r['conversation_id'] ? (int)$r['conversation_id'] : null, 'status' => $r['status'],
            'content_type' => $r['content_type'], 'content_id' => $r['content_id'] ? (int)$r['content_id'] : null, 'content_text' => $r['content_text'],
            'content_hidden' => report_content_hidden($r['content_type'], $r['content_id'] ? (int)$r['content_id'] : null),
            'admin_note' => $r['admin_note'], 'action_taken' => $r['action_taken'], 'created_at' => iso($r['created_at']), 'updated_at' => iso($r['updated_at']),
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => max(1, (int)ceil($total / $limit)),
        'counts' => q("SELECT status, COUNT(*) n FROM reports GROUP BY status")->fetchAll(PDO::FETCH_KEY_PAIR),
    ]);
}

/** POST /admin/reports/{id} {status, admin_note, action: none|block|unblock} */
function h_admin_update_report(string $id): void
{
    $admin = require_admin();
    $b = body();
    $r = q('SELECT * FROM reports WHERE id = ?', [(int)$id])->fetch();
    if (!$r) fail('Report not found', 404);
    $status = in_array($b['status'] ?? '', ['open', 'reviewing', 'resolved', 'dismissed'], true) ? $b['status'] : $r['status'];
    $action = $b['action'] ?? 'none';
    $taken = $r['action_taken'];
    if ($action === 'hide_content' || $action === 'show_content') {
        if (!$r['content_type']) fail('This report is not about a post or message');
        if ($action === 'hide_content') hide_reported_content($r['content_type'], (int)$r['content_id']);
        else match ($r['content_type']) {
            'post' => q("UPDATE community_posts SET status = 'visible' WHERE id = ?", [$r['content_id']]),
            'comment' => q("UPDATE post_comments SET status = 'visible' WHERE id = ?", [$r['content_id']]),
            'live_comment' => q("UPDATE live_comments SET status = 'visible', hidden_at = NULL WHERE id = ?", [$r['content_id']]),
            default => null,
        };
        $taken = $action === 'hide_content' ? 'Content hidden' : 'Content restored';
        if ($action === 'hide_content' && $status === 'open') $status = 'resolved';
    }
    if ($action === 'block' || $action === 'unblock') {
        $reason = 'Reported: ' . (REPORT_REASONS[$r['reason']] ?? $r['reason']);
        set_account_blocked($r['target_type'], (int)$r['target_id'], $action === 'block', $reason, 'admin:' . $admin['name']);
        $taken = $action === 'block' ? 'Account blocked' : 'Account unblocked';
        if ($action === 'block' && $status === 'open') $status = 'resolved';
    }
    q('UPDATE reports SET status = ?, admin_note = ?, action_taken = ?, handled_by = ? WHERE id = ?',
        [$status, str_in($b, 'admin_note', 500) ?? $r['admin_note'], $taken, $admin['id'], $r['id']]);
    json_out(['ok' => true]);
}

/* ---------------- blocking ---------------- */

/** Blocks or unblocks a user or astrologer: logs them out, hides an astrologer from the app, records it. */
function set_account_blocked(string $type, int $id, bool $blocked, ?string $reason, string $actor): void
{
    if ($type === 'user') {
        q('UPDATE app_users SET status = ?, block_reason = ?, blocked_at = ? WHERE id = ?', [$blocked ? 'blocked' : 'active', $blocked ? $reason : null, $blocked ? now_sql() : null, $id]);
    } else {
        $a = q('SELECT approval_status FROM astrologers WHERE id = ?', [$id])->fetch();
        if (!$a) fail('Astrologer not found', 404);
        q('UPDATE astrologers SET is_blocked = ?, block_reason = ?, is_online = 0' . ($blocked ? ', is_visible = 0' : ($a['approval_status'] === 'approved' ? ', is_visible = 1' : '')) . ' WHERE id = ?',
            [$blocked ? 1 : 0, $blocked ? $reason : null, $id]);
    }
    if ($blocked) {
        q('DELETE FROM app_tokens WHERE owner_type = ? AND owner_id = ?', [$type, $id]);
        q('DELETE FROM push_tokens WHERE owner_type = ? AND owner_id = ?', [$type, $id]);
    }
    log_activity($type, $id, $blocked ? 'blocked' : 'unblocked', $reason, $actor);
}

/** POST /admin/astrologers/{id}/block {blocked, reason} */
function h_admin_block_astrologer(string $id): void
{
    $admin = require_admin();
    $b = body();
    $blocked = !empty($b['blocked']) && $b['blocked'] !== 'false';
    if ($blocked && !str_in($b, 'reason', 255)) fail('Please give a reason for blocking');
    set_account_blocked('astrologer', (int)$id, $blocked, str_in($b, 'reason', 255), 'admin:' . $admin['name']);
    json_out(['ok' => true]);
}

/* ---------------- admin: user dashboard ---------------- */

/** GET /admin/app-users with filters, sorting, stats and CSV export. */
function h_admin_users_list(): void
{
    require_admin();
    $where = [];
    $args = [];
    $g = $_GET;
    if (!empty($g['q'])) {
        $where[] = '(u.name LIKE ? OR u.phone LIKE ? OR u.email LIKE ? OR u.referral_code = ?)';
        $like = '%' . $g['q'] . '%';
        array_push($args, $like, $like, $like, $g['q']);
    }
    if (!empty($g['status'])) { $where[] = 'u.status = ?'; $args[] = $g['status']; }
    if (!empty($g['city'])) { $where[] = 'u.city LIKE ?'; $args[] = '%' . $g['city'] . '%'; }
    if (!empty($g['language'])) { $where[] = 'u.language = ?'; $args[] = $g['language']; }
    if (!empty($g['joined_days'])) { $where[] = 'u.created_at >= DATE_SUB(NOW(), INTERVAL ? DAY)'; $args[] = (int)$g['joined_days']; }
    if (!empty($g['active_days'])) { $where[] = 'u.last_seen_at >= DATE_SUB(NOW(), INTERVAL ? DAY)'; $args[] = (int)$g['active_days']; }
    if (!empty($g['inactive_days'])) { $where[] = '(u.last_seen_at IS NULL OR u.last_seen_at < DATE_SUB(NOW(), INTERVAL ? DAY))'; $args[] = (int)$g['inactive_days']; }
    if (($g['wallet'] ?? '') === 'positive') $where[] = '(u.wallet_balance + u.bonus_balance) > 0';
    if (($g['birth'] ?? '') === 'missing') $where[] = 'u.birth_date IS NULL';
    if (($g['birth'] ?? '') === 'added') $where[] = 'u.birth_date IS NOT NULL';
    if (($g['consulted'] ?? '') === 'yes') $where[] = "EXISTS (SELECT 1 FROM consultations c WHERE c.user_id = u.id AND c.status = 'completed')";
    if (($g['consulted'] ?? '') === 'no') $where[] = "NOT EXISTS (SELECT 1 FROM consultations c WHERE c.user_id = u.id AND c.status = 'completed')";
    if (($g['reported'] ?? '') === 'yes') $where[] = "EXISTS (SELECT 1 FROM reports r WHERE r.target_type = 'user' AND r.target_id = u.id)";
    $sqlWhere = $where ? 'WHERE ' . implode(' AND ', $where) : '';
    $order = match ($g['sort'] ?? '') {
        'active' => 'u.last_seen_at IS NULL, u.last_seen_at DESC',
        'wallet' => '(u.wallet_balance + u.bonus_balance) DESC',
        'spent' => 'spent DESC',
        'consultations' => 'consultations DESC',
        'name' => 'u.name',
        default => 'u.id DESC',
    };
    $select = "SELECT u.*,
        (SELECT COUNT(*) FROM consultations c WHERE c.user_id = u.id AND c.status = 'completed') AS consultations,
        (SELECT COALESCE(SUM(amount),0) FROM payments p WHERE p.user_id = u.id AND p.status = 'success') AS spent,
        (SELECT COUNT(*) FROM kundlis k WHERE k.user_id = u.id) AS family_count,
        (SELECT COUNT(*) FROM reports r WHERE r.target_type = 'user' AND r.target_id = u.id) AS reports
        FROM app_users u $sqlWhere ORDER BY $order";

    if (($g['export'] ?? '') === 'csv') {
        $rows = q($select . ' LIMIT 50000', $args)->fetchAll();
        header('Content-Type: text/csv; charset=utf-8');
        header('Content-Disposition: attachment; filename="users-' . date('Y-m-d') . '.csv"');
        $out = fopen('php://output', 'w');
        fwrite($out, "\xEF\xBB\xBF"); // Excel: UTF-8
        fputcsv($out, ['ID', 'Name', 'Phone', 'Email', 'City', 'Language', 'Birth date', 'Birth time', 'Birth place', 'Zodiac sign', 'Wallet', 'Bonus', 'Spent', 'Consultations', 'Family profiles', 'Status', 'Joined', 'Last active']);
        foreach ($rows as $u) {
            fputcsv($out, [$u['id'], $u['name'], $u['phone'], $u['email'], $u['city'], $u['language'], $u['birth_date'], $u['birth_time'], $u['birth_place'],
                $u['birth_date'] ? SIGNS[sun_sign_of($u['birth_date'])] : '', $u['wallet_balance'], $u['bonus_balance'], $u['spent'], $u['consultations'],
                $u['family_count'], $u['status'], $u['created_at'], $u['last_seen_at']]);
        }
        exit;
    }

    $limit = 30;
    $page = max(1, (int)($g['page'] ?? 1));
    $total = (int)q("SELECT COUNT(*) FROM app_users u $sqlWhere", $args)->fetchColumn();
    $rows = q($select . " LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();
    $stats = q("SELECT COUNT(*) total, SUM(status = 'blocked') blocked,
                SUM(last_seen_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)) active_7d, SUM(created_at >= DATE_SUB(NOW(), INTERVAL 30 DAY)) new_30d,
                SUM(birth_date IS NOT NULL) with_birth FROM app_users")->fetch();
    json_out([
        'items' => array_map(fn($u) => user_public($u) + [
            'status' => $u['status'], 'block_reason' => $u['block_reason'] ?? null, 'consultations' => (int)$u['consultations'], 'spent' => (float)$u['spent'],
            'family_count' => (int)$u['family_count'], 'reports' => (int)$u['reports'],
            'sign' => $u['birth_date'] ? SIGNS[sun_sign_of($u['birth_date'])] : null,
            'created_at' => iso($u['created_at']), 'last_seen_at' => iso($u['last_seen_at']), 'free_minutes_used' => intdiv((int)$u['free_seconds_used'], 60),
            'active_package' => active_package((int)$u['id']),
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => max(1, (int)ceil($total / $limit)),
        'stats' => array_map('intval', $stats),
    ]);
}

function admin_user_row(int $id): array
{
    $u = q('SELECT * FROM app_users WHERE id = ?', [$id])->fetch();
    if (!$u) fail('User not found', 404);
    return $u;
}

/** GET /admin/app-users/{id}: profile, astrology, family, stats, devices, preferences. */
function h_admin_user_detail(string $id): void
{
    require_admin();
    $u = admin_user_row((int)$id);
    $uid = (int)$u['id'];
    $count = fn(string $sql) => (float)q($sql, [$uid])->fetchColumn();
    $sign = $u['birth_date'] ? sun_sign_of($u['birth_date']) : null;
    json_out([
        'user' => user_public($u) + [
            'status' => $u['status'], 'block_reason' => $u['block_reason'] ?? null, 'blocked_at' => iso($u['blocked_at'] ?? null),
            'referral_code' => $u['referral_code'], 'email_verified' => !empty($u['email_verified_at']), 'notify_enabled' => (bool)$u['notify_enabled'],
            'created_at' => iso($u['created_at']), 'last_seen_at' => iso($u['last_seen_at']), 'free_minutes_used' => intdiv((int)$u['free_seconds_used'], 60),
            'sign' => $sign ? ['key' => $sign, 'label' => SIGNS[$sign], 'element' => SIGN_INFO[$sign][0], 'planet' => SIGN_INFO[$sign][1]] : null,
        ],
        'stats' => [
            'consultations' => $count("SELECT COUNT(*) FROM consultations WHERE user_id = ? AND status = 'completed'"),
            'minutes' => round($count("SELECT COALESCE(SUM(duration_seconds),0) FROM consultations WHERE user_id = ?") / 60),
            'consult_spend' => $count("SELECT COALESCE(SUM(amount),0) FROM consultations WHERE user_id = ?"),
            'appointments' => $count('SELECT COUNT(*) FROM appointments WHERE user_id = ?'),
            'orders' => $count("SELECT COUNT(*) FROM orders WHERE user_id = ? AND status <> 'cancelled'"),
            'order_spend' => $count("SELECT COALESCE(SUM(total),0) FROM orders WHERE user_id = ? AND status <> 'cancelled'"),
            'recharged' => $count("SELECT COALESCE(SUM(amount),0) FROM payments WHERE user_id = ? AND purpose = 'wallet' AND status = 'success'"),
            'donations' => $count("SELECT COALESCE(SUM(amount),0) FROM donations WHERE user_id = ? AND payment_status = 'paid'"),
            'reports_against' => $count("SELECT COUNT(*) FROM reports WHERE target_type = 'user' AND target_id = ?"),
            'reports_filed' => $count("SELECT COUNT(*) FROM reports WHERE reporter_type = 'user' AND reporter_id = ?"),
        ],
        'family' => array_map(fn($k) => kundli_public($k), q('SELECT * FROM kundlis WHERE user_id = ? ORDER BY id', [$uid])->fetchAll()),
        'active_package' => active_package($uid),
        'devices' => array_map(fn($t) => ['device' => $t['device'] ?: 'Unknown device', 'ip' => $t['ip'], 'last_used_at' => iso($t['last_used_at'] ?: $t['created_at'])],
            q('SELECT device, ip, created_at, last_used_at FROM app_tokens WHERE owner_type = ? AND owner_id = ? AND expires_at > NOW() ORDER BY COALESCE(last_used_at, created_at) DESC', ['user', $uid])->fetchAll()),
        'push_devices' => (int)q("SELECT COUNT(*) FROM push_tokens WHERE owner_type = 'user' AND owner_id = ?", [$uid])->fetchColumn(),
        'preferences' => notify_prefs_payload('user', $uid),
    ]);
}

/** GET /admin/app-users/{id}/timeline?limit= : everything the user did, newest first. */
function h_admin_user_timeline(string $id): void
{
    require_admin();
    $u = admin_user_row((int)$id);
    $uid = (int)$u['id'];
    $limit = max(20, min(500, (int)($_GET['limit'] ?? 100)));
    $ev = [];
    $add = function (string $at, string $kind, string $title, ?string $detail = null, ?string $amount = null) use (&$ev) {
        if ($at) $ev[] = ['at' => iso($at), 'kind' => $kind, 'title' => $title, 'detail' => $detail, 'amount' => $amount];
    };
    $add($u['created_at'], 'account', 'Joined', trim(($u['phone'] ? 'Mobile ' . $u['phone'] : '') . ($u['email'] ? ' · ' . $u['email'] : ''), ' ·'));
    $labels = ['login' => 'Logged in', 'profile_updated' => 'Updated profile', 'password_changed' => 'Changed password', 'blocked' => 'Account blocked',
        'unblocked' => 'Account unblocked', 'report_filed' => 'Reported an astrologer', 'wallet_adjusted' => 'Wallet adjusted by admin', 'family_added' => 'Added a family profile', 'message_sent' => 'Admin sent a message'];
    foreach (q('SELECT * FROM user_activity WHERE owner_type = ? AND owner_id = ? ORDER BY id DESC LIMIT ' . $limit, ['user', $uid])->fetchAll() as $a) {
        $add($a['created_at'], $a['action'] === 'login' ? 'login' : 'account', $labels[$a['action']] ?? ucfirst(str_replace('_', ' ', $a['action'])),
            trim(($a['detail'] ?? '') . ($a['actor'] ? ' · by ' . substr($a['actor'], 6) : '') . ($a['action'] === 'login' && $a['ip'] ? ' · IP ' . $a['ip'] : ''), ' ·'));
    }
    foreach (q("SELECT c.*, a.name AS astro FROM consultations c JOIN astrologers a ON a.id = c.astrologer_id WHERE c.user_id = ? ORDER BY c.id DESC LIMIT $limit", [$uid])->fetchAll() as $c) {
        $add($c['created_at'], 'consultation', ucfirst($c['type']) . ' with ' . $c['astro'], $c['status'] . ($c['duration_seconds'] ? ' · ' . gmdate('i:s', (int)$c['duration_seconds']) . ' min' : ''), $c['amount'] > 0 ? (string)$c['amount'] : null);
    }
    foreach (q("SELECT p.*, a.name AS astro FROM appointments p JOIN astrologers a ON a.id = p.astrologer_id WHERE p.user_id = ? ORDER BY p.id DESC LIMIT $limit", [$uid])->fetchAll() as $p) {
        $add($p['created_at'], 'booking', 'Booked ' . $p['type'] . ' appointment with ' . $p['astro'], 'For ' . date('d M, h:i A', strtotime($p['slot_date'] . ' ' . $p['slot_time'])) . ' · ' . $p['status'], (string)$p['amount']);
    }
    foreach (q('SELECT * FROM orders WHERE user_id = ? ORDER BY id DESC LIMIT ' . $limit, [$uid])->fetchAll() as $o) {
        $add($o['created_at'], 'order', 'Order ' . $o['code'], $o['items_count'] . ' items · ' . str_replace('_', ' ', $o['status']), (string)$o['total']);
    }
    foreach (q("SELECT * FROM payments WHERE user_id = ? AND status IN ('success','failed') ORDER BY id DESC LIMIT $limit", [$uid])->fetchAll() as $p) {
        $add($p['paid_at'] ?: $p['created_at'], 'payment', ($p['status'] === 'success' ? 'Paid' : 'Payment failed') . ' – ' . $p['purpose'], strtoupper((string)$p['method']), (string)$p['amount']);
    }
    foreach (q('SELECT * FROM pooja_bookings WHERE user_id = ? ORDER BY id DESC LIMIT ' . $limit, [$uid])->fetchAll() as $b) {
        $add($b['created_at'], 'booking', 'Booked pooja: ' . $b['pooja_name'], 'On ' . $b['booking_date'] . ' · ' . $b['payment_status'], (string)$b['amount']);
    }
    foreach (q('SELECT * FROM donations WHERE user_id = ? ORDER BY id DESC LIMIT ' . $limit, [$uid])->fetchAll() as $d) {
        $add($d['created_at'], 'payment', 'Donation: ' . $d['purpose'], $d['payment_status'], (string)$d['amount']);
    }
    foreach (q('SELECT * FROM support_tickets WHERE owner_type = ? AND owner_id = ? ORDER BY id DESC LIMIT ' . $limit, ['user', $uid])->fetchAll() as $t) {
        $add($t['created_at'], 'support', 'Support ticket: ' . $t['subject'], $t['status']);
    }
    foreach (q('SELECT * FROM kundlis WHERE user_id = ? ORDER BY id DESC LIMIT ' . $limit, [$uid])->fetchAll() as $k) {
        $add($k['created_at'], 'astro', 'Added profile / kundli: ' . $k['name'], FAMILY_RELATIONS[$k['relation'] ?? 'other'] ?? null);
    }
    foreach (q("SELECT * FROM reports WHERE target_type = 'user' AND target_id = ? ORDER BY id DESC LIMIT $limit", [$uid])->fetchAll() as $r) {
        $add($r['created_at'], 'report', 'Reported by an astrologer', (REPORT_REASONS[$r['reason']] ?? $r['reason']) . ' · ' . $r['status']);
    }
    // newest first; on the same second, 'Joined' stays at the bottom
    usort($ev, fn($a, $b) => strcmp($b['at'], $a['at']) ?: (($a['title'] === 'Joined') <=> ($b['title'] === 'Joined')));
    json_out(['items' => array_slice($ev, 0, $limit)]);
}

/** GET /admin/app-users/{id}/bookings: appointments, consultations, pooja bookings, orders. */
function h_admin_user_bookings(string $id): void
{
    require_admin();
    $uid = (int)admin_user_row((int)$id)['id'];
    json_out([
        'appointments' => q("SELECT p.id, p.code, p.type, p.slot_date, p.slot_time, p.duration_min, p.amount, p.status, p.created_at, a.name AS astrologer
                             FROM appointments p JOIN astrologers a ON a.id = p.astrologer_id WHERE p.user_id = ? ORDER BY p.id DESC LIMIT 200", [$uid])->fetchAll(),
        'consultations' => q("SELECT c.id, c.type, c.status, c.duration_seconds, c.amount, c.billing_mode, c.created_at, c.conversation_id, a.name AS astrologer
                              FROM consultations c JOIN astrologers a ON a.id = c.astrologer_id WHERE c.user_id = ? AND c.status <> 'ringing' ORDER BY c.id DESC LIMIT 200", [$uid])->fetchAll(),
        'poojas' => q('SELECT id, pooja_name, devotee_name, booking_date, amount, status, payment_status, created_at FROM pooja_bookings WHERE user_id = ? ORDER BY id DESC LIMIT 200', [$uid])->fetchAll(),
        'orders' => q('SELECT id, code, items_count, total, payment_method, payment_status, status, created_at FROM orders WHERE user_id = ? ORDER BY id DESC LIMIT 200', [$uid])->fetchAll(),
    ]);
}

/** GET /admin/app-users/{id}/wallet: wallet transactions, payments, refunds, donations. */
function h_admin_user_wallet(string $id): void
{
    require_admin();
    $u = admin_user_row((int)$id);
    $uid = (int)$u['id'];
    json_out([
        'balance' => (float)$u['wallet_balance'], 'bonus' => (float)$u['bonus_balance'],
        'transactions' => q('SELECT id, txn_code, kind, direction, amount, bonus_amount, title, subtitle, status, balance_after, created_at FROM wallet_transactions WHERE user_id = ? ORDER BY id DESC LIMIT 300', [$uid])->fetchAll(),
        'payments' => q('SELECT id, purpose, amount, bonus, method, gateway, gateway_ref, utr, status, created_at, paid_at FROM payments WHERE user_id = ? ORDER BY id DESC LIMIT 200', [$uid])->fetchAll(),
        'refunds' => q('SELECT id, code, title, amount, refund_to, status, created_at FROM refunds WHERE user_id = ? ORDER BY id DESC LIMIT 100', [$uid])->fetchAll(),
        'donations' => q('SELECT id, purpose, amount, payment_status, payment_ref, created_at FROM donations WHERE user_id = ? ORDER BY id DESC LIMIT 100', [$uid])->fetchAll(),
    ]);
}

/** POST /admin/app-users/{id}/block {blocked, reason} */
function h_admin_block_user(string $id): void
{
    $admin = require_admin();
    $b = body();
    $blocked = !empty($b['blocked']) && $b['blocked'] !== 'false';
    if ($blocked && !str_in($b, 'reason', 255)) fail('Please give a reason for blocking');
    admin_user_row((int)$id);
    set_account_blocked('user', (int)$id, $blocked, str_in($b, 'reason', 255), 'admin:' . $admin['name']);
    json_out(['ok' => true]);
}

/** POST /admin/app-users/{id}/message {title, body, channels[]}: a direct message from the team. */
function h_admin_message_user(string $id): void
{
    $admin = require_admin();
    $b = body();
    $u = admin_user_row((int)$id);
    $title = str_in($b, 'title', 160);
    $text = trim((string)($b['body'] ?? ''));
    if (!$title || $text === '') fail('Write a title and a message');
    $channels = array_values(array_intersect(['email', 'push', 'inapp'], (array)($b['channels'] ?? ['inapp'])));
    if (!$channels) fail('Choose at least one channel');
    notify_event('admin_message', 'user', (int)$u['id'], ['title' => $title, 'message' => mb_substr($text, 0, 3000)], ['only' => $channels, 'data' => ['type' => 'notification']]);
    log_activity('user', (int)$u['id'], 'message_sent', $title, 'admin:' . $admin['name']);
    json_out(['ok' => true]);
}
