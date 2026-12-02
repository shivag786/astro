<?php
declare(strict_types=1);

/*
 * Astrology mobile app API (Flutter).
 *  - Users register/login from the app; astrologers login with credentials created by admin.
 *  - Chat: messages stored in MySQL, delivered in near real time through short polling (`after_id`).
 *  - Video: Agora RTC. This API manages ringing/accept/end and issues Agora tokens.
 *  - Billing: everything is FREE while setting consult_free_mode = 1. consult_gate() already
 *    supports trial minutes / packages / wallet so paid mode can be switched on later.
 */

require_once __DIR__ . '/agora.php';

const ASTRO_SKILLS = ['Vedic', 'Tarot', 'Numerology', 'KP Astrology', 'Vastu', 'Palmistry', 'Face Reading',
    'Prashna', 'Lal Kitab', 'Nadi', 'Psychic', 'Kundli Matching', 'Career', 'Love & Relationship', 'Marriage', 'Health', 'Finance',
    'Child', 'Education', 'Property', 'Legal', 'Spiritual', 'Remedies', 'Name Correction'];
const ASTRO_LANGUAGES = ['Hindi', 'English', 'Sanskrit', 'Gujarati', 'Marathi', 'Bengali', 'Tamil', 'Telugu', 'Kannada', 'Malayalam', 'Punjabi', 'Odia', 'Urdu'];

const ONLINE_WINDOW_SECONDS = 90;   // astrologer counts as online if the app pinged within this window
const RING_TIMEOUT_SECONDS = 45;    // unanswered video call becomes "missed"
const TYPING_WINDOW_SECONDS = 5;

/* ================= helpers ================= */

function iso(?string $mysqlDate): ?string
{
    if (!$mysqlDate) return null;
    return str_replace(' ', 'T', substr($mysqlDate, 0, 19)) . date('P');
}

function json_list(?string $json): array
{
    if (!$json) return [];
    $v = json_decode($json, true);
    // Older rows may hold plain text ("Vedic, Tarot") or a JSON string instead of a JSON array.
    if ($v === null || is_string($v)) $v = explode(',', is_string($v) ? $v : $json);
    if (!is_array($v)) return [];
    return array_values(array_filter(array_map(fn($x) => is_scalar($x) ? trim((string)$x) : $x, $v), fn($x) => $x !== '' && $x !== null));
}

function list_input($value, array $allowed = []): string
{
    if (is_string($value)) {
        $decoded = json_decode($value, true);
        $value = is_array($decoded) ? $decoded : explode(',', $value);
    }
    $items = array_values(array_unique(array_filter(array_map(fn($v) => mb_substr(trim((string)$v), 0, 60), (array)$value))));
    return json_encode($items, JSON_UNESCAPED_UNICODE);
}

function app_setting(string $key, string $default = ''): string
{
    // Loaded once per request; set_setting() keeps it up to date.
    if (!isset($GLOBALS['__settings_cache'])) $GLOBALS['__settings_cache'] = all_settings();
    return (string)($GLOBALS['__settings_cache'][$key] ?? $default);
}

const ASTRO_SELECT = "a.*,
    (a.is_online = 1 AND a.last_seen_at >= (NOW() - INTERVAL 90 SECOND)) AS online_now,
    EXISTS(SELECT 1 FROM consultations c WHERE c.astrologer_id = a.id AND c.type IN ('video','audio') AND c.status IN ('ringing','active')) AS busy";

function astro_public(array $a, bool $full = false): array
{
    $free = app_setting('consult_free_mode', '1') === '1';
    $out = [
        'id' => (int)$a['id'],
        'name' => $a['name'],
        'designation' => $a['designation'] ?? 'Pandit',
        'photo' => $a['photo'] ?: null,
        'cover_image' => ($a['cover_image'] ?? null) ?: null,
        'temple_id' => !empty($a['temple_id']) ? (int)$a['temple_id'] : null,
        'followers_count' => (int)($a['followers_count'] ?? 0),
        'gender' => $a['gender'],
        'experience_years' => (int)$a['experience_years'],
        'languages' => json_list($a['languages']),
        'skills' => json_list($a['skills']),
        'short_bio' => $a['short_bio'],
        'chat_rate' => (float)$a['chat_rate'],
        'audio_rate' => (float)($a['audio_rate'] ?? 0),
        'call_rate' => (float)$a['call_rate'],
        'audio_enabled' => (bool)($a['audio_enabled'] ?? 1),
        'city' => $a['city'] ?? null,
        'verified' => !empty($a['is_verified']),
        // Joined in the last 30 days: shown with a "New" badge and under the "New" filter.
        'is_new' => !empty($a['created_at']) && strtotime((string)$a['created_at']) >= time() - 30 * 86400,
        'on_break' => !empty($a['break_until']) && strtotime($a['break_until']) > time(),
        'is_free' => $free,
        'rating' => round((float)$a['rating'], 1),
        'rating_count' => (int)$a['rating_count'],
        'total_consultations' => (int)$a['total_consultations'],
        'chat_enabled' => (bool)$a['chat_enabled'],
        'call_enabled' => (bool)$a['call_enabled'],
        'online' => (bool)($a['online_now'] ?? false),
        'busy' => (bool)($a['busy'] ?? false),
        'last_seen_at' => iso($a['last_seen_at']),
    ];
    if ($full) $out['bio'] = $a['bio'];
    return $out;
}

function user_public(array $u): array
{
    return [
        'id' => (int)$u['id'],
        'name' => $u['name'],
        'phone' => $u['phone'],
        'email' => $u['email'],
        'gender' => $u['gender'],
        'birth_date' => $u['birth_date'],
        'birth_time' => $u['birth_time'] ? substr($u['birth_time'], 0, 5) : null,
        'birth_place' => $u['birth_place'],
        'anniversary_date' => $u['anniversary_date'] ?? null,
        'coins' => (int)($u['coins'] ?? 0),
        'wallet_balance' => (float)$u['wallet_balance'],
        'bonus_balance' => (float)($u['bonus_balance'] ?? 0),
        'photo' => $u['photo'] ?? null,
        'city' => $u['city'] ?? null,
        'language' => $u['language'] ?? null,
        'is_premium' => (bool)($u['is_premium'] ?? 0) && (empty($u['premium_until']) || strtotime($u['premium_until']) > time()),
        'premium_until' => iso($u['premium_until'] ?? null),
        'needs_profile' => trim((string)$u['name']) === '' || !$u['birth_date'],
        'terms_accepted' => !empty($u['terms_accepted_at']),
        'consent_marketing' => isset($u['consent_marketing']) ? (bool)$u['consent_marketing'] : null,
        'consent_analytics' => isset($u['consent_analytics']) ? (bool)$u['consent_analytics'] : null,
        'online' => $u['last_seen_at'] && strtotime($u['last_seen_at']) >= time() - ONLINE_WINDOW_SECONDS,
    ];
}

function load_astro(int $id): ?array
{
    $a = q('SELECT ' . ASTRO_SELECT . ' FROM astrologers a WHERE a.id = ?', [$id])->fetch();
    return $a ?: null;
}

/* ================= auth ================= */

/** Returns ['role' => 'user'|'astrologer', 'id' => int, 'row' => array]. */
function app_auth(?string $role = null): array
{
    static $me = null;
    if ($me === null) {
        $token = auth_token();
        if ($token === '') fail('Please log in', 401);
        $t = q('SELECT id, owner_type, owner_id, last_used_at FROM app_tokens WHERE token_hash = ? AND expires_at > NOW()', [hash('sha256', $token)])->fetch();
        if (!$t) fail('Session expired, please log in again', 401);
        // Sliding 90-day session; last use is recorded at most every 5 minutes (Devices & sessions screen).
        if (!$t['last_used_at'] || strtotime($t['last_used_at']) < time() - 300) {
            q('UPDATE app_tokens SET last_used_at = NOW(), ip = ?, expires_at = DATE_ADD(NOW(), INTERVAL 90 DAY) WHERE id = ?', [client_ip(), $t['id']]);
        }

        if ($t['owner_type'] === 'user') {
            $row = q('SELECT * FROM app_users WHERE id = ?', [$t['owner_id']])->fetch();
            if (!$row) fail('Account not found', 401);
            if ($row['status'] === 'blocked') fail('Your account has been blocked. Please contact support.', 403);
            q('UPDATE app_users SET last_seen_at = NOW() WHERE id = ?', [$row['id']]);
        } else {
            $row = q('SELECT * FROM astrologers WHERE id = ?', [$t['owner_id']])->fetch();
            if (!$row) fail('Account not found', 401);
            if (!empty($row['is_blocked'])) fail('Your astrologer account has been blocked. Please contact support.', 403);
            q('UPDATE astrologers SET last_seen_at = NOW() WHERE id = ?', [$row['id']]);
        }
        $me = ['role' => $t['owner_type'], 'id' => (int)$row['id'], 'row' => $row, 'token_id' => (int)$t['id']];
        $GLOBALS['__app_me'] = $me;
        if ($me['role'] !== 'user' || analytics_allowed($row)) track_active($me['role'], $me['id']);
    }
    if ($role && $me['role'] !== $role) fail('This action is not available for your account', 403);
    return $me;
}

/** Like app_auth() but lets guests (no token) browse public content. */
function app_viewer(): array
{
    if (auth_token() === '') return ['role' => 'guest', 'id' => 0, 'row' => ['name' => 'Devotee']];
    return app_auth();
}

