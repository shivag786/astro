<?php
declare(strict_types=1);

/*
 * Admin control & platform safety:
 * - rate limiting (OTP, logins, sign-ups, email codes, reports) and admin sign-in lockout
 * - OTP test mode (codes shown in the app only when explicitly turned on)
 * - admin audit log + admin sessions, IP allowlist and security checks
 * - what astrologers may see about a user (no phone / email / wallet)
 * - consent for marketing messages and analytics
 * - CMS: home sections & banners, consultation categories, legal pages, FAQs
 * - dashboard "needs attention" counters
 */

/* ================= rate limiting ================= */

/** Counts one hit in [$bucket]; fails with 429 once more than [$max] hits fall in [$seconds]. */
function rate_limit(string $bucket, int $max, int $seconds, string $message = 'Too many attempts. Please wait a few minutes and try again.'): void
{
    if (rate_hit($bucket, $seconds) > $max) fail($message, 429);
}

/** Adds a hit and returns the hits in the current window. */
function rate_hit(string $bucket, int $seconds): int
{
    $key = mb_substr($bucket, 0, 190);
    q('INSERT INTO rate_limits (bucket, hits, window_start) VALUES (?, 1, NOW())
       ON DUPLICATE KEY UPDATE hits = IF(window_start < NOW() - INTERVAL ? SECOND, 1, hits + 1),
                               window_start = IF(window_start < NOW() - INTERVAL ? SECOND, NOW(), window_start)', [$key, $seconds, $seconds]);
    if (random_int(1, 200) === 1) q('DELETE FROM rate_limits WHERE window_start < NOW() - INTERVAL 1 DAY');
    return (int)q('SELECT hits FROM rate_limits WHERE bucket = ?', [$key])->fetchColumn();
}

/** True when [$bucket] already has [$max] hits in the window (does not add one). */
function rate_blocked(string $bucket, int $max, int $seconds): bool
{
    $r = q('SELECT hits, window_start FROM rate_limits WHERE bucket = ?', [mb_substr($bucket, 0, 190)])->fetch();
    return $r && strtotime($r['window_start']) > time() - $seconds && (int)$r['hits'] >= $max;
}

function rate_clear(string $bucket): void
{
    q('DELETE FROM rate_limits WHERE bucket = ?', [mb_substr($bucket, 0, 190)]);
}

/** Login / OTP codes are returned to the app only in debug or when OTP test mode is on (Admin → Security). */
function otp_test_mode(): bool
{
    return (bool)cfg('debug') || app_setting('otp_test_mode', '0') === '1';
}

/* ================= admin audit log ================= */

const AUDIT_REDACT = '/pass|secret|token|key|otp|code_hash|private|credential|service_account/i';

function audit_details(array $body): ?string
{
    if (!$body) return null;
    $out = [];
    foreach ($body as $k => $v) {
        if (preg_match(AUDIT_REDACT, (string)$k)) { $out[$k] = '•••'; continue; }
        if (is_array($v)) $v = json_encode($v, JSON_UNESCAPED_UNICODE);
        $v = (string)$v;
        $out[$k] = mb_strlen($v) > 160 ? mb_substr($v, 0, 160) . '… (' . mb_strlen($v) . ' chars)' : $v;
    }
    return mb_substr(json_encode($out, JSON_UNESCAPED_UNICODE), 0, 4000);
}

/** "POST /admin/res/products/12" → ['Updated products #12', 'products', '12']. */
function audit_describe(string $method, string $path): array
{
    if (preg_match('#^/admin/res/(\w+)(?:/(\d+))?(/delete)?$#', $path, $m)) {
        $verb = $method === 'DELETE' || !empty($m[3]) ? 'Deleted' : (!empty($m[2]) ? 'Updated' : 'Created');
        return ["$verb " . str_replace('_', ' ', $m[1]) . (!empty($m[2]) ? " #{$m[2]}" : ''), $m[1], $m[2] ?? null];
    }
    $parts = explode('/', trim($path, '/'));
    $section = $parts[1] ?? 'admin';
    $id = null;
    foreach ($parts as $p) if (ctype_digit($p)) $id = $p;
    $rest = array_values(array_filter(array_slice($parts, 2), fn($p) => !ctype_digit($p)));
    $label = ucfirst(str_replace(['-', '_'], ' ', $section)) . ($rest ? ': ' . str_replace(['-', '_'], ' ', implode(' ', $rest)) : '') . ($id ? " #$id" : '');
    return [($method === 'DELETE' ? 'Deleted · ' : 'Changed · ') . $label, $section, $id];
}

function audit_write(?array $admin, string $action, string $method, string $path, ?string $section, ?string $target, int $status, ?string $details, ?string $name = null): void
{
    try {
        q('INSERT INTO admin_audit_log (admin_id, admin_name, action, method, path, section, target_id, status, details, ip, user_agent, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())', [
            $admin['id'] ?? null, $name ?? ($admin['name'] ?? null), mb_substr($action, 0, 160), $method, mb_substr($path, 0, 255), $section, $target, $status, $details,
            client_ip(), mb_substr((string)($_SERVER['HTTP_USER_AGENT'] ?? ''), 0, 255),
        ]);
    } catch (Throwable $e) {
        error_log('audit: ' . $e->getMessage());
    }
}

/** Router hook: logs every admin change (not reads) after it ran, with its outcome. */
function audit_admin_request(string $method, string $path): void
{
    if ($method === 'GET' || !str_starts_with($path, '/admin/') || $path === '/admin/login' || $path === '/admin/logout') return;
    $body = body();
    register_shutdown_function(function () use ($method, $path, $body) {
        $status = http_response_code() ?: 200;
        if ($status === 401) return; // not signed in: nothing happened
        $token = auth_token();
        $admin = $token === '' ? null : q('SELECT a.id, a.name FROM admin_tokens t JOIN admins a ON a.id = t.admin_id WHERE t.token_hash = ?', [hash('sha256', $token)])->fetch();
        if (!$admin) return;
        [$action, $section, $target] = audit_describe($method, $path);
        if ($status >= 400) $action = 'Failed: ' . $action;
        audit_write($admin, $action, $method, $path, $section, $target, $status, audit_details($body));
    });
}

/** Admin sign-in with lockout (5 failed tries per email or 20 per network in 15 minutes) and the audit trail. */
function admin_login_guard(string $email): void
{
    $ip = client_ip();
    if (rate_blocked('adminfail:' . strtolower($email), 5, 900) || rate_blocked('adminfail-ip:' . $ip, 20, 900)) {
        audit_write(null, 'Blocked sign-in (too many failed tries)', 'POST', '/admin/login', 'login', null, 429, null, $email);
        fail('Too many failed sign-ins. Please wait 15 minutes and try again.', 429);
    }
    admin_ip_guard();
}

function admin_login_failed(string $email): void
{
    rate_hit('adminfail:' . strtolower($email), 900);
    rate_hit('adminfail-ip:' . client_ip(), 900);
    audit_write(null, 'Failed sign-in', 'POST', '/admin/login', 'login', null, 401, null, $email);
}

function admin_login_ok(array $admin, string $token): void
{
    rate_clear('adminfail:' . strtolower((string)$admin['email']));
    q('UPDATE admin_tokens SET ip = ?, user_agent = ?, last_used_at = NOW() WHERE token_hash = ?',
        [client_ip(), mb_substr((string)($_SERVER['HTTP_USER_AGENT'] ?? ''), 0, 255), hash('sha256', $token)]);
    audit_write($admin, 'Signed in', 'POST', '/admin/login', 'login', null, 200, null);
}

/** Optional allowlist of IPs / prefixes the admin panel may be used from (Admin → Security). */
function admin_ip_guard(): void
{
    $list = array_filter(array_map('trim', preg_split('/[\s,]+/', app_setting('admin_ip_allowlist', ''))));
    if (!ip_in_list(client_ip(), $list)) fail('The admin panel cannot be used from this network.', 403);
}

/** Empty list = everyone. Entries: exact IP, "203.0.113." or "203.0.113.*" prefixes. */
function ip_in_list(string $ip, array $list): bool
{
    if (!$list) return true;
    foreach ($list as $allowed) {
        if ($ip === $allowed || (str_ends_with($allowed, '.') && str_starts_with($ip, $allowed)) || (str_ends_with($allowed, '*') && str_starts_with($ip, rtrim($allowed, '*')))) return true;
    }
    return false;
}

/** Called from require_admin(): IP allowlist + "last used" (every 5 minutes). */
function admin_session_touch(string $token): void
{
    admin_ip_guard();
    q('UPDATE admin_tokens SET last_used_at = NOW(), ip = ? WHERE token_hash = ? AND (last_used_at IS NULL OR last_used_at < NOW() - INTERVAL 5 MINUTE)', [client_ip(), hash('sha256', $token)]);
}

/* ================= admin: security & audit ================= */

function require_super_admin(): array
{
    $a = require_admin();
    if (!admin_is_super($a)) fail('Only the super admin can open security settings', 403);
    return $a;
}

/** GET /admin/security — sessions, failed sign-ins, settings and health checks. */
function h_admin_security(): void
{
    $me = require_super_admin();
    $current = hash('sha256', auth_token());
    $sessions = q('SELECT t.id, t.token_hash, t.ip, t.user_agent, t.last_used_at, t.created_at, t.expires_at, a.name, a.email, a.id AS admin_id
                   FROM admin_tokens t JOIN admins a ON a.id = t.admin_id WHERE t.expires_at > NOW() ORDER BY COALESCE(t.last_used_at, t.created_at) DESC LIMIT 100')->fetchAll();
    $s = all_settings();
    $lastCron = $s['notify_cron_last_run'] ?? '';
    $checks = [
        ['Debug mode is off on the live server', !cfg('debug'), 'Set \'debug\' => false in api/config.php: debug shows error details and login codes.'],
        ['Login codes are not shown in the app', !otp_test_mode(), 'Turn OTP test mode off once SMS / WhatsApp OTP is set up.'],
        ['SMS or WhatsApp OTP provider set up', (($s['sms_api_url'] ?? '') !== '') || (($s['whatsapp_token'] ?? '') !== '') || !empty((cfg('sms') ?: [])['url'] ?? ''), 'Admin → App Settings → Login methods (SMS URL) or Notifications → Settings (WhatsApp).'],
        ['Real payment gateway (not test mode)', ($s['payment_gateway'] ?? 'test') !== 'test', 'Admin → App Settings → Payments.'],
        ['Scheduler (cron) ran in the last hour', $lastCron !== '' && strtotime($lastCron) > time() - 3600, 'Reminders, renewals and campaigns need the cron job (Notifications → Settings).'],
        ['Site served over HTTPS', (($_SERVER['HTTPS'] ?? '') !== '' && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https'), 'Enable SSL in Hostinger (free Let\'s Encrypt).'],
    ];
    json_out([
        'sessions' => array_map(fn($t) => [
            'id' => (int)$t['id'], 'admin' => $t['name'], 'email' => $t['email'], 'admin_id' => (int)$t['admin_id'], 'ip' => $t['ip'], 'device' => $t['user_agent'],
            'last_used_at' => iso($t['last_used_at'] ?: $t['created_at']), 'created_at' => iso($t['created_at']), 'expires_at' => iso($t['expires_at']),
            'current' => hash_equals($t['token_hash'], $current),
        ], $sessions),
        'failed_logins' => array_map(fn($r) => ['email' => $r['admin_name'], 'ip' => $r['ip'], 'at' => iso($r['created_at']), 'action' => $r['action']],
            q("SELECT * FROM admin_audit_log WHERE section = 'login' AND status >= 400 AND created_at > NOW() - INTERVAL 7 DAY ORDER BY id DESC LIMIT 30")->fetchAll()),
        'settings' => ['otp_test_mode' => ($s['otp_test_mode'] ?? '0') === '1', 'admin_ip_allowlist' => $s['admin_ip_allowlist'] ?? ''],
        'debug' => (bool)cfg('debug'),
        'your_ip' => client_ip(),
        'checks' => array_map(fn($c) => ['label' => $c[0], 'ok' => (bool)$c[1], 'fix' => $c[2]], $checks),
    ]);
}

/** POST /admin/security/settings {otp_test_mode, admin_ip_allowlist} */
function h_admin_security_save(): void
{
    $me = require_super_admin();
    $b = body();
    if (array_key_exists('otp_test_mode', $b)) set_setting('otp_test_mode', in_array((string)$b['otp_test_mode'], ['1', 'true'], true) ? '1' : '0');
    if (array_key_exists('admin_ip_allowlist', $b)) {
        $list = array_values(array_unique(array_filter(array_map('trim', preg_split('/[\s,]+/', (string)$b['admin_ip_allowlist'])))));
        foreach ($list as $ip) if (!preg_match('/^[0-9a-fA-F:.*]+$/', $ip)) fail("\"$ip\" is not an IP address");
        // Never save a list that would shut out the admin saving it
        if (!ip_in_list(client_ip(), $list)) fail('Add your own IP (' . client_ip() . ') first, or you would lock yourself out.');
        set_setting('admin_ip_allowlist', implode(', ', $list));
    }
    h_admin_security();
}

/** POST /admin/security/sessions/{id}/revoke */
function h_admin_security_revoke(string $id): void
{
    require_super_admin();
    q('DELETE FROM admin_tokens WHERE id = ? AND token_hash <> ?', [(int)$id, hash('sha256', auth_token())]);
    h_admin_security();
}

/** POST /admin/security/logout-others — signs out every other admin session (including other admins). */
function h_admin_security_logout_others(): void
{
    require_super_admin();
    q('DELETE FROM admin_tokens WHERE token_hash <> ?', [hash('sha256', auth_token())]);
    h_admin_security();
}

/** GET /admin/audit?admin_id=&section=&q=&from=&to=&page= */
function h_admin_audit(): void
{
    require_super_admin();
    $where = [];
    $args = [];
    if (!empty($_GET['admin_id'])) { $where[] = 'admin_id = ?'; $args[] = (int)$_GET['admin_id']; }
    if (!empty($_GET['section'])) { $where[] = 'section = ?'; $args[] = $_GET['section']; }
    if (!empty($_GET['q'])) { $where[] = '(action LIKE ? OR details LIKE ? OR admin_name LIKE ? OR ip LIKE ?)'; $like = '%' . $_GET['q'] . '%'; array_push($args, $like, $like, $like, $like); }
    if (!empty($_GET['from'])) { $where[] = 'created_at >= ?'; $args[] = $_GET['from'] . ' 00:00:00'; }
    if (!empty($_GET['to'])) { $where[] = 'created_at <= ?'; $args[] = $_GET['to'] . ' 23:59:59'; }
    $w = $where ? 'WHERE ' . implode(' AND ', $where) : '';
    $limit = 50;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $total = (int)q("SELECT COUNT(*) FROM admin_audit_log $w", $args)->fetchColumn();
    $rows = q("SELECT * FROM admin_audit_log $w ORDER BY id DESC LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();
    json_out([
        'items' => array_map(fn($r) => [
            'id' => (int)$r['id'], 'admin_id' => $r['admin_id'] ? (int)$r['admin_id'] : null, 'admin' => $r['admin_name'], 'action' => $r['action'],
            'method' => $r['method'], 'path' => $r['path'], 'section' => $r['section'], 'target_id' => $r['target_id'], 'status' => (int)$r['status'],
            'details' => $r['details'] ? json_decode($r['details'], true) : null, 'ip' => $r['ip'], 'device' => $r['user_agent'], 'at' => iso($r['created_at']),
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => (int)ceil($total / $limit),
        'admins' => array_map(fn($a) => ['id' => (int)$a['id'], 'name' => $a['name']], q('SELECT id, name FROM admins ORDER BY name')->fetchAll()),
        'sections' => array_column(q('SELECT DISTINCT section FROM admin_audit_log WHERE section IS NOT NULL ORDER BY section')->fetchAll(), 'section'),
    ]);
}

/* ================= personal data ================= */

/** What an astrologer may see about a user: name, photo and birth details for the reading — never phone, email or wallet. */
function user_for_astrologer(array $u): array
{
    return [
        'id' => (int)$u['id'], 'name' => $u['name'], 'gender' => $u['gender'], 'photo' => $u['photo'] ?? null,
        'birth_date' => $u['birth_date'], 'birth_time' => $u['birth_time'] ? substr($u['birth_time'], 0, 5) : null, 'birth_place' => $u['birth_place'],
        'city' => $u['city'] ?? null, 'language' => $u['language'] ?? null,
        'is_premium' => (bool)($u['is_premium'] ?? 0) && (empty($u['premium_until']) || strtotime($u['premium_until']) > time()),
        'online' => $u['last_seen_at'] && strtotime($u['last_seen_at']) >= time() - ONLINE_WINDOW_SECONDS,
    ];
}

/* ================= consent ================= */

/** POST /app/consent {marketing: bool, analytics: bool} */
function h_app_consent(): void
{
    $me = app_auth('user');
    $b = body();
    $m = array_key_exists('marketing', $b) ? (!empty($b['marketing']) ? 1 : 0) : ($me['row']['consent_marketing'] ?? null);
    $a = array_key_exists('analytics', $b) ? (!empty($b['analytics']) ? 1 : 0) : ($me['row']['consent_analytics'] ?? null);
    q('UPDATE app_users SET consent_marketing = ?, consent_analytics = ?, consent_at = NOW() WHERE id = ?', [$m, $a, $me['id']]);
    if ($m !== null) {
        $prefs = notify_prefs('user', $me['id']);
        $prefs['promo_frequency'] = $m ? (($prefs['promo_frequency'] ?? 'off') === 'off' ? 'weekly' : $prefs['promo_frequency']) : 'off';
        notify_save_prefs('user', $me['id'], $prefs);
    }
    if ($a === 0) q('DELETE FROM feature_daily WHERE owner_id = ?', [$me['id']]); // forget usage analytics
    log_activity('user', $me['id'], 'consent', 'marketing=' . var_export($m, true) . ', analytics=' . var_export($a, true));
    json_out(['consent_marketing' => $m === null ? null : (bool)$m, 'consent_analytics' => $a === null ? null : (bool)$a]);
}

function analytics_allowed(?array $row): bool
{
    return !$row || !array_key_exists('consent_analytics', $row) || (string)$row['consent_analytics'] !== '0';
}

/* ================= CMS ================= */

const HOME_SECTIONS = [
    'banners' => ['Banners', 'Your Home Banners (falls back to the "Talk to Verified Astrologers" card)'],
    'services' => ['Quick services', 'Audio call, chat, appointment, kundli'],
    'free_banner' => ['Free chat banner', '"Talk to astrologer for FREE" (only while free mode or free trial minutes are on)'],
    'categories' => ['Consultation categories', 'Round icons: Love, Career, Health…'],
    'today' => ['Today', 'Panchang, daily check-in, quote and mantra of the day'],
    'top_astrologers' => ['Top Astrologers', 'Online and highly rated astrologers'],
    'live_astrologers' => ['Live Astrologers', 'Astrologers live now + short videos from Content → Live Videos (hidden when empty)'],
    'for_you' => ['For You', 'Personal recommendations (logged-in users)'],
    'horoscope' => ["Today's Horoscope", 'The 12 signs'],
    'store' => ['Astrovani Store', 'Store promotion card'],
    'services_grid' => ['Divine Services', 'Mandir, e-pooja, live darshan, donation, mantra, community'],
    'feedback' => ['Feedback', 'Box where users send feedback to the Astrovani team (Engagement → Feedback)'],
    'trust_badges' => ['Trust badges', 'Private & Confidential, Verified Astrologers, Secure Payments'],
];

/** Saved home layout merged with all known sections: [{key, title, visible, label, help}] in display order. */
function home_sections(): array
{
    $saved = json_decode(app_setting('home_sections', ''), true) ?: [];
    $out = [];
    foreach ($saved as $s) {
        $k = $s['key'] ?? '';
        if (!isset(HOME_SECTIONS[$k]) || isset($out[$k])) continue;
        $out[$k] = ['key' => $k, 'title' => trim((string)($s['title'] ?? '')) ?: HOME_SECTIONS[$k][0], 'visible' => ($s['visible'] ?? true) !== false];
    }
    // Sections added after the layout was saved go right after their default predecessor (not to the bottom).
    $prev = null;
    foreach (HOME_SECTIONS as $k => [$title]) {
        if (!isset($out[$k])) {
            $item = [$k => ['key' => $k, 'title' => $title, 'visible' => true]];
            $pos = $prev === null ? 0 : array_search($prev, array_keys($out), true) + 1;
            $out = array_slice($out, 0, $pos, true) + $item + array_slice($out, $pos, null, true);
        }
        $prev = $k;
    }
    return array_values($out);
}

/**
 * App features that can be hidden per place (Admin → App Content → Features & menu).
 * key => [label, help, places where it appears in the user app].
 */
const APP_FEATURES = [
    'horoscope' => ['Horoscope', 'Daily / weekly horoscope', ['menu']],
    'kundli' => ['Kundli & Reports', 'Free kundli and reports', ['home', 'menu', 'profile']],
    'appointment' => ['Book Appointment', 'Appointment booking with astrologers', ['home', 'menu']],
    'categories' => ['Consultation categories', 'Love, Career, Health… shortcuts', ['menu']],
    'store' => ['Astrovani Store', 'Store, orders and wishlist', ['menu', 'profile']],
    'offers' => ['Offers & Coupons', 'Offers page', ['menu']],
    'temples' => ['Mandir', 'Temples (Divine Services)', ['home', 'menu']],
    'epooja' => ['E-Pooja', 'Online pooja and pooja bookings', ['home', 'menu', 'profile']],
    'live' => ['Live Darshan & Satsang', 'Live streams of temples and astrologers', ['home', 'menu', 'profile']],
    'donation' => ['Donation', 'Donations to temples', ['home', 'menu', 'profile']],
    'mantra' => ['Mantra & Bhajan', 'Mantra and bhajan player', ['home', 'menu']],
    'community' => ['Community', 'Community posts', ['home', 'menu']],
    'panchang' => ['Panchang & Festivals', 'Tithi, muhurat, vrat reminders', ['profile']],
    'rewards' => ['Rewards & Coins', 'Streaks, badges, referral, promo codes', ['profile']],
    'family' => ['Family Profiles', 'Kundli and horoscope for family members', ['profile']],
    'interests' => ['My Interests', 'Personalisation', ['profile']],
    'for_you' => ['For You', 'Personal recommendations', ['profile']],
];

/**
 * Side-menu entries in display order: key => [label, feature it depends on (or null), part of the short menu by default].
 * The short menu keeps only the main entries so the drawer stays light.
 */
const MENU_ITEMS = [
    'home' => ['Home', null, true],
    'astrologers' => ['Talk to Astrologers', null, true],
    'chat' => ['Chat Consultation', null, false],
    'appointment' => ['Book Appointment', 'appointment', false],
    'horoscope' => ['Horoscope', 'horoscope', true],
    'kundli' => ['Kundli & Reports', 'kundli', true],
    'categories' => ['Consultation categories', 'categories', false],
    'divine' => ['Divine Services (Mandir, E-Pooja, Live…)', null, false],
    'store' => ['Astrovani Store', 'store', true],
    'offers' => ['Offers & Coupons', 'offers', false],
    'orders' => ['My Orders', 'store', false],
    'wallet' => ['My Wallet', null, true],
    'wishlist' => ['My Wishlist', 'store', false],
    'consultations' => ['My Consultations', null, true],
    'settings' => ['Settings', null, false],
    'help' => ['Help & Support', null, true],
    'about' => ['About Astrovani', null, false],
];

/** {feature: {home, menu, profile}} — true = shown. Unknown/unsaved = shown. */
function app_features(): array
{
    $saved = json_decode(app_setting('app_features', ''), true) ?: [];
    $out = [];
    foreach (APP_FEATURES as $k => [, , $places]) {
        foreach ($places as $p) $out[$k][$p] = ($saved[$k][$p] ?? true) !== false;
    }
    return $out;
}

/** ['style' => 'full'|'short', 'short' => [menu keys in the short menu]]. */
function app_menu(): array
{
    $saved = json_decode(app_setting('app_menu', ''), true) ?: [];
    $short = isset($saved['short']) && is_array($saved['short'])
        ? array_values(array_filter($saved['short'], fn($k) => isset(MENU_ITEMS[$k])))
        : array_keys(array_filter(MENU_ITEMS, fn($m) => $m[2]));
    return ['style' => ($saved['style'] ?? 'full') === 'short' ? 'short' : 'full', 'short' => $short];
}

/** Consultation categories from Admin → App Content (built-in list when the table is empty). */
function consult_categories(): array
{
    $rows = q('SELECT * FROM consult_categories WHERE is_active = 1 ORDER BY sort_order, id')->fetchAll();
    if (!$rows) return CONSULT_CATEGORIES;
    return tr_items(array_map(fn($c) => [
        'key' => strtolower(preg_replace('/[^a-z0-9]+/i', '_', explode(' ', $c['label'])[0])), 'label' => $c['label'], 'skill' => $c['skill'],
        'desc' => $c['subtitle'] ?? '', 'icon' => $c['icon'], 'color' => $c['color'],
    ], $rows), ['label', 'desc']);
}

/** Added to /app/dharm/config: home layout, categories, legal pages (titles only). */
function cms_config(): array
{
    $s = all_settings();
    $pages = [];
    foreach (PAGE_KEYS as $k => $t) if (trim((string)($s["page_$k"] ?? '')) !== '' || $k === 'faq') $pages[] = ['key' => $k, 'title' => $t];
    return [
        'home_sections' => home_sections(),
        'consult_categories' => consult_categories(),
        'legal_pages' => $pages,
        'features' => app_features(),
        'menu' => app_menu(),
        'config_version' => substr(md5(($s['home_sections'] ?? '') . '|' . ($s['app_theme'] ?? '') . '|' . ($s['app_features'] ?? '') . '|' . ($s['app_menu'] ?? '') . '|' . count($pages)), 0, 8),
    ];
}

/** GET /app/pages — legal pages with their last update. */
function h_app_pages(): void
{
    app_viewer();
    $s = all_settings();
    $out = [];
    foreach (PAGE_KEYS as $k => $t) {
        if ($k === 'faq') continue;
        $body = trim((string)($s["page_$k"] ?? ''));
        if ($body !== '') $out[] = ['key' => $k, 'title' => $t, 'updated_at' => iso($s["page_{$k}_updated"] ?? null)];
    }
    json_out(['items' => $out]);
}

/** GET /app/faqs?q= — grouped FAQs (plus the old FAQ page text, if any). */
function h_app_faqs(): void
{
    app_viewer();
    $where = 'is_active = 1';
    $args = [];
    if (!empty($_GET['q'])) { $where .= ' AND (question LIKE ? OR answer LIKE ?)'; $like = '%' . $_GET['q'] . '%'; $args = [$like, $like]; }
    $rows = tr_items(q("SELECT id, category, question, answer FROM faqs WHERE $where ORDER BY sort_order, id", $args)->fetchAll(), ['category', 'question', 'answer']);
    $groups = [];
    foreach ($rows as $r) $groups[$r['category']][] = ['id' => (int)$r['id'], 'question' => $r['question'], 'answer' => $r['answer']];
    json_out([
        'groups' => array_map(fn($k, $v) => ['category' => $k, 'items' => $v], array_keys($groups), $groups),
        'page' => app_setting('page_faq', ''),
        'support_phone' => app_setting('app_support_phone', '') ?: app_setting('contact_phone', ''),
    ]);
}

/** GET/POST /admin/cms — home layout + legal pages. */
function h_admin_cms(): void
{
    require_admin();
    $s = all_settings();
    $pages = [];
    foreach (PAGE_KEYS as $k => $t) $pages[] = ['key' => $k, 'title' => $t, 'body' => $s["page_$k"] ?? '', 'updated_at' => iso($s["page_{$k}_updated"] ?? null)];
    $sections = array_map(fn($x) => $x + ['label' => HOME_SECTIONS[$x['key']][0], 'help' => HOME_SECTIONS[$x['key']][1]], home_sections());
    json_out([
        'home_sections' => $sections,
        'features' => array_map(fn($k, $f) => ['key' => $k, 'label' => $f[0], 'help' => $f[1], 'places' => $f[2], 'shown' => app_features()[$k]], array_keys(APP_FEATURES), APP_FEATURES),
        'menu' => app_menu() + ['items' => array_map(fn($k, $m) => ['key' => $k, 'label' => $m[0], 'feature' => $m[1]], array_keys(MENU_ITEMS), MENU_ITEMS)],
        'pages' => $pages,
        'counts' => [
            'banners' => (int)q('SELECT COUNT(*) FROM banners WHERE is_active = 1')->fetchColumn(),
            'faqs' => (int)q('SELECT COUNT(*) FROM faqs WHERE is_active = 1')->fetchColumn(),
            'categories' => (int)q('SELECT COUNT(*) FROM consult_categories WHERE is_active = 1')->fetchColumn(),
            'product_categories' => (int)q('SELECT COUNT(*) FROM product_categories')->fetchColumn(),
            'offers' => (int)q('SELECT COUNT(*) FROM coupons WHERE is_active = 1')->fetchColumn(),
            'announcements' => (int)q('SELECT COUNT(*) FROM announcements')->fetchColumn(),
        ],
    ]);
}

function h_admin_cms_save(): void
{
    require_admin();
    $b = body();
    if (isset($b['home_sections']) && is_array($b['home_sections'])) {
        $list = [];
        foreach ($b['home_sections'] as $x) {
            $k = (string)($x['key'] ?? '');
            if (!isset(HOME_SECTIONS[$k])) continue;
            $title = mb_substr(trim((string)($x['title'] ?? '')), 0, 60);
            $list[] = ['key' => $k, 'title' => $title === HOME_SECTIONS[$k][0] ? '' : $title, 'visible' => !empty($x['visible'])];
        }
        set_setting('home_sections', json_encode($list, JSON_UNESCAPED_UNICODE));
    }
    if (isset($b['features']) && is_array($b['features'])) {
        $map = [];
        foreach (APP_FEATURES as $k => [, , $places]) {
            foreach ($places as $p) $map[$k][$p] = !isset($b['features'][$k][$p]) || !empty($b['features'][$k][$p]);
        }
        set_setting('app_features', json_encode($map));
    }
    if (isset($b['menu']) && is_array($b['menu'])) {
        $short = array_values(array_unique(array_filter((array)($b['menu']['short'] ?? []), fn($k) => is_string($k) && isset(MENU_ITEMS[$k]))));
        set_setting('app_menu', json_encode(['style' => ($b['menu']['style'] ?? '') === 'short' ? 'short' : 'full', 'short' => $short]));
    }
    if (isset($b['pages']) && is_array($b['pages'])) {
        foreach ($b['pages'] as $k => $body) {
            if (!isset(PAGE_KEYS[$k])) continue;
            $body = mb_substr(trim((string)$body), 0, 60000);
            if ($body !== app_setting("page_$k", '')) {
                set_setting("page_$k", $body);
                set_setting("page_{$k}_updated", date('Y-m-d H:i:s'));
            }
        }
    }
    h_admin_cms();
}

/* ================= dashboard: needs attention ================= */

/** GET /admin/dashboard/attention — work waiting for the team, with links (only sections this admin may open). */
function h_admin_attention(): void
{
    $admin = require_admin();
    $items = [
        ['astrologers', 'Astrologers waiting for approval', "SELECT COUNT(*) FROM astrologers WHERE approval_status = 'pending'", '/admin/astrologers', 'astrologers'],
        ['payments', 'Payments to verify (UPI)', "SELECT COUNT(*) FROM payments WHERE status = 'submitted'", '/admin/r/payments?f_status=submitted', 'res:payments'],
        ['donations', 'Donations to verify', "SELECT COUNT(*) FROM donations WHERE payment_status = 'submitted'", '/admin/r/donations?f_payment_status=submitted', 'res:donations'],
        ['poojas', 'Poojas in the next 2 days', "SELECT COUNT(*) FROM pooja_bookings WHERE status = 'confirmed' AND booking_date BETWEEN CURDATE() AND CURDATE() + INTERVAL 2 DAY", '/admin/r/pooja_bookings?f_status=confirmed', 'res:pooja_bookings'],
        ['orders', 'Orders to ship', "SELECT COUNT(*) FROM orders WHERE status IN ('placed','confirmed','processing')", '/admin/r/orders', 'res:orders'],
        ['refunds', 'Refund requests', "SELECT COUNT(*) FROM refunds WHERE status IN ('requested','under_review')", '/admin/r/refunds', 'res:refunds'],
        ['withdrawals', 'Astrologer payout requests', "SELECT COUNT(*) FROM withdrawals WHERE status = 'requested'", '/admin/r/withdrawals?f_status=requested', 'res:withdrawals'],
        ['reports', 'Open reports', "SELECT COUNT(*) FROM reports WHERE status IN ('open','reviewing')", '/admin/reports', 'reports'],
        ['posts', 'Community posts to approve', "SELECT COUNT(*) FROM community_posts WHERE status = 'pending' AND is_active = 1", '/admin/r/community_posts?f_status=pending', 'res:community_posts'],
        ['tickets', 'Open support tickets', "SELECT COUNT(*) FROM support_tickets WHERE status IN ('open','in_progress')", '/admin/r/support_tickets', 'res:support_tickets'],
        ['stock', 'Products low on stock (under 5)', 'SELECT COUNT(*) FROM products WHERE is_active = 1 AND stock < 5', '/admin/r/products', 'res:products'],
    ];
    $out = [];
    foreach ($items as [$key, $label, $sql, $link, $module]) {
        if (!admin_can($admin, $module)) continue;
        try { $n = (int)q($sql)->fetchColumn(); } catch (Throwable $e) { continue; }
        if ($n > 0) $out[] = ['key' => $key, 'label' => $label, 'count' => $n, 'link' => $link];
    }
    json_out(['items' => $out]);
}

/** Admin resources: FAQs + consultation categories. */
function cms_resources(): array
{
    $icons = ['favorite_border' => 'Heart', 'work_outline' => 'Briefcase', 'spa_outlined' => 'Wellness', 'diversity_1_outlined' => 'Family', 'savings_outlined' => 'Savings',
        'child_care_outlined' => 'Child', 'school_outlined' => 'Education', 'home_work_outlined' => 'Property', 'gavel_outlined' => 'Legal', 'self_improvement' => 'Meditation',
        'brightness_7_outlined' => 'Sun / Kundli', 'pin_outlined' => 'Numbers', 'architecture_outlined' => 'Vastu', 'local_fire_department_outlined' => 'Fire / Pooja',
        'star' => 'Star', 'auto_awesome' => 'Sparkles', 'psychology_outlined' => 'Mind', 'flight_outlined' => 'Travel / Foreign', 'business_center_outlined' => 'Business',
        'pets_outlined' => 'Pets', 'diamond_outlined' => 'Gemstone', 'nightlight_outlined' => 'Moon', 'style_outlined' => 'Tarot cards', 'back_hand_outlined' => 'Palmistry'];
    return [
        'faqs' => [
            'label' => 'FAQs', 'singular' => 'FAQ', 'icon' => 'help-circle', 'group' => 'App Content',
            'table' => 'faqs', 'order' => 'sort_order, id', 'search' => ['question', 'answer'],
            'list' => ['category', 'question', 'is_active', 'sort_order'], 'toggles' => ['is_active'], 'filters' => ['category'],
            'help' => 'Shown in the app under Help & Support → FAQs, grouped by category, with search.',
            'fields' => [
                ['name' => 'category', 'label' => 'Category', 'type' => 'text', 'required' => true, 'default' => 'General', 'placeholder' => 'Consultations / Wallet & payments / Account & privacy'],
                ['name' => 'question', 'label' => 'Question', 'type' => 'text', 'required' => true],
                ['name' => 'answer', 'label' => 'Answer', 'type' => 'textarea', 'required' => true],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'consult_categories' => [
            'label' => 'Consultation Categories', 'singular' => 'Category', 'icon' => 'layout-grid', 'group' => 'App Content',
            'table' => 'consult_categories', 'order' => 'sort_order, id', 'search' => ['label', 'skill'],
            'list' => ['label', 'skill', 'icon', 'color', 'is_active', 'sort_order'], 'toggles' => ['is_active'], 'filters' => [],
            'help' => 'Categories on the home screen, the Astrologers filter and All Categories. "Skill" must match an astrologer skill so the right astrologers are listed. The first 6 show on the home screen.',
            'fields' => [
                ['name' => 'label', 'label' => 'Name', 'type' => 'text', 'required' => true],
                ['name' => 'skill', 'label' => 'Astrologer skill it lists', 'type' => 'select', 'required' => true, 'options' => array_combine(ASTRO_SKILLS, ASTRO_SKILLS)],
                ['name' => 'subtitle', 'label' => 'Short description', 'type' => 'text'],
                ['name' => 'icon', 'label' => 'Icon', 'type' => 'select', 'default' => 'star', 'options' => $icons],
                ['name' => 'color', 'label' => 'Colour (#RRGGBB)', 'type' => 'text', 'default' => '#F97316'],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
    ];
}