function issue_app_token(string $type, int $id): string
{
    if ($type === 'astrologer' && (int)q('SELECT is_blocked FROM astrologers WHERE id = ?', [$id])->fetchColumn()) {
        fail('Your astrologer account has been blocked. Please contact support.', 403);
    }
    $token = bin2hex(random_bytes(32));
    q('DELETE FROM app_tokens WHERE expires_at < NOW()');
    $device = trim((string)($_SERVER['HTTP_X_DEVICE'] ?? '')) ?: (string)($_SERVER['HTTP_USER_AGENT'] ?? '');
    q('INSERT INTO app_tokens (owner_type, owner_id, token_hash, device, ip, last_used_at, expires_at) VALUES (?, ?, ?, ?, ?, NOW(), DATE_ADD(NOW(), INTERVAL 90 DAY))',
        [$type, $id, hash('sha256', $token), mb_substr($device, 0, 120), client_ip()]);
    log_activity($type, $id, 'login', mb_substr($device, 0, 120));
    return $token;
}

function account_payload(string $role, array $row): array
{
    if ($role === 'user') return ['role' => 'user', 'user' => user_public($row)];
    $a = load_astro((int)$row['id']);
    $pub = astro_public($a, true);
    $pub['email'] = $a['email'];
    $pub['phone'] = $a['phone'];
    $pub['is_online_switch'] = (bool)$a['is_online'];
    $pub['is_visible'] = (bool)$a['is_visible'];
    $pub['approval_status'] = $a['approval_status'] ?? 'approved';
    $pub['reject_reason'] = $a['reject_reason'] ?? null;
    $pub['auto_reply'] = $a['auto_reply'] ?? null;
    $pub['break_until'] = iso($a['break_until'] ?? null);
    $pub['birth_date'] = $a['birth_date'] ?? null;
    return ['role' => 'astrologer', 'astrologer' => $pub];
}

function h_app_config(): void
{
    $s = all_settings();
    $agora = cfg('agora') ?: [];
    json_out([
        'app_name' => $s['app_name'] ?? 'Astrology',
        'logo' => $s['logo'] ?? '',
        'currency_symbol' => $s['currency_symbol'] ?? '₹',
        'free_mode' => ($s['consult_free_mode'] ?? '1') === '1',
        'free_trial_minutes' => (int)($s['free_trial_minutes'] ?? 0),
        'support_phone' => ($s['app_support_phone'] ?? '') ?: ($s['contact_phone'] ?? ''),
        'agora_app_id' => $agora['app_id'] ?? '',
        'skills' => ASTRO_SKILLS,
        'languages' => ASTRO_LANGUAGES,
        'poll' => ['chat_ms' => 1500, 'astro_ms' => 3000, 'call_ms' => 2000],
        'ring_timeout_seconds' => RING_TIMEOUT_SECONDS,
    ] + login_config() + appearance_config() + push_config());
}

function h_app_register(): void
{
    rate_limit('register:ip:' . client_ip(), 10, 3600, 'Too many sign-ups from this network. Please try again later.');
    $b = body();
    $name = str_in($b, 'name', 120);
    $phone = preg_replace('/[^\d+]/', '', (string)($b['phone'] ?? ''));
    $email = str_in($b, 'email', 150);
    $password = (string)($b['password'] ?? '');

    if (!$name) fail('Please enter your name');
    if (strlen($phone) < 8 || strlen($phone) > 16) fail('Please enter a valid mobile number');
    if ($email && !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Please enter a valid email');
    if (strlen($password) < 6) fail('Password must be at least 6 characters');
    if (q('SELECT id FROM app_users WHERE phone = ?', [$phone])->fetch()) fail('This mobile number is already registered. Please log in.');
    if ($email && q('SELECT id FROM app_users WHERE email = ?', [$email])->fetch()) fail('This email is already registered. Please log in.');

    $birthDate = str_in($b, 'birth_date', 10);
    if ($birthDate && !preg_match('/^\d{4}-\d{2}-\d{2}$/', $birthDate)) $birthDate = null;
    $birthTime = str_in($b, 'birth_time', 8);
    if ($birthTime && !preg_match('/^\d{2}:\d{2}(:\d{2})?$/', $birthTime)) $birthTime = null;

    q('INSERT INTO app_users (name, phone, email, password_hash, gender, birth_date, birth_time, birth_place) VALUES (?, ?, ?, ?, ?, ?, ?, ?)', [
        $name, $phone, $email, password_hash($password, PASSWORD_DEFAULT), str_in($b, 'gender', 20),
        $birthDate, $birthTime, str_in($b, 'birth_place', 150),
    ]);
    $id = (int)db()->lastInsertId();
    $user = q('SELECT * FROM app_users WHERE id = ?', [$id])->fetch();
    json_out(['token' => issue_app_token('user', $id)] + account_payload('user', $user), 201);
}

function h_app_login(): void
{
    $b = body();
    $role = ($b['role'] ?? 'user') === 'astrologer' ? 'astrologer' : 'user';
    $login = trim((string)($b['login'] ?? ''));
    $password = (string)($b['password'] ?? '');
    require_login_method($role, 'email');
    if ($login === '' || $password === '') fail('Please enter your login details');
    $bucket = 'loginfail:' . $role . ':' . strtolower($login);
    if (rate_blocked($bucket, 8, 900) || rate_blocked('loginfail-ip:' . client_ip(), 40, 900)) fail('Too many failed logins. Please wait 15 minutes or reset your password.', 429);

    $phone = preg_replace('/[^\d+]/', '', $login);
    $table = $role === 'user' ? 'app_users' : 'astrologers';
    $row = q("SELECT * FROM $table WHERE email = ? OR (phone <> '' AND phone = ?) LIMIT 1", [$login, $phone ?: '-'])->fetch();

    if (!$row || !password_verify($password, $row['password_hash'])) {
        rate_hit($bucket, 900);
        rate_hit('loginfail-ip:' . client_ip(), 900);
        usleep(300000);
        fail('Invalid login details', 401);
    }
    rate_clear($bucket);
    if ($role === 'user' && $row['status'] === 'blocked') fail('Your account has been blocked. Please contact support.', 403);
    if ($role === 'user' && login_setting('email_verify_required') === '1' && !$row['email_verified_at'] && $row['email'] && strcasecmp($row['email'], $login) === 0) {
        verification_pending(strtolower($row['email']), 'user');
    }

    json_out(['token' => issue_app_token($role, (int)$row['id'])] + account_payload($role, $row));
}

function h_app_logout(): void
{
    $me = app_auth();
    if ($me['role'] === 'astrologer') q('UPDATE astrologers SET is_online = 0 WHERE id = ?', [$me['id']]);
    q('DELETE FROM app_tokens WHERE token_hash = ?', [hash('sha256', auth_token())]);
    json_out(['ok' => true]);
}

function h_app_me(): void
{
    $me = app_auth();
    json_out(account_payload($me['role'], $me['row']) + ['active_package' => $me['role'] === 'user' ? active_package($me['id']) : null]);
}

function h_app_update_me(): void
{
    $me = app_auth();
    $b = body();
    if ($me['role'] === 'user') {
        $email = str_in($b, 'email', 150);
        if ($email && !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Please enter a valid email');
        if ($email && q('SELECT id FROM app_users WHERE email = ? AND id <> ?', [$email, $me['id']])->fetch()) fail('This email is used by another account');
        $birthDate = str_in($b, 'birth_date', 10);
        $birthTime = str_in($b, 'birth_time', 8);
        q('UPDATE app_users SET name = ?, email = ?, gender = ?, birth_date = ?, birth_time = ?, birth_place = ? WHERE id = ?', [
            str_in($b, 'name', 120) ?: $me['row']['name'], $email, str_in($b, 'gender', 20),
            $birthDate && preg_match('/^\d{4}-\d{2}-\d{2}$/', $birthDate) ? $birthDate : null,
            $birthTime && preg_match('/^\d{2}:\d{2}(:\d{2})?$/', $birthTime) ? $birthTime : null,
            str_in($b, 'birth_place', 150), $me['id'],
        ]);
        $row = q('SELECT * FROM app_users WHERE id = ?', [$me['id']])->fetch();
        log_activity('user', $me['id'], 'profile_updated', 'Name, email or birth details');
    } else {
        // Astrologer profile is managed by admin; astrologer may update only phone and short bio.
        q('UPDATE astrologers SET phone = ?, short_bio = ? WHERE id = ?', [
            str_in($b, 'phone', 30) ?? $me['row']['phone'], str_in($b, 'short_bio', 255) ?? $me['row']['short_bio'], $me['id'],
        ]);
        $row = q('SELECT * FROM astrologers WHERE id = ?', [$me['id']])->fetch();
    }
    json_out(account_payload($me['role'], $row));
}

function h_app_password(): void
{
    $me = app_auth();
    $b = body();
    if (!password_verify((string)($b['current_password'] ?? ''), $me['row']['password_hash'])) fail('Current password is incorrect');
    $new = (string)($b['new_password'] ?? '');
    if (strlen($new) < 6) fail('New password must be at least 6 characters');
    $table = $me['role'] === 'user' ? 'app_users' : 'astrologers';
    q("UPDATE $table SET password_hash = ? WHERE id = ?", [password_hash($new, PASSWORD_DEFAULT), $me['id']]);
    // log out other devices
    q('DELETE FROM app_tokens WHERE owner_type = ? AND owner_id = ? AND token_hash <> ?', [$me['role'], $me['id'], hash('sha256', auth_token())]);
    notify_event($me['role'] === 'user' ? 'account_updated' : 'astro_account_updated', $me['role'], $me['id'], ['change' => 'Your password was changed and other devices were logged out.']);
    log_activity($me['role'], $me['id'], 'password_changed');
    json_out(['ok' => true]);
}

/* ================= astrologers (user side) ================= */

function h_app_astrologers(): void
{
    app_viewer();
    $where = ["a.is_visible = 1 AND a.approval_status = 'approved'"];
    $args = [];
    foreach (['gender' => 'a.gender = ?', 'min_rating' => 'a.rating >= ?', 'min_exp' => 'a.experience_years >= ?',
              'max_exp' => 'a.experience_years <= ?', 'max_price' => 'a.chat_rate <= ?'] as $key => $cond) {
        if (isset($_GET[$key]) && $_GET[$key] !== '') {
            $where[] = $cond;
            $args[] = $_GET[$key];
        }
    }
    if (!empty($_GET['q'])) {
        // Matches name, expertise, designation, languages ("Hindi") and bio text.
        $where[] = '(a.name LIKE ? OR a.skills LIKE ? OR a.short_bio LIKE ? OR a.designation LIKE ? OR a.languages LIKE ?)';
        $like = '%' . trim((string)$_GET['q']) . '%';
        array_push($args, $like, $like, $like, $like, $like);
    }
    if (!empty($_GET['skill'])) {
        $where[] = 'a.skills LIKE ?';
        $args[] = '%"' . $_GET['skill'] . '"%';
    }
    if (!empty($_GET['language'])) {
        $where[] = 'a.languages LIKE ?';
        $args[] = '%"' . $_GET['language'] . '"%';
    }
    if (!empty($_GET['online'])) $where[] = '(a.is_online = 1 AND a.last_seen_at >= (NOW() - INTERVAL 90 SECOND))';

    $rows = q('SELECT ' . ASTRO_SELECT . ' FROM astrologers a WHERE ' . implode(' AND ', $where) .
        ' ORDER BY ' . astro_sort((string)($_GET['sort'] ?? '')) . ' LIMIT 200', $args)->fetchAll();
    json_out(['items' => tr_items(array_map('astro_public', $rows), ['designation', 'short_bio'])]);
}

function h_app_astrologer(string $id): void
{
    app_viewer();
    $a = load_astro((int)$id);
    if (!$a || !$a['is_visible']) fail('Astrologer not found', 404);
    $reviews = q('SELECT r.rating, r.comment, r.created_at, u.name FROM astro_reviews r JOIN app_users u ON u.id = r.user_id
                  WHERE r.astrologer_id = ? AND r.is_visible = 1 ORDER BY r.id DESC LIMIT 20', [$a['id']])->fetchAll();
    $out = astro_public($a, true);
    $me = app_viewer();
    $out['is_following'] = $me['role'] === 'user' && (bool)q("SELECT 1 FROM follows WHERE user_id = ? AND target_type = 'astrologer' AND target_id = ?", [$me['id'], $a['id']])->fetch();
    $out['temple_name'] = $a['temple_id'] ? q('SELECT name FROM temples WHERE id = ?', [$a['temple_id']])->fetchColumn() : null;
    $out['follower_names'] = array_column(q("SELECT u.name FROM follows f JOIN app_users u ON u.id = f.user_id WHERE f.target_type = 'astrologer' AND f.target_id = ? ORDER BY f.created_at DESC LIMIT 6", [$a['id']])->fetchAll(), 'name');
    $out['poojas'] = array_map('pooja_public', q('SELECT p.*, t.name AS temple_name FROM poojas p LEFT JOIN temples t ON t.id = p.temple_id WHERE p.astrologer_id = ? AND p.is_active = 1 ORDER BY p.sort_order LIMIT 20', [$a['id']])->fetchAll());
    $out['communities'] = array_map(fn($c) => community_public($c, $me['role'] === 'user' ? $me['id'] : 0), q('SELECT * FROM communities WHERE astrologer_id = ? AND is_active = 1', [$a['id']])->fetchAll());
    $live = q("SELECT * FROM live_sessions WHERE astrologer_id = ? AND status = 'live' ORDER BY id DESC LIMIT 1", [$a['id']])->fetch();
    $out['live_session'] = $live ? session_public($live) : null;
    $out['reviews'] = array_map(fn($r) => [
        'name' => mb_substr($r['name'], 0, 1) . str_repeat('*', max(2, mb_strlen($r['name']) - 1)),
        'rating' => (int)$r['rating'], 'comment' => $r['comment'], 'created_at' => iso($r['created_at']),
    ], $reviews);
    $out['availability'] = astro_availability($a);
    $out['upcoming_slots'] = (int)q("SELECT COUNT(*) FROM appointments WHERE astrologer_id = ? AND slot_date >= CURDATE() AND status IN ('pending','confirmed')", [$a['id']])->fetchColumn();
    $out = tr_item($out, ['designation', 'short_bio', 'bio', 'temple_name']);
    json_out($out);
}

/* ================= billing gate (free now, paid later) ================= */

function active_package(int $userId): ?array
{
    $p = q("SELECT * FROM user_packages WHERE user_id = ? AND status = 'active' AND (expires_at IS NULL OR expires_at > NOW())
            AND (chat_seconds_left > 0 OR call_seconds_left > 0) ORDER BY expires_at IS NULL, expires_at ASC LIMIT 1", [$userId])->fetch();
    if (!$p) return null;
    return [
        'id' => (int)$p['id'], 'name' => $p['package_name'],
        'chat_minutes_left' => intdiv((int)$p['chat_seconds_left'], 60),
        'call_minutes_left' => intdiv((int)$p['call_seconds_left'], 60),
        'expires_at' => iso($p['expires_at']),
    ];
}

/**
 * Decides if a user may start a chat/video consultation and how it is billed.
 * Returns: [allowed, billing_mode, user_package_id, limit_seconds, message]
 */
function consult_gate(array $user, array $astro, string $type): array
{
    if (app_setting('consult_free_mode', '1') === '1') {
        return ['allowed' => true, 'billing_mode' => 'free', 'user_package_id' => null, 'limit_seconds' => null];
    }

    $trial = (int)app_setting('free_trial_minutes', '0') * 60 - (int)$user['free_seconds_used'];
    if ($trial > 0) return ['allowed' => true, 'billing_mode' => 'trial', 'user_package_id' => null, 'limit_seconds' => $trial];

    $col = $type === 'chat' ? 'chat_seconds_left' : 'call_seconds_left';
    $pkg = q("SELECT * FROM user_packages WHERE user_id = ? AND status = 'active' AND $col > 0
              AND (expires_at IS NULL OR expires_at > NOW()) ORDER BY expires_at IS NULL, expires_at ASC LIMIT 1", [$user['id']])->fetch();
    if ($pkg) return ['allowed' => true, 'billing_mode' => 'package', 'user_package_id' => (int)$pkg['id'], 'limit_seconds' => (int)$pkg[$col]];

    $rate = astro_rate($astro, $type);
    $balance = (float)$user['wallet_balance'] + (float)($user['bonus_balance'] ?? 0);
    if ($rate <= 0) return ['allowed' => true, 'billing_mode' => 'free', 'user_package_id' => null, 'limit_seconds' => null];
    if ($balance >= $rate) {
        return ['allowed' => true, 'billing_mode' => 'wallet', 'user_package_id' => null, 'limit_seconds' => (int)floor($balance / $rate) * 60];
    }

    return ['allowed' => false, 'message' => 'Low wallet balance. Please add money to continue your consultation.'];
}

function require_gate(array $user, array $astro, string $type): array
{
    $gate = consult_gate($user, $astro, $type);
    if (!$gate['allowed']) {
        http_response_code(402);
        header('Content-Type: application/json; charset=utf-8');
        echo json_encode(['error' => $gate['message'], 'code' => 'payment_required']);
        exit;
    }
    return $gate;
}

/** Closes a consultation and records usage for future billing. */
function finish_consultation(array $c, string $status, string $endedBy, ?string $endTime = null): void
{
    $duration = 0;
    if ($c['started_at']) {
        $end = $endTime ? strtotime($endTime) : time();
        $duration = max(0, $end - strtotime($c['started_at']));
        $max = (int)app_setting('max_call_minutes', '60') * 60;
        if ($c['type'] !== 'chat' && $max > 0) $duration = min($duration, $max);
    }
    $amount = $c['billing_mode'] === 'wallet' ? round(ceil($duration / 60) * (float)$c['rate_per_min'], 2) : 0;

    q('UPDATE consultations SET status = ?, ended_at = ' . ($endTime ? '?' : 'NOW()') . ', duration_seconds = ?, amount = ?, ended_by = ?
       WHERE id = ? AND status IN (\'ringing\',\'active\')',
        $endTime ? [$status, $endTime, $duration, $amount, $endedBy, $c['id']] : [$status, $duration, $amount, $endedBy, $c['id']]);

    if ($duration > 0) {
        switch ($c['billing_mode']) {
            case 'trial':
                q('UPDATE app_users SET free_seconds_used = free_seconds_used + ? WHERE id = ?', [$duration, $c['user_id']]);
                break;
            case 'package':
                $col = $c['type'] === 'chat' ? 'chat_seconds_left' : 'call_seconds_left';
                q("UPDATE user_packages SET $col = GREATEST(0, CAST($col AS SIGNED) - ?) WHERE id = ?", [$duration, $c['user_package_id']]);
                break;
            case 'wallet':
                if ($amount > 0) {
                    $astroName = (string)q('SELECT name FROM astrologers WHERE id = ?', [$c['astrologer_id']])->fetchColumn();
                    $kind = ['chat' => 'Chat', 'audio' => 'Audio Call', 'video' => 'Video Call'][$c['type']] ?? 'Consultation';
                    wallet_debit((int)$c['user_id'], $amount, 'consultation', "Consultation - $astroName", $kind . ' • ' . format_duration($duration), 'consultation', (int)$c['id']);
                    q('UPDATE consultations SET astro_earning = ? WHERE id = ?', [round($amount * (1 - commission_for((int)$c['astrologer_id']) / 100), 2), $c['id']]);
                    premium_consult_cashback((int)$c['user_id'], $amount, (int)$c['id']);
                }
                break;
        }
    }
    if ($status === 'completed') q('UPDATE astrologers SET total_consultations = total_consultations + 1 WHERE id = ?', [$c['astrologer_id']]);
    if ($status === 'completed' && $duration > 0) engage_after_consultation($c);

    if ($c['conversation_id']) {
        $label = ['video' => 'Video call', 'audio' => 'Audio call'][$c['type']] ?? 'Chat';
        $text = match ($status) {
            'completed' => "$label ended · " . format_duration($duration),
            'missed' => "Missed $label",
            'rejected' => "$label declined",
            'cancelled' => "$label cancelled",
            default => "$label ended",
        };
        add_message((int)$c['conversation_id'], 'system', $text);
    }
}

function format_duration(int $s): string
{
    if ($s < 60) return $s . ' sec';
    $m = intdiv($s, 60);
    return $m . ' min' . ($s % 60 ? ' ' . ($s % 60) . ' sec' : '');
}

function consultation_public(?array $c): ?array
{
    if (!$c) return null;
    return [
        'id' => (int)$c['id'], 'type' => $c['type'], 'status' => $c['status'], 'billing_mode' => $c['billing_mode'],
        'rate_per_min' => (float)$c['rate_per_min'],
        'started_at' => iso($c['started_at']), 'ended_at' => iso($c['ended_at']), 'duration_seconds' => (int)$c['duration_seconds'],
        'amount' => (float)$c['amount'], 'created_at' => iso($c['created_at']),
        // Running paid session: how long it may last before the balance / minutes run out.
        'limit_seconds' => $c['status'] === 'active' && $c['billing_mode'] !== 'free' ? session_limit_seconds($c) : null,
    ];
}

/* ================= conversations & chat ================= */

function get_or_create_conversation(int $userId, int $astroId): array
{
    q('INSERT IGNORE INTO conversations (user_id, astrologer_id) VALUES (?, ?)', [$userId, $astroId]);
    return q('SELECT * FROM conversations WHERE user_id = ? AND astrologer_id = ?', [$userId, $astroId])->fetch();
}

/** Loads a conversation the current account is part of. */
function my_conversation(array $me, int $id): array
{
    $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
    $c = q("SELECT * FROM conversations WHERE id = ? AND $col = ?", [$id, $me['id']])->fetch();
    if (!$c) fail('Conversation not found', 404);
    return $c;
}

function add_message(int $convId, string $sender, string $body): array
{
    $now = date('Y-m-d H:i:s');
    q('INSERT INTO messages (conversation_id, sender_type, body, created_at) VALUES (?, ?, ?, ?)', [$convId, $sender, $body, $now]);
    $id = (int)db()->lastInsertId();
    $typingCol = $sender === 'user' ? 'user_typing_at' : ($sender === 'astrologer' ? 'astro_typing_at' : null);
    q('UPDATE conversations SET last_message_id = ?, last_message_at = ?' . ($typingCol ? ", $typingCol = NULL" : '') . ' WHERE id = ?', [$id, $now, $convId]);
    return ['id' => $id, 'sender' => $sender, 'body' => $body, 'created_at' => iso($now)];
}

/** Active chat session of a conversation; auto-closes it when idle for too long. */
function active_chat(array $conv): ?array
{
    $c = q("SELECT * FROM consultations WHERE conversation_id = ? AND type = 'chat' AND status = 'active' ORDER BY id DESC LIMIT 1", [$conv['id']])->fetch();
    if (!$c) return null;
    $idle = max(1, (int)app_setting('chat_idle_minutes', '10')) * 60;
    if (strtotime($c['last_activity_at'] ?? $c['started_at']) < time() - $idle) {
        finish_consultation($c, 'completed', 'idle', $c['last_activity_at']);
        return null;
    }
    // Paid chat ends by itself when the wallet / trial / package minutes run out (charged at the end).
    $limit = session_limit_seconds($c);
    if ($limit !== null && strtotime($c['started_at']) + $limit <= time()) {
        finish_consultation($c, 'completed', 'balance', date('Y-m-d H:i:s', strtotime($c['started_at']) + $limit));
        return null;
    }
    return $c;
}

/** Seconds a running session may last before the user's money / minutes run out (null = no limit). */
function session_limit_seconds(array $c): ?int
{
    $u = q('SELECT wallet_balance, bonus_balance, free_seconds_used FROM app_users WHERE id = ?', [$c['user_id']])->fetch();
    if (!$u) return null;
    switch ($c['billing_mode']) {
        case 'wallet':
            $rate = (float)$c['rate_per_min'];
            return $rate > 0 ? (int)floor(((float)$u['wallet_balance'] + (float)$u['bonus_balance']) / $rate) * 60 : null;
        case 'trial':
            return max(0, (int)app_setting('free_trial_minutes', '0') * 60 - (int)$u['free_seconds_used']);
        case 'package':
            $col = $c['type'] === 'chat' ? 'chat_seconds_left' : 'call_seconds_left';
            $left = q("SELECT $col FROM user_packages WHERE id = ?", [$c['user_package_id']])->fetchColumn();
            return $left === false ? null : (int)$left;
    }
    return null;
}

/** What a finished session cost, for the summary shown to the user after it ends. */
function session_bill(array $c): array
{
    $u = q('SELECT wallet_balance + bonus_balance FROM app_users WHERE id = ?', [$c['user_id']])->fetchColumn();
    return [
        'consultation_id' => (int)$c['id'], 'billing_mode' => $c['billing_mode'], 'duration_seconds' => (int)$c['duration_seconds'],
        'minutes' => (int)ceil((int)$c['duration_seconds'] / 60), 'rate_per_min' => (float)$c['rate_per_min'],
        'amount' => (float)$c['amount'], 'wallet_balance' => round((float)$u, 2), 'ended_by' => $c['ended_by'] ?? null,
    ];
}

function start_chat(array $user, array $astro, array $conv, array $gate): array
{
    $now = date('Y-m-d H:i:s');
    q("INSERT INTO consultations (user_id, astrologer_id, conversation_id, type, status, billing_mode, user_package_id, rate_per_min, started_at, last_activity_at, created_at)
       VALUES (?, ?, ?, 'chat', 'active', ?, ?, ?, ?, ?, ?)",
        [$user['id'], $astro['id'], $conv['id'], $gate['billing_mode'], $gate['user_package_id'], $astro['chat_rate'], $now, $now, $now]);
    $id = (int)db()->lastInsertId();
    add_message((int)$conv['id'], 'system', 'Chat started' . ($gate['billing_mode'] === 'free' ? ' · Free consultation' : ''));
    return q('SELECT * FROM consultations WHERE id = ?', [$id])->fetch();
}

function conversation_summary(array $me, array $c): array
{
    $isUser = $me['role'] === 'user';
    $myRead = (int)($isUser ? $c['user_last_read_id'] : $c['astro_last_read_id']);
    $unread = (int)q("SELECT COUNT(*) FROM messages WHERE conversation_id = ? AND id > ? AND sender_type = ?",
        [$c['id'], $myRead, $isUser ? 'astrologer' : 'user'])->fetchColumn();
    $last = $c['last_message_id'] ? q('SELECT sender_type, body, created_at FROM messages WHERE id = ?', [$c['last_message_id']])->fetch() : null;

    if ($isUser) {
        $peer = astro_public(load_astro((int)$c['astrologer_id']));
    } else {
        $peer = user_for_astrologer(q('SELECT * FROM app_users WHERE id = ?', [$c['user_id']])->fetch());
    }
    return [
        'id' => (int)$c['id'],
        'peer' => $peer,
        'last_message' => $last ? ['sender' => $last['sender_type'], 'body' => $last['body'], 'created_at' => iso($last['created_at'])] : null,
        'unread' => $unread,
        'has_active_chat' => (bool)q("SELECT 1 FROM consultations WHERE conversation_id = ? AND type = 'chat' AND status = 'active'", [$c['id']])->fetch(),
    ];
}

function h_app_conversations(): void
{
    $me = app_auth();
    $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
    $rows = q("SELECT * FROM conversations WHERE $col = ? AND last_message_id IS NOT NULL ORDER BY last_message_at DESC LIMIT 200", [$me['id']])->fetchAll();
    json_out(['items' => array_map(fn($c) => conversation_summary($me, $c), $rows)]);
}

/** User opens chat with an astrologer -> returns the conversation (no session is started until the first message). */
function h_app_open_conversation(): void
{
    $me = app_auth('user');
    $astro = load_astro((int)(body()['astrologer_id'] ?? 0));
    if (!$astro || !$astro['is_visible']) fail('Astrologer not available', 404);
    block_guard($me, 'astrologer', (int)$astro['id']);
    $conv = get_or_create_conversation($me['id'], (int)$astro['id']);
    json_out(conversation_summary($me, $conv) + ['gate' => consult_gate($me['row'], $astro, 'chat')]);
}

/** Polling endpoint: new messages after `after_id`, peer typing/online/read state and current session. */
function h_app_messages(string $id): void
{
    $me = app_auth();
    $conv = my_conversation($me, (int)$id);
    $isUser = $me['role'] === 'user';
    $after = max(0, (int)($_GET['after_id'] ?? 0));

    if ($after > 0) {
        $rows = q('SELECT id, sender_type, body, created_at FROM messages WHERE conversation_id = ? AND id > ? ORDER BY id ASC LIMIT 200', [$conv['id'], $after])->fetchAll();
    } else {
        // first load: latest 50 (or older page with before_id)
        $before = (int)($_GET['before_id'] ?? 0);
        $rows = array_reverse(q('SELECT id, sender_type, body, created_at FROM messages WHERE conversation_id = ?' . ($before ? ' AND id < ' . $before : '') .
            ' ORDER BY id DESC LIMIT 50', [$conv['id']])->fetchAll());
    }
    $messages = array_map(fn($m) => ['id' => (int)$m['id'], 'sender' => $m['sender_type'], 'body' => $m['body'], 'created_at' => iso($m['created_at'])], $rows);

    // mark as read
    $maxId = (int)($conv['last_message_id'] ?? 0);
    $readCol = $isUser ? 'user_last_read_id' : 'astro_last_read_id';
    if ($maxId > (int)$conv[$readCol]) q("UPDATE conversations SET $readCol = ? WHERE id = ?", [$maxId, $conv['id']]);

    $peerTyping = $isUser ? $conv['astro_typing_at'] : $conv['user_typing_at'];
    $session = active_chat($conv);

    if ($isUser) {
        $peer = load_astro((int)$conv['astrologer_id']);
        $peerOnline = (bool)$peer['online_now'];
        $peerBusy = (bool)$peer['busy'];
    } else {
        $peer = q('SELECT last_seen_at FROM app_users WHERE id = ?', [$conv['user_id']])->fetch();
        $peerOnline = $peer['last_seen_at'] && strtotime($peer['last_seen_at']) >= time() - ONLINE_WINDOW_SECONDS;
        $peerBusy = false;
    }

    json_out([
        'messages' => $messages,
        'peer_typing' => $peerTyping && strtotime($peerTyping) >= time() - TYPING_WINDOW_SECONDS,
        'peer_online' => $peerOnline,
        'peer_busy' => $peerBusy,
        'peer_last_read_id' => (int)($isUser ? $conv['astro_last_read_id'] : $conv['user_last_read_id']),
        'session' => consultation_public($session),
        'server_time' => iso(date('Y-m-d H:i:s')),
    ]);
}

function h_app_send_message(string $id, ?string $override = null): void
{
    $me = app_auth();
    $conv = my_conversation($me, (int)$id);
    $text = $override ?? trim((string)(body()['body'] ?? ''));
    if ($text === '') fail('Message is empty');
    if (mb_strlen($text) > 2000) fail('Message is too long (max 2000 characters)');
    $me['role'] === 'user' ? block_guard($me, 'astrologer', (int)$conv['astrologer_id']) : block_guard($me, 'user', (int)$conv['user_id']);
    if ($override === null) $text = spam_guard($me, $text, 'chat', ['conversation_id' => (int)$conv['id']]);

    $session = active_chat($conv);
    $started = null;
    if ($me['role'] === 'user') {
        $astro = load_astro((int)$conv['astrologer_id']);
        if (!$session) {
            if (!$astro['is_visible'] || !$astro['chat_enabled']) fail('This astrologer is not available for chat right now');
            $gate = require_gate($me['row'], $astro, 'chat');
            $session = $started = start_chat($me['row'], $astro, $conv, $gate);
            if (!$astro['online_now'] && !empty($astro['auto_reply'])) add_message((int)$conv['id'], 'astrologer', $astro['auto_reply']);
        }
    } elseif (!$session) {
        // Astrologer may reply in an existing conversation; it does not start a billable session.
    }

    if ($session) q('UPDATE consultations SET last_activity_at = NOW() WHERE id = ?', [$session['id']]);
    $msg = add_message((int)$conv['id'], $me['role'], $text);
    notify_chat_message($me, $conv, $text);
    json_out(['message' => $msg, 'session' => consultation_public($session), 'session_started' => (bool)$started], 201);
}

/** Photo in chat: stored as a message "[image]uploads/chat/...". */
function h_app_send_image(string $id): void
{
    $me = app_auth();
    my_conversation($me, (int)$id);
    $files = uploaded_files('image');
    if (!$files) fail('Please choose a photo');
    h_app_send_message($id, '[image]' . save_image($files[0], 'chat'));
}

function h_app_typing(string $id): void
{
    $me = app_auth();
    $conv = my_conversation($me, (int)$id);
    $col = $me['role'] === 'user' ? 'user_typing_at' : 'astro_typing_at';
    q("UPDATE conversations SET $col = NOW() WHERE id = ?", [$conv['id']]);
    json_out(['ok' => true]);
}

function h_app_end_chat(string $id): void
{
    $me = app_auth();
    $conv = my_conversation($me, (int)$id);
    $session = active_chat($conv);
    if ($session) finish_consultation($session, 'completed', $me['role']);
    // The session may also have just closed by itself (idle or balance used up) — bill that one.
    $done = $session
        ? q('SELECT * FROM consultations WHERE id = ?', [$session['id']])->fetch()
        : q("SELECT * FROM consultations WHERE conversation_id = ? AND type = 'chat' AND status = 'completed' AND ended_at >= (NOW() - INTERVAL 5 MINUTE) ORDER BY id DESC LIMIT 1", [$conv['id']])->fetch();
    json_out(['ok' => true, 'consultation_id' => $done ? (int)$done['id'] : null, 'bill' => $done ? session_bill($done) : null]);
}

/* ================= video calls (Agora) ================= */

function call_payload(array $c, string $role): array
{
    $agora = cfg('agora') ?: [];
    $uid = $role === 'user' ? 1 : 2;
    $out = consultation_public($c);
    $out['channel'] = $c['channel_name'];
    $out['conversation_id'] = $c['conversation_id'] ? (int)$c['conversation_id'] : null;
    $out['max_seconds'] = (int)app_setting('max_call_minutes', '60') * 60;
    $out['server_time'] = iso(date('Y-m-d H:i:s'));
    if (in_array($c['status'], ['ringing', 'active'], true)) {
        $out['agora'] = [
            'app_id' => $agora['app_id'] ?? '',
            'uid' => $uid,
            'token' => !empty($agora['app_certificate'])
                ? AgoraToken::rtc($agora['app_id'] ?? '', $agora['app_certificate'], (string)$c['channel_name'], $uid, 4 * 3600)
                : null,
        ];
    }
    $out['rate_per_min'] = (float)$c['rate_per_min'];
    $u = q('SELECT * FROM app_users WHERE id = ?', [$c['user_id']])->fetch();
    if ($role === 'user') {
        $out['astrologer'] = astro_public(load_astro((int)$c['astrologer_id']));
        $out['wallet_balance'] = round((float)$u['wallet_balance'] + (float)$u['bonus_balance'], 2);
    } else {
        $out['user'] = user_for_astrologer($u);
    }
    return $out;
}

/** Applies timeouts (missed / max duration) and returns the fresh row. */
function refresh_call(array $c): array
{
    if ($c['status'] === 'ringing' && strtotime($c['created_at']) < time() - RING_TIMEOUT_SECONDS) {
        finish_consultation($c, 'missed', 'timeout');
        $astroName = (string)q('SELECT name FROM astrologers WHERE id = ?', [$c['astrologer_id']])->fetchColumn();
        notify_event('missed_call', 'user', (int)$c['user_id'], ['from' => $astroName], ['dedupe' => 'missed:' . $c['id'], 'data' => ['type' => 'call', 'astrologer_id' => (string)$c['astrologer_id']]]);
    } elseif ($c['status'] === 'active') {
        $max = (int)app_setting('max_call_minutes', '60') * 60;
        if ($max > 0 && strtotime($c['started_at']) < time() - $max) finish_consultation($c, 'completed', 'limit');
    }
    return q('SELECT * FROM consultations WHERE id = ?', [$c['id']])->fetch();
}

function my_call(array $me, int $id): array
{
    $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
    $c = q("SELECT * FROM consultations WHERE id = ? AND type IN ('video','audio') AND $col = ?", [$id, $me['id']])->fetch();
    if (!$c) fail('Call not found', 404);
    return refresh_call($c);
}

function h_app_start_call(): void
{
    $me = app_auth('user');
    if (empty((cfg('agora') ?: [])['app_id'])) fail('Video calling is not configured yet. Please try chat.', 503);

    $astro = load_astro((int)(body()['astrologer_id'] ?? 0));
    if (!$astro || !$astro['is_visible']) fail('Astrologer not available', 404);
    block_guard($me, 'astrologer', (int)$astro['id']);
    $type = (body()['type'] ?? 'video') === 'audio' ? 'audio' : 'video';
    $appointmentId = !empty(body()['appointment_id']) ? (int)body()['appointment_id'] : null;

    // close stale calls of this astrologer / user first
    foreach (q("SELECT * FROM consultations WHERE type IN ('video','audio') AND status IN ('ringing','active') AND (astrologer_id = ? OR user_id = ?)", [$astro['id'], $me['id']])->fetchAll() as $old) {
        refresh_call($old);
    }
    $astro = load_astro((int)$astro['id']);

    if ($type === 'video' && !$astro['call_enabled']) fail('This astrologer is not taking video calls right now');
    if ($type === 'audio' && !($astro['audio_enabled'] ?? 1)) fail('This astrologer is not taking audio calls right now');
    if (!$astro['online_now']) fail($astro['name'] . ' is offline right now. Please try later or send a chat message.');
    if ($astro['busy']) fail($astro['name'] . ' is busy on another call. Please try again in a few minutes.');
    if (q("SELECT 1 FROM consultations WHERE user_id = ? AND type IN ('video','audio') AND status IN ('ringing','active')", [$me['id']])->fetch()) {
        fail('You already have a call in progress');
    }

    $gate = require_gate($me['row'], $astro, $type);
    $conv = get_or_create_conversation($me['id'], (int)$astro['id']);
    $now = date('Y-m-d H:i:s');
    q("INSERT INTO consultations (user_id, astrologer_id, conversation_id, appointment_id, type, status, channel_name, billing_mode, user_package_id, rate_per_min, created_at)
       VALUES (?, ?, ?, ?, ?, 'ringing', '', ?, ?, ?, ?)",
        [$me['id'], $astro['id'], $conv['id'], $appointmentId, $type, $gate['billing_mode'], $gate['user_package_id'], astro_rate($astro, $type), $now]);
    $id = (int)db()->lastInsertId();
    q('UPDATE consultations SET channel_name = ? WHERE id = ?', ['astro_call_' . $id . '_' . bin2hex(random_bytes(4)), $id]);
    notify_event('astro_incoming_call', 'astrologer', (int)$astro['id'], ['from' => $me['row']['name'] ?: 'A user', 'type' => $type],
        ['dedupe' => "call:$id", 'data' => ['type' => 'call', 'call_id' => (string)$id]]);

    json_out(call_payload(q('SELECT * FROM consultations WHERE id = ?', [$id])->fetch(), 'user'), 201);
}

function h_app_call(string $id): void
{
    $me = app_auth();
    json_out(call_payload(my_call($me, (int)$id), $me['role']));
}

function h_app_accept_call(string $id): void
{
    $me = app_auth('astrologer');
    $c = my_call($me, (int)$id);
    if ($c['status'] !== 'ringing') fail('This call is no longer available', 409);
    q("UPDATE consultations SET status = 'active', started_at = NOW(), last_activity_at = NOW() WHERE id = ?", [$c['id']]);
    add_message((int)$c['conversation_id'], 'system', ($c['type'] === 'audio' ? 'Audio' : 'Video') . ' call started');
    json_out(call_payload(q('SELECT * FROM consultations WHERE id = ?', [$c['id']])->fetch(), 'astrologer'));
}

function h_app_reject_call(string $id): void
{
    $me = app_auth('astrologer');
    $c = my_call($me, (int)$id);
    if ($c['status'] === 'ringing') finish_consultation($c, 'rejected', 'astrologer');
    json_out(['ok' => true]);
}

function h_app_end_call(string $id): void
{
    $me = app_auth();
    $c = my_call($me, (int)$id);
    if ($c['status'] === 'ringing') finish_consultation($c, $me['role'] === 'user' ? 'cancelled' : 'rejected', $me['role']);
    elseif ($c['status'] === 'active') finish_consultation($c, 'completed', $me['role']);
    json_out(call_payload(q('SELECT * FROM consultations WHERE id = ?', [$c['id']])->fetch(), $me['role']));
}

/* ================= astrologer app ================= */

function h_app_astro_status(): void
{
    $me = app_auth('astrologer');
    $online = !empty(body()['online']) ? 1 : 0;
    if ($online && ($me['row']['approval_status'] ?? 'approved') !== 'approved') fail('Your profile is under review. You can go online once it is approved.');
    q('UPDATE astrologers SET is_online = ?, last_seen_at = NOW() WHERE id = ?', [$online, $me['id']]);
    json_out(account_payload('astrologer', $me['row']));
}

/** Astrologer app calls this every few seconds: incoming calls + unread chats. */
function h_app_astro_poll(): void
{
    $me = app_auth('astrologer');
    $incoming = null;
    foreach (q("SELECT * FROM consultations WHERE astrologer_id = ? AND type IN ('video','audio') AND status IN ('ringing','active') ORDER BY id DESC", [$me['id']])->fetchAll() as $c) {
        $c = refresh_call($c);
        if ($c['status'] === 'ringing' && !$incoming) $incoming = call_payload($c, 'astrologer');
    }
    $unread = (int)q("SELECT COUNT(*) FROM messages m JOIN conversations c ON c.id = m.conversation_id
                      WHERE c.astrologer_id = ? AND m.sender_type = 'user' AND m.id > c.astro_last_read_id", [$me['id']])->fetchColumn();
    $active = (int)q("SELECT COUNT(*) FROM consultations WHERE astrologer_id = ? AND type = 'chat' AND status = 'active'", [$me['id']])->fetchColumn();
    $astro = load_astro($me['id']);
    json_out([
        'incoming_call' => $incoming,
        'unread_messages' => $unread,
        'active_chats' => $active,
        'online' => (bool)$astro['online_now'],
        'is_online_switch' => (bool)$astro['is_online'],
        'is_visible' => (bool)$astro['is_visible'],
        'pending_bookings' => (int)q("SELECT COUNT(*) FROM pooja_bookings WHERE astrologer_id = ? AND status = 'pending'", [$me['id']])->fetchColumn(),
        'unread_notifications' => unread_notifications('astrologer', $me['id']),
        'approval_status' => $astro['approval_status'] ?? 'approved',
    ]);
}

/** User app: unread count for the badge. */
function h_app_user_poll(): void
{
    $me = app_auth('user');
    $unread = (int)q("SELECT COUNT(*) FROM messages m JOIN conversations c ON c.id = m.conversation_id
                      WHERE c.user_id = ? AND m.sender_type = 'astrologer' AND m.id > c.user_last_read_id", [$me['id']])->fetchColumn();
    $u = q('SELECT wallet_balance, bonus_balance FROM app_users WHERE id = ?', [$me['id']])->fetch();
    json_out([
        'unread_messages' => $unread,
        'wallet' => round((float)$u['wallet_balance'] + (float)$u['bonus_balance'], 2),
        'cart_count' => (int)q('SELECT COALESCE(SUM(qty), 0) FROM cart_items WHERE user_id = ?', [$me['id']])->fetchColumn(),
        'unread_notifications' => unread_notifications('user', $me['id']),
        'missed_calls' => (int)q("SELECT COUNT(*) FROM consultations WHERE user_id = ? AND status = 'missed' AND created_at >= (NOW() - INTERVAL 7 DAY)", [$me['id']])->fetchColumn(),
    ]);
}

/* ================= history, reviews, packages ================= */

function h_app_consultations(): void
{
    $me = app_auth();
    $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
    $rows = q("SELECT c.*, r.rating AS my_rating FROM consultations c LEFT JOIN astro_reviews r ON r.consultation_id = c.id
               WHERE c.$col = ? AND c.status NOT IN ('ringing') ORDER BY c.id DESC LIMIT 100", [$me['id']])->fetchAll();
    $items = [];
    foreach ($rows as $c) {
        $item = consultation_public($c);
        $item['rating'] = $c['my_rating'] !== null ? (int)$c['my_rating'] : null;
        $item['conversation_id'] = $c['conversation_id'] ? (int)$c['conversation_id'] : null;
        if ($me['role'] === 'user') {
            $a = q('SELECT id, name, photo, is_verified FROM astrologers WHERE id = ?', [$c['astrologer_id']])->fetch();
            $item['peer'] = ['id' => (int)$a['id'], 'name' => $a['name'], 'photo' => $a['photo'] ?: null, 'verified' => !empty($a['is_verified'])];
        } else {
            $u = q('SELECT id, name FROM app_users WHERE id = ?', [$c['user_id']])->fetch();
            $item['peer'] = ['id' => (int)$u['id'], 'name' => $u['name'], 'photo' => null];
        }
        $items[] = $item;
    }
    json_out(['items' => $items]);
}

function h_app_review(string $id): void
{
    $me = app_auth('user');
    $b = body();
    $c = q("SELECT * FROM consultations WHERE id = ? AND user_id = ? AND status = 'completed'", [(int)$id, $me['id']])->fetch();
    if (!$c) fail('You can rate only completed consultations', 404);
    $rating = (int)($b['rating'] ?? 0);
    if ($rating < 1 || $rating > 5) fail('Rating must be between 1 and 5');

    q('INSERT INTO astro_reviews (consultation_id, user_id, astrologer_id, rating, comment) VALUES (?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE rating = VALUES(rating), comment = VALUES(comment)',
        [$c['id'], $me['id'], $c['astrologer_id'], $rating, str_in($b, 'comment', 1000)]);
    recalc_rating((int)$c['astrologer_id']);
    engage_after_review($me['id'], (int)$c['id']);
    json_out(['ok' => true]);
}

function recalc_rating(int $astroId): void
{
    q('UPDATE astrologers a SET
         rating = (SELECT COALESCE(AVG(rating), 0) FROM astro_reviews WHERE astrologer_id = a.id AND is_visible = 1),
         rating_count = (SELECT COUNT(*) FROM astro_reviews WHERE astrologer_id = a.id AND is_visible = 1)
       WHERE a.id = ?', [$astroId]);
}

function h_app_packages(): void
{
    $me = app_viewer();
    $rows = q('SELECT * FROM packages WHERE is_active = 1 ORDER BY sort_order, price')->fetchAll();
    json_out([
        'free_mode' => app_setting('consult_free_mode', '1') === '1',
        'purchase_enabled' => false, // will become true once a payment gateway is connected
        'items' => array_map(fn($p) => [
            'id' => (int)$p['id'], 'name' => $p['name'], 'description' => $p['description'], 'price' => (float)$p['price'],
            'chat_minutes' => (int)$p['chat_minutes'], 'call_minutes' => (int)$p['call_minutes'], 'validity_days' => (int)$p['validity_days'],
        ], $rows),
        'active_package' => $me['role'] === 'user' ? active_package($me['id']) : null,
    ]);
}

/* ================= ADMIN: astrologers ================= */

function h_admin_astrologers(): void
{
    require_admin();
    $where = [];
    $args = [];
    if (!empty($_GET['q'])) {
        $where[] = '(a.name LIKE ? OR a.email LIKE ? OR a.phone LIKE ?)';
        $like = '%' . $_GET['q'] . '%';
        array_push($args, $like, $like, $like);
    }
    if (isset($_GET['visible']) && $_GET['visible'] !== '') {
        $where[] = 'a.is_visible = ?';
        $args[] = (int)$_GET['visible'];
    }
    if (!empty($_GET['approval'])) {
        $where[] = 'a.approval_status = ?';
        $args[] = $_GET['approval'];
    }
    $rows = q('SELECT ' . ASTRO_SELECT . ' FROM astrologers a' . ($where ? ' WHERE ' . implode(' AND ', $where) : '') .
        " ORDER BY a.approval_status = 'pending' DESC, a.sort_order ASC, a.id DESC", $args)->fetchAll();
    json_out(['items' => array_map(fn($a) => astro_public($a, true) + [
        'email' => $a['email'], 'phone' => $a['phone'], 'is_visible' => (bool)$a['is_visible'], 'is_verified' => !empty($a['is_verified']),
        'sort_order' => (int)$a['sort_order'], 'created_at' => iso($a['created_at']),
        'approval_status' => $a['approval_status'], 'reject_reason' => $a['reject_reason'],
        'commission_percent' => $a['commission_percent'] !== null ? (float)$a['commission_percent'] : '',
        'is_blocked' => !empty($a['is_blocked']), 'block_reason' => $a['block_reason'] ?? null,
        'reports' => (int)q("SELECT COUNT(*) FROM reports WHERE target_type = 'astrologer' AND target_id = ?", [$a['id']])->fetchColumn(),
    ], $rows), 'skills' => ASTRO_SKILLS, 'languages' => ASTRO_LANGUAGES,
        'temples' => array_map(fn($t) => ['value' => (int)$t['id'], 'label' => $t['name']], q('SELECT id, name FROM temples ORDER BY name')->fetchAll())]);
}

function h_admin_save_astrologer(?string $id = null): void
{
    require_admin();
    $b = body();
    $existing = $id ? q('SELECT * FROM astrologers WHERE id = ?', [(int)$id])->fetch() : null;
    if ($id && !$existing) fail('Astrologer not found', 404);

    $name = str_in($b, 'name', 120);
    $email = str_in($b, 'email', 150);
    $password = (string)($b['password'] ?? '');
    if (!$name) fail('Name is required');
    if (!$email || !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('A valid login email is required');
    if (q('SELECT id FROM astrologers WHERE email = ? AND id <> ?', [$email, (int)$id])->fetch()) fail('Another astrologer already uses this email');
    if (!$existing && strlen($password) < 6) fail('Password must be at least 6 characters');
    if ($existing && $password !== '' && strlen($password) < 6) fail('Password must be at least 6 characters');

    $bool = fn($k, $def) => isset($b[$k]) ? (int)(!empty($b[$k]) && $b[$k] !== 'false' && $b[$k] !== '0') : $def;
    $data = [
        'name' => $name, 'email' => $email, 'phone' => str_in($b, 'phone', 30),
        'designation' => str_in($b, 'designation', 60) ?: 'Pandit',
        'temple_id' => !empty($b['temple_id']) ? (int)$b['temple_id'] : null,
        'gender' => str_in($b, 'gender', 20),
        'experience_years' => max(0, (int)($b['experience_years'] ?? 0)),
        'languages' => list_input($b['languages'] ?? []),
        'skills' => list_input($b['skills'] ?? []),
        'short_bio' => str_in($b, 'short_bio', 255),
        'bio' => str_in($b, 'bio', 10000),
        'chat_rate' => max(0, (float)($b['chat_rate'] ?? 0)),
        'audio_rate' => max(0, (float)($b['audio_rate'] ?? 0)),
        'call_rate' => max(0, (float)($b['call_rate'] ?? 0)),
        'chat_enabled' => $bool('chat_enabled', 1),
        'audio_enabled' => $bool('audio_enabled', 1),
        'call_enabled' => $bool('call_enabled', 1),
        'city' => str_in($b, 'city', 120),
        'commission_percent' => isset($b['commission_percent']) && $b['commission_percent'] !== '' ? max(0, min(100, (float)$b['commission_percent'])) : null,
        'is_visible' => $bool('is_visible', 1),
        'sort_order' => (int)($b['sort_order'] ?? 0),
    ];
    if (isset($b['is_verified'])) $data['is_verified'] = $bool('is_verified', 0);
    if ($password !== '') $data['password_hash'] = password_hash($password, PASSWORD_DEFAULT);

    $cover = uploaded_files('cover_image');
    if ($cover) {
        $data['cover_image'] = save_image($cover[0], 'astrologers');
        if ($existing) delete_upload($existing['cover_image'] ?? null);
    } elseif ($existing && !empty($b['remove_cover_image'])) {
        delete_upload($existing['cover_image'] ?? null);
        $data['cover_image'] = null;
    }

    $photo = uploaded_files('photo');
    if ($photo) {
        $data['photo'] = save_image($photo[0], 'astrologers');
        if ($existing) delete_upload($existing['photo']);
    } elseif ($existing && !empty($b['remove_photo'])) {
        delete_upload($existing['photo']);
        $data['photo'] = null;
    }

    if ($existing) {
        $sets = implode(', ', array_map(fn($c) => "$c = ?", array_keys($data)));
        q("UPDATE astrologers SET $sets WHERE id = ?", [...array_values($data), (int)$id]);
        if ($password !== '') q("DELETE FROM app_tokens WHERE owner_type = 'astrologer' AND owner_id = ?", [(int)$id]);
        $newId = (int)$id;
    } else {
        $cols = array_keys($data);
        q('INSERT INTO astrologers (' . implode(',', $cols) . ') VALUES (' . implode(',', array_fill(0, count($cols), '?')) . ')', array_values($data));
        $newId = (int)db()->lastInsertId();
    }
    $a = load_astro($newId);
    json_out(astro_public($a, true) + ['email' => $a['email'], 'phone' => $a['phone'], 'is_visible' => (bool)$a['is_visible'], 'is_verified' => !empty($a['is_verified']), 'sort_order' => (int)$a['sort_order']], $existing ? 200 : 201);
}

function h_admin_update_astrologer(string $id): void { h_admin_save_astrologer($id); }

function h_admin_toggle_astrologer(string $id): void
{
    require_admin();
    $b = body();
    $field = $b['field'] ?? '';
    if (!in_array($field, ['is_visible', 'is_verified', 'chat_enabled', 'audio_enabled', 'call_enabled'], true)) fail('Invalid field');
    q("UPDATE astrologers SET $field = ? WHERE id = ?", [!empty($b['value']) ? 1 : 0, (int)$id]);
    json_out(['ok' => true]);
}

function h_admin_delete_astrologer(string $id): void
{
    require_admin();
    $a = q('SELECT * FROM astrologers WHERE id = ?', [(int)$id])->fetch();
    if (!$a) fail('Astrologer not found', 404);
    q("DELETE FROM app_tokens WHERE owner_type = 'astrologer' AND owner_id = ?", [(int)$id]);
    q('DELETE FROM astrologers WHERE id = ?', [(int)$id]);
    delete_upload($a['photo']);
    json_out(['ok' => true]);
}

/* ================= ADMIN: app users, consultations, packages, settings ================= */

function h_admin_app_users(): void
{
    require_admin();
    $where = [];
    $args = [];
    if (!empty($_GET['q'])) {
        $where[] = '(u.name LIKE ? OR u.phone LIKE ? OR u.email LIKE ?)';
        $like = '%' . $_GET['q'] . '%';
        array_push($args, $like, $like, $like);
    }
    if (!empty($_GET['status'])) {
        $where[] = 'u.status = ?';
        $args[] = $_GET['status'];
    }
    $limit = 30;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $sqlWhere = $where ? 'WHERE ' . implode(' AND ', $where) : '';
    $total = (int)q("SELECT COUNT(*) FROM app_users u $sqlWhere", $args)->fetchColumn();
    $rows = q("SELECT u.*, (SELECT COUNT(*) FROM consultations c WHERE c.user_id = u.id AND c.status = 'completed') AS consultations
               FROM app_users u $sqlWhere ORDER BY u.id DESC LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();
    json_out([
        'items' => array_map(fn($u) => user_public($u) + [
            'status' => $u['status'], 'consultations' => (int)$u['consultations'], 'created_at' => iso($u['created_at']),
            'last_seen_at' => iso($u['last_seen_at']), 'free_minutes_used' => intdiv((int)$u['free_seconds_used'], 60),
            'active_package' => active_package((int)$u['id']),
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => (int)ceil($total / $limit),
    ]);
}

function h_admin_update_app_user(string $id): void
{
    require_admin();
    $status = body()['status'] ?? '';
    if (!in_array($status, ['active', 'blocked'], true)) fail('Invalid status');
    set_account_blocked('user', (int)$id, $status === 'blocked', str_in(body(), 'reason', 255) ?? 'Blocked by admin', admin_actor());
    json_out(['ok' => true]);
}

function h_admin_delete_app_user(string $id): void
{
    require_admin();
    q("DELETE FROM app_tokens WHERE owner_type = 'user' AND owner_id = ?", [(int)$id]);
    q('DELETE FROM app_users WHERE id = ?', [(int)$id]);
    json_out(['ok' => true]);
}

/** Admin gives a package to a user (useful before a payment gateway exists). */
function h_admin_give_package(string $id): void
{
    require_admin();
    $pkg = q('SELECT * FROM packages WHERE id = ?', [(int)(body()['package_id'] ?? 0)])->fetch();
    if (!$pkg) fail('Package not found', 404);
    if (!q('SELECT id FROM app_users WHERE id = ?', [(int)$id])->fetch()) fail('User not found', 404);
    q('INSERT INTO user_packages (user_id, package_id, package_name, chat_seconds_left, call_seconds_left, amount_paid, payment_ref, expires_at)
       VALUES (?, ?, ?, ?, ?, 0, ?, DATE_ADD(NOW(), INTERVAL ? DAY))',
        [(int)$id, $pkg['id'], $pkg['name'], $pkg['chat_minutes'] * 60, $pkg['call_minutes'] * 60, 'admin', max(1, (int)$pkg['validity_days'])]);
    json_out(['ok' => true]);
}

function h_admin_consultations(): void
{
    require_admin();
    $where = [];
    $args = [];
    foreach (['type', 'status'] as $f) {
        if (!empty($_GET[$f])) {
            $where[] = "c.$f = ?";
            $args[] = $_GET[$f];
        }
    }
    foreach (['astrologer_id', 'user_id'] as $f) {
        if (!empty($_GET[$f])) {
            $where[] = "c.$f = ?";
            $args[] = (int)$_GET[$f];
        }
    }
    $limit = 30;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $sqlWhere = $where ? 'WHERE ' . implode(' AND ', $where) : '';
    $total = (int)q("SELECT COUNT(*) FROM consultations c $sqlWhere", $args)->fetchColumn();
    $rows = q("SELECT c.*, u.name AS user_name, u.phone AS user_phone, a.name AS astrologer_name
               FROM consultations c JOIN app_users u ON u.id = c.user_id JOIN astrologers a ON a.id = c.astrologer_id
               $sqlWhere ORDER BY c.id DESC LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();

    $stats = q("SELECT
        (SELECT COUNT(*) FROM app_users) AS users,
        (SELECT COUNT(*) FROM astrologers) AS astrologers,
        (SELECT COUNT(*) FROM astrologers WHERE is_online = 1 AND last_seen_at >= (NOW() - INTERVAL 90 SECOND)) AS online,
        (SELECT COUNT(*) FROM consultations WHERE status = 'active') AS live_now,
        (SELECT COUNT(*) FROM consultations WHERE DATE(created_at) = CURDATE()) AS today,
        (SELECT COALESCE(SUM(duration_seconds), 0) FROM consultations WHERE status = 'completed') AS total_seconds")->fetch();

    json_out([
        'items' => array_map(fn($c) => consultation_public($c) + [
            'user' => ['id' => (int)$c['user_id'], 'name' => $c['user_name'], 'phone' => $c['user_phone']],
            'astrologer' => ['id' => (int)$c['astrologer_id'], 'name' => $c['astrologer_name']],
            'conversation_id' => $c['conversation_id'] ? (int)$c['conversation_id'] : null,
            'ended_by' => $c['ended_by'],
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => (int)ceil($total / $limit),
        'stats' => array_map('intval', $stats),
    ]);
}

function h_admin_conversation_messages(string $id): void
{
    require_admin();
    $conv = q('SELECT c.*, u.name AS user_name, a.name AS astrologer_name FROM conversations c
               JOIN app_users u ON u.id = c.user_id JOIN astrologers a ON a.id = c.astrologer_id WHERE c.id = ?', [(int)$id])->fetch();
    if (!$conv) fail('Conversation not found', 404);
    $rows = q('SELECT id, sender_type, body, created_at FROM messages WHERE conversation_id = ? ORDER BY id DESC LIMIT 500', [(int)$id])->fetchAll();
    json_out([
        'user_name' => $conv['user_name'], 'astrologer_name' => $conv['astrologer_name'],
        'messages' => array_reverse(array_map(fn($m) => ['id' => (int)$m['id'], 'sender' => $m['sender_type'], 'body' => $m['body'], 'created_at' => iso($m['created_at'])], $rows)),
    ]);
}

function h_admin_packages(): void
{
    require_admin();
    $rows = q('SELECT p.*, (SELECT COUNT(*) FROM user_packages up WHERE up.package_id = p.id) AS sold FROM packages p ORDER BY p.sort_order, p.price')->fetchAll();
    json_out(['items' => array_map(fn($p) => [
        'id' => (int)$p['id'], 'name' => $p['name'], 'description' => $p['description'], 'price' => (float)$p['price'],
        'chat_minutes' => (int)$p['chat_minutes'], 'call_minutes' => (int)$p['call_minutes'], 'validity_days' => (int)$p['validity_days'],
        'is_active' => (bool)$p['is_active'], 'sort_order' => (int)$p['sort_order'], 'sold' => (int)$p['sold'],
    ], $rows)]);
}

function h_admin_save_package(?string $id = null): void
{
    require_admin();
    $b = body();
    $name = str_in($b, 'name', 120);
    if (!$name) fail('Package name is required');
    $data = [
        'name' => $name, 'description' => str_in($b, 'description', 500), 'price' => max(0, (float)($b['price'] ?? 0)),
        'chat_minutes' => max(0, (int)($b['chat_minutes'] ?? 0)), 'call_minutes' => max(0, (int)($b['call_minutes'] ?? 0)),
        'validity_days' => max(1, (int)($b['validity_days'] ?? 30)), 'is_active' => !empty($b['is_active']) ? 1 : 0,
        'sort_order' => (int)($b['sort_order'] ?? 0),
    ];
    if ($data['chat_minutes'] + $data['call_minutes'] === 0) fail('Add chat minutes or video minutes to the package');
    if ($id) {
        $sets = implode(', ', array_map(fn($c) => "$c = ?", array_keys($data)));
        q("UPDATE packages SET $sets WHERE id = ?", [...array_values($data), (int)$id]);
    } else {
        $cols = array_keys($data);
        q('INSERT INTO packages (' . implode(',', $cols) . ') VALUES (' . implode(',', array_fill(0, count($cols), '?')) . ')', array_values($data));
    }
    json_out(['ok' => true]);
}

function h_admin_update_package(string $id): void { h_admin_save_package($id); }

function h_admin_delete_package(string $id): void
{
    require_admin();
    q('DELETE FROM packages WHERE id = ?', [(int)$id]);
    json_out(['ok' => true]);
}

const APP_SETTING_KEYS = ['app_name', 'consult_free_mode', 'free_trial_minutes', 'chat_idle_minutes', 'max_call_minutes', 'app_support_phone'];

function h_admin_app_settings(): void
{
    require_admin();
    $s = all_settings();
    $out = [];
    foreach (APP_SETTING_KEYS as $k) $out[$k] = $s[$k] ?? '';
    $agora = cfg('agora') ?: [];
    $out['agora_configured'] = !empty($agora['app_id']);
    $out['agora_token_enabled'] = !empty($agora['app_certificate']);
    json_out($out);
}

function h_admin_save_app_settings(): void
{
    require_admin();
    $b = body();
    foreach (APP_SETTING_KEYS as $k) {
        if (!array_key_exists($k, $b)) continue;
        $v = trim((string)$b[$k]);
        if ($k === 'consult_free_mode') $v = ($v === '1' || $v === 'true') ? '1' : '0';
        if (in_array($k, ['free_trial_minutes', 'chat_idle_minutes', 'max_call_minutes'], true)) $v = (string)max(0, (int)$v);
        set_setting($k, mb_substr($v, 0, 200));
    }
    h_admin_app_settings();
}
