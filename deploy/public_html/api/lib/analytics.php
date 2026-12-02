<?php
declare(strict_types=1);

/* =====================================================================================
   Analytics: activity & feature tracking, notification opens / clicks, and the admin
   analytics endpoints (overview, engagement, consultations, revenue, notifications, funnels).
   ===================================================================================== */

const AN_FEATURES = [
    'astrology' => 'Astrologers & consultations', 'horoscope' => 'Horoscope', 'kundli' => 'Kundli & For You', 'mantra' => 'Mantra, chalisa & aarti',
    'bhajan' => 'Bhajan', 'epooja' => 'E-Pooja', 'temples' => 'Temples', 'live' => 'Live darshan & satsang', 'community' => 'Community',
    'shop' => 'Shop', 'donation' => 'Donations', 'wallet' => 'Wallet & recharge', 'premium' => 'Premium', 'engagement' => 'Daily check-in & rewards',
];

/* ---------------- tracking ---------------- */

/** Marks the person as active today (once per request; called from app_auth). */
function track_active(string $type, int $id): void
{
    static $done = [];
    if (isset($done["$type:$id"])) return;
    $done["$type:$id"] = true;
    try {
        q('INSERT IGNORE INTO daily_active (day, owner_type, owner_id) VALUES (CURDATE(), ?, ?)', [$type, $id]);
    } catch (Throwable $e) {
        error_log('track_active: ' . $e->getMessage());
    }
}

/** Which feature an app request belongs to (null = not counted, e.g. polling). */
function an_feature_for(string $method, string $path): ?string
{
    if (preg_match('#/(poll|messages|calls/\d+$)#', $path) && $method === 'GET') return null; // polling
    if (preg_match('#^/app/media/(\d+)/play#', $path, $m)) {
        $cat = (string)q('SELECT category FROM media_tracks WHERE id = ?', [(int)$m[1]])->fetchColumn();
        return $cat === 'bhajan' ? 'bhajan' : 'mantra';
    }
    if (str_starts_with($path, '/app/media')) return ($_GET['category'] ?? '') === 'bhajan' ? 'bhajan' : 'mantra';
    $map = [
        '#^/app/(astrologers|conversations|consultations|appointments|calls)#' => 'astrology',
        '#^/app/horoscope#' => 'horoscope',
        '#^/app/(kundli|recommendations|places)#' => 'kundli',
        '#^/app/(poojas|bookings)#' => 'epooja',
        '#^/app/temples#' => 'temples',
        '#^/app/live#' => 'live',
        '#^/app/(communit|feed|posts|comments)#' => 'community',
        '#^/app/premium#' => 'premium',
        '#^/app/(today|checkin|rewards|calendar|panchang)#' => 'engagement',
        '#^/app/(store|products|cart|wishlist|orders|coupons|addresses)#' => 'shop',
        '#^/app/(donations|seva)#' => 'donation',
        '#^/app/(wallet|recharge|offers|payments)#' => 'wallet',
    ];
    foreach ($map as $re => $f) {
        if (preg_match($re, $path)) return $f;
    }
    return null;
}

/** Router hook: counts the feature after the response, for users and guests (astrologers are not counted). */
function track_feature_request(string $method, string $path): void
{
    if (!str_starts_with($path, '/app/') || str_starts_with($path, '/app/pandit')) return;
    register_shutdown_function(function () use ($method, $path) {
        try {
            if (http_response_code() >= 400) return;
            $feature = an_feature_for($method, $path);
            if (!$feature) return;
            $me = $GLOBALS['__app_me'] ?? null;
            if ($me && $me['role'] !== 'user') return;
            if ($me && !analytics_allowed($me['row'])) return; // the person said no to analytics
            q('INSERT INTO feature_daily (day, feature, owner_id, hits) VALUES (CURDATE(), ?, ?, 1) ON DUPLICATE KEY UPDATE hits = hits + 1',
                [$feature, $me ? (int)$me['id'] : 0]);
        } catch (Throwable $e) {
            error_log('track_feature: ' . $e->getMessage());
        }
    });
}

/* ---------------- notification opens & clicks ---------------- */

function an_sig(int $id): string
{
    $secret = app_setting('notify_secret', '');
    if ($secret === '') {
        $secret = bin2hex(random_bytes(16));
        set_setting('notify_secret', $secret);
    }
    return substr(hash_hmac('sha256', (string)$id, $secret), 0, 16);
}

function an_open_pixel_url(int $logId): string
{
    return notify_base_url() . "/n/o/$logId?k=" . an_sig($logId);
}

function an_click_url(int $logId): string
{
    return notify_base_url() . "/n/c/$logId?k=" . an_sig($logId);
}

/** GET /n/o/{id}: email opened (1×1 gif). */
function h_track_open(string $id): void
{
    if (hash_equals(an_sig((int)$id), (string)($_GET['k'] ?? ''))) {
        q('UPDATE notification_log SET opened_at = COALESCE(opened_at, NOW()) WHERE id = ?', [(int)$id]);
    }
    header('Content-Type: image/gif');
    header('Cache-Control: no-store');
    echo base64_decode('R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7');
    exit;
}

/** GET /n/c/{id}: email button clicked → records it and opens the campaign link. */
function h_track_click(string $id): void
{
    $row = q('SELECT payload FROM notification_log WHERE id = ?', [(int)$id])->fetch();
    $url = $row ? (json_decode((string)$row['payload'], true)['link'] ?? '') : '';
    if ($row && hash_equals(an_sig((int)$id), (string)($_GET['k'] ?? ''))) {
        q('UPDATE notification_log SET opened_at = COALESCE(opened_at, NOW()), clicked_at = COALESCE(clicked_at, NOW()) WHERE id = ?', [(int)$id]);
    }
    header('Location: ' . (preg_match('#^https?://#', $url) ? $url : notify_base_url()), true, 302);
    exit;
}

/** POST /app/push/opened {log_id}: the person tapped a push notification (open + click). */
function h_push_opened(): void
{
    $me = app_auth();
    q('UPDATE notification_log SET opened_at = COALESCE(opened_at, NOW()), clicked_at = COALESCE(clicked_at, NOW())
       WHERE id = ? AND owner_type = ? AND owner_id = ?', [(int)(body()['log_id'] ?? 0), $me['role'], $me['id']]);
    json_out(['ok' => true]);
}

/** GET/POST /webhooks/whatsapp: Meta verification + delivery / read / failed statuses. */
function h_whatsapp_webhook(): void
{
    $token = app_setting('whatsapp_webhook_token', '');
    if ($_SERVER['REQUEST_METHOD'] === 'GET') {
        if ($token !== '' && ($_GET['hub_mode'] ?? '') === 'subscribe' && hash_equals($token, (string)($_GET['hub_verify_token'] ?? ''))) {
            header('Content-Type: text/plain');
            echo (string)($_GET['hub_challenge'] ?? '');
            exit;
        }
        fail('Verification failed', 403);
    }
    $data = json_decode((string)file_get_contents('php://input'), true) ?: [];
    foreach ($data['entry'] ?? [] as $entry) {
        foreach ($entry['changes'] ?? [] as $change) {
            foreach ($change['value']['statuses'] ?? [] as $st) {
                $wamid = (string)($st['id'] ?? '');
                if ($wamid === '') continue;
                match ($st['status'] ?? '') {
                    'read' => q('UPDATE notification_log SET opened_at = COALESCE(opened_at, NOW()) WHERE provider_id = ?', [$wamid]),
                    'failed' => q("UPDATE notification_log SET status = 'failed', error = ? WHERE provider_id = ?", [mb_substr('WhatsApp: ' . ($st['errors'][0]['title'] ?? 'failed'), 0, 255), $wamid]),
                    default => null,
                };
            }
        }
    }
    json_out(['ok' => true]);
}

/* ---------------- admin: shared helpers ---------------- */

/** Date range + grouping from the query string (default: last 30 days by day). */
function an_params(): array
{
    $to = preg_match('/^\d{4}-\d{2}-\d{2}$/', (string)($_GET['to'] ?? '')) ? $_GET['to'] : date('Y-m-d');
    $from = preg_match('/^\d{4}-\d{2}-\d{2}$/', (string)($_GET['from'] ?? '')) ? $_GET['from'] : date('Y-m-d', strtotime("$to -29 day"));
    if ($from > $to) [$from, $to] = [$to, $from];
    $days = (int)round((strtotime($to) - strtotime($from)) / 86400) + 1;
    if ($days > 731) fail('Choose a range of up to 2 years');
    $group = in_array($_GET['group'] ?? '', ['day', 'week', 'month'], true) ? $_GET['group'] : ($days > 120 ? 'month' : ($days > 45 ? 'week' : 'day'));
    $buckets = [];
    for ($t = strtotime($from); $t <= strtotime($to); $t += 86400) $buckets[an_bucket_of(date('Y-m-d', $t), $group)] = true;
    $prevTo = date('Y-m-d', strtotime("$from -1 day"));
    $prevFrom = date('Y-m-d', strtotime("$prevTo -" . ($days - 1) . ' day'));
    return ['from' => $from, 'to' => $to, 'days' => $days, 'group' => $group, 'buckets' => array_keys($buckets),
        'range' => [$from . ' 00:00:00', $to . ' 23:59:59'], 'prev' => [$prevFrom . ' 00:00:00', $prevTo . ' 23:59:59']];
}

function an_bucket_of(string $date, string $group): string
{
    $t = strtotime($date);
    return match ($group) {
        'week' => date('Y-m-d', strtotime('monday this week', $t)),
        'month' => date('Y-m-01', $t),
        default => date('Y-m-d', $t),
    };
}

/** SQL expression for the bucket of a date column. */
function an_bucket_sql(string $col, string $group): string
{
    return match ($group) {
        'week' => "DATE_SUB(DATE($col), INTERVAL WEEKDAY($col) DAY)",
        'month' => "DATE_FORMAT($col, '%Y-%m-01')",
        default => "DATE($col)",
    };
}

/**
 * Runs a grouped query (it must select `b` = bucket and the given value columns) and returns
 * one row per bucket with zeros where there was no data.
 */
function an_series(array $p, string $sql, array $args, array $cols): array
{
    $rows = [];
    foreach (q($sql, $args)->fetchAll() as $r) $rows[(string)$r['b']] = $r;
    return array_map(function ($b) use ($rows, $cols) {
        $out = ['bucket' => $b];
        foreach ($cols as $c) $out[$c] = round((float)($rows[$b][$c] ?? 0), 2);
        return $out;
    }, $p['buckets']);
}

function an_growth(float $now, float $before): ?float
{
    return $before > 0 ? round(($now - $before) / $before * 100, 1) : ($now > 0 ? null : 0.0);
}

function an_val(string $sql, array $args = []): float
{
    return (float)q($sql, $args)->fetchColumn();
}

/* ---------------- admin: overview (users, activity, retention) ---------------- */

function h_admin_an_overview(): void
{
    require_admin();
    $p = an_params();
    [$a, $b] = $p['range'];
    [$pa, $pb] = $p['prev'];
    $g = $p['group'];

    $realtime = [
        'users_online' => (int)an_val('SELECT COUNT(*) FROM app_users WHERE last_seen_at >= DATE_SUB(NOW(), INTERVAL 5 MINUTE)'),
        'astrologers_online' => (int)an_val('SELECT COUNT(*) FROM astrologers WHERE is_online = 1 AND last_seen_at >= DATE_SUB(NOW(), INTERVAL 90 SECOND)'),
        'calls_now' => (int)an_val("SELECT COUNT(*) FROM consultations WHERE type IN ('audio','video') AND status = 'active'"),
        'chats_now' => (int)an_val("SELECT COUNT(*) FROM consultations WHERE type = 'chat' AND status = 'active'"),
        'live_now' => (int)an_val("SELECT COUNT(*) FROM live_sessions WHERE status = 'live'"),
        'live_viewers' => (int)an_val('SELECT COUNT(*) FROM live_presence WHERE last_seen >= DATE_SUB(NOW(), INTERVAL 60 SECOND)'),
        'active_today' => (int)an_val("SELECT COUNT(*) FROM daily_active WHERE day = CURDATE() AND owner_type = 'user'"),
        'signups_today' => (int)an_val('SELECT COUNT(*) FROM app_users WHERE created_at >= CURDATE()'),
        'at' => iso(date('Y-m-d H:i:s')),
    ];

    $newNow = an_val('SELECT COUNT(*) FROM app_users WHERE created_at BETWEEN ? AND ?', [$a, $b]);
    $newPrev = an_val('SELECT COUNT(*) FROM app_users WHERE created_at BETWEEN ? AND ?', [$pa, $pb]);
    $actNow = an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'user' AND day BETWEEN ? AND ?", [$p['from'], $p['to']]);
    $actPrev = an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'user' AND day BETWEEN DATE(?) AND DATE(?)", [$pa, $pb]);
    $to = $p['to'];
    $dau = an_val("SELECT COUNT(*) FROM daily_active WHERE owner_type = 'user' AND day = ?", [$to]);
    $wau = an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'user' AND day BETWEEN DATE_SUB(?, INTERVAL 6 DAY) AND ?", [$to, $to]);
    $mau = an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'user' AND day BETWEEN DATE_SUB(?, INTERVAL 29 DAY) AND ?", [$to, $to]);

    // Day-1 / day-7 / day-30 retention of people who joined in the range (only those old enough to measure).
    $ret = [];
    foreach ([1, 7, 30] as $n) {
        $cohort = an_val("SELECT COUNT(*) FROM app_users WHERE created_at BETWEEN ? AND ? AND created_at < DATE_SUB(CURDATE(), INTERVAL ? DAY)", [$a, $b, $n - 1]);
        $back = an_val("SELECT COUNT(DISTINCT u.id) FROM app_users u JOIN daily_active d ON d.owner_type = 'user' AND d.owner_id = u.id
                        AND d.day = DATE_ADD(DATE(u.created_at), INTERVAL ? DAY)
                        WHERE u.created_at BETWEEN ? AND ? AND u.created_at < DATE_SUB(CURDATE(), INTERVAL ? DAY)", [$n, $a, $b, $n - 1]);
        $ret["d$n"] = ['rate' => $cohort > 0 ? round($back / $cohort * 100, 1) : null, 'cohort' => (int)$cohort];
    }

    $series = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $g) . " b, COUNT(*) new_users FROM app_users WHERE created_at BETWEEN ? AND ? GROUP BY b", [$a, $b], ['new_users']);
    $active = an_series($p, 'SELECT ' . an_bucket_sql('day', $g) . " b, COUNT(DISTINCT owner_id) active_users FROM daily_active WHERE owner_type = 'user' AND day BETWEEN ? AND ? GROUP BY b",
        [$p['from'], $p['to']], ['active_users']);
    foreach ($series as $i => $row) $series[$i]['active_users'] = $active[$i]['active_users'];

    // DAU / WAU / MAU per day (rolling windows), last 90 days of the range at most.
    $start = max(strtotime($p['from']), strtotime($p['to'] . ' -89 day'));
    $since = date('Y-m-d', $start - 29 * 86400);
    $byDay = [];
    foreach (q("SELECT day, owner_id FROM daily_active WHERE owner_type = 'user' AND day BETWEEN ? AND ?", [$since, $p['to']])->fetchAll() as $r) $byDay[$r['day']][(int)$r['owner_id']] = true;
    $rolling = [];
    for ($t = $start; $t <= strtotime($p['to']); $t += 86400) {
        $d = date('Y-m-d', $t);
        $w = [];
        $m = [];
        for ($i = 0; $i < 30; $i++) {
            $day = date('Y-m-d', $t - $i * 86400);
            if (!isset($byDay[$day])) continue;
            $m += $byDay[$day];
            if ($i < 7) $w += $byDay[$day];
        }
        $rolling[] = ['bucket' => $d, 'dau' => count($byDay[$d] ?? []), 'wau' => count($w), 'mau' => count($m)];
    }

    json_out([
        'params' => array_diff_key($p, ['buckets' => 1, 'range' => 1, 'prev' => 1]),
        'realtime' => $realtime,
        'kpis' => [
            'total_users' => (int)an_val('SELECT COUNT(*) FROM app_users'),
            'total_astrologers' => (int)an_val("SELECT COUNT(*) FROM astrologers WHERE approval_status = 'approved'"),
            'new_users' => ['value' => (int)$newNow, 'growth' => an_growth($newNow, $newPrev)],
            'active_users' => ['value' => (int)$actNow, 'growth' => an_growth($actNow, $actPrev)],
            'dau' => (int)$dau, 'wau' => (int)$wau, 'mau' => (int)$mau,
            'stickiness' => $mau > 0 ? round($dau / $mau * 100, 1) : null,
            'retention' => $ret,
            'active_astrologers' => (int)an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'astrologer' AND day BETWEEN ? AND ?", [$p['from'], $p['to']]),
        ],
        'series' => $series,
        'rolling' => $rolling,
    ]);
}

/* ---------------- admin: feature engagement ---------------- */

function h_admin_an_engagement(): void
{
    require_admin();
    $p = an_params();
    $active = max(1, an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'user' AND day BETWEEN ? AND ?", [$p['from'], $p['to']]));
    $rows = q("SELECT feature, COUNT(DISTINCT CASE WHEN owner_id > 0 THEN owner_id END) users, SUM(hits) hits, SUM(CASE WHEN owner_id = 0 THEN hits ELSE 0 END) guest_hits,
               COUNT(DISTINCT CASE WHEN owner_id > 0 THEN CONCAT(day, ':', owner_id) END) user_days
               FROM feature_daily WHERE day BETWEEN ? AND ? GROUP BY feature", [$p['from'], $p['to']])->fetchAll();
    $by = array_column($rows, null, 'feature');
    $features = [];
    foreach (AN_FEATURES as $k => $label) {
        $r = $by[$k] ?? ['users' => 0, 'hits' => 0, 'guest_hits' => 0, 'user_days' => 0];
        $features[] = ['key' => $k, 'label' => $label, 'users' => (int)$r['users'], 'hits' => (int)$r['hits'], 'guest_hits' => (int)$r['guest_hits'],
            'share' => round((int)$r['users'] / $active * 100, 1), 'days_per_user' => (int)$r['users'] ? round((int)$r['user_days'] / (int)$r['users'], 1) : 0];
    }
    usort($features, fn($x, $y) => $y['users'] <=> $x['users'] ?: $y['hits'] <=> $x['hits']);
    $series = an_series($p, 'SELECT ' . an_bucket_sql('day', $p['group']) . ' b, ' .
        implode(', ', array_map(fn($k) => "COUNT(DISTINCT CASE WHEN feature = '$k' AND owner_id > 0 THEN owner_id END) `$k`", array_keys(AN_FEATURES))) .
        ' FROM feature_daily WHERE day BETWEEN ? AND ? GROUP BY b', [$p['from'], $p['to']], array_keys(AN_FEATURES));
    $content = [
        'mantra_plays' => (int)an_val("SELECT COALESCE(SUM(plays),0) FROM media_tracks WHERE category <> 'bhajan'"),
        'bhajan_plays' => (int)an_val("SELECT COALESCE(SUM(plays),0) FROM media_tracks WHERE category = 'bhajan'"),
        'top_tracks' => q('SELECT title, category, plays FROM media_tracks ORDER BY plays DESC LIMIT 8')->fetchAll(),
        'community_posts' => (int)an_val('SELECT COUNT(*) FROM community_posts WHERE created_at BETWEEN ? AND ?', $p['range']),
        'community_joins' => (int)an_val('SELECT COUNT(*) FROM community_members WHERE created_at BETWEEN ? AND ?', $p['range']),
        'kundlis' => (int)an_val('SELECT COUNT(*) FROM kundlis WHERE created_at BETWEEN ? AND ?', $p['range']),
    ];
    json_out(['active_users' => (int)$active, 'features' => $features, 'labels' => AN_FEATURES, 'series' => $series, 'content' => $content]);
}

/* ---------------- admin: chats, calls, live, bookings ---------------- */

function h_admin_an_consultations(): void
{
    require_admin();
    $p = an_params();
    [$a, $b] = $p['range'];
    $types = [];
    foreach (q("SELECT type, COUNT(*) total, SUM(status = 'completed') completed, SUM(status = 'missed') missed,
                COALESCE(SUM(duration_seconds),0) seconds, COALESCE(SUM(amount),0) revenue, COALESCE(SUM(amount - astro_earning),0) commission,
                COUNT(DISTINCT user_id) users, AVG(CASE WHEN status = 'completed' THEN duration_seconds END) avg_seconds
                FROM consultations WHERE created_at BETWEEN ? AND ? AND status <> 'ringing' GROUP BY type", [$a, $b])->fetchAll() as $r) {
        $types[$r['type']] = ['total' => (int)$r['total'], 'completed' => (int)$r['completed'], 'missed' => (int)$r['missed'],
            'minutes' => round((int)$r['seconds'] / 60), 'revenue' => (float)$r['revenue'], 'commission' => (float)$r['commission'], 'users' => (int)$r['users'],
            'avg_minutes' => round((float)$r['avg_seconds'] / 60, 1), 'missed_rate' => (int)$r['total'] ? round((int)$r['missed'] / (int)$r['total'] * 100, 1) : 0];
    }
    foreach (['chat', 'audio', 'video'] as $t) $types[$t] ??= ['total' => 0, 'completed' => 0, 'missed' => 0, 'minutes' => 0, 'revenue' => 0, 'commission' => 0, 'users' => 0, 'avg_minutes' => 0, 'missed_rate' => 0];
    $series = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $p['group']) . " b, SUM(type = 'chat') chat, SUM(type = 'audio') audio, SUM(type = 'video') video,
        COALESCE(SUM(duration_seconds),0) / 60 minutes FROM consultations WHERE created_at BETWEEN ? AND ? AND status = 'completed' GROUP BY b", [$a, $b], ['chat', 'audio', 'video', 'minutes']);
    $hours = array_fill(0, 24, 0);
    foreach (q("SELECT HOUR(created_at) h, COUNT(*) n FROM consultations WHERE created_at BETWEEN ? AND ? AND status <> 'ringing' GROUP BY h", [$a, $b])->fetchAll() as $r) $hours[(int)$r['h']] = (int)$r['n'];
    $top = q("SELECT a.id, a.name, a.rating, COUNT(*) sessions, COALESCE(SUM(c.duration_seconds),0) / 60 minutes, COALESCE(SUM(c.amount),0) revenue,
              COALESCE(SUM(c.astro_earning),0) earning, SUM(c.status = 'missed') missed
              FROM consultations c JOIN astrologers a ON a.id = c.astrologer_id WHERE c.created_at BETWEEN ? AND ? AND c.status <> 'ringing'
              GROUP BY a.id ORDER BY sessions DESC LIMIT 10", [$a, $b])->fetchAll();
    $live = q("SELECT COUNT(*) sessions, COALESCE(SUM(peak_viewers),0) viewers, COALESCE(AVG(peak_viewers),0) avg_viewers,
               COALESCE(SUM(TIMESTAMPDIFF(MINUTE, started_at, COALESCE(ended_at, NOW()))),0) minutes FROM live_sessions WHERE started_at BETWEEN ? AND ?", [$a, $b])->fetch();
    $liveComments = q("SELECT COUNT(*) comments, SUM(kind = 'donation') donations, COALESCE(SUM(CASE WHEN kind = 'donation' THEN amount END),0) donated
                       FROM live_comments WHERE created_at BETWEEN ? AND ?", [$a, $b])->fetch();
    $topLive = q("SELECT s.title, s.peak_viewers, s.started_at, COALESCE(a.name, t.name) host FROM live_sessions s LEFT JOIN astrologers a ON a.id = s.astrologer_id
                  LEFT JOIN temples t ON t.id = s.temple_id WHERE s.started_at BETWEEN ? AND ? ORDER BY s.peak_viewers DESC LIMIT 5", [$a, $b])->fetchAll();
    $appts = q("SELECT status, COUNT(*) n, COALESCE(SUM(amount),0) amount FROM appointments WHERE created_at BETWEEN ? AND ? GROUP BY status", [$a, $b])->fetchAll();
    $poojas = q("SELECT payment_status, COUNT(*) n, COALESCE(SUM(amount),0) amount FROM pooja_bookings WHERE created_at BETWEEN ? AND ? GROUP BY payment_status", [$a, $b])->fetchAll();
    $bookSeries = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $p['group']) . ' b, COUNT(*) appointments FROM appointments WHERE created_at BETWEEN ? AND ? GROUP BY b', [$a, $b], ['appointments']);
    $poojaSeries = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $p['group']) . ' b, COUNT(*) poojas FROM pooja_bookings WHERE created_at BETWEEN ? AND ? GROUP BY b', [$a, $b], ['poojas']);
    foreach ($bookSeries as $i => $r) $bookSeries[$i]['poojas'] = $poojaSeries[$i]['poojas'];
    json_out([
        'types' => $types, 'series' => $series, 'hours' => $hours,
        'top_astrologers' => array_map(fn($r) => ['id' => (int)$r['id'], 'name' => $r['name'], 'rating' => (float)$r['rating'], 'sessions' => (int)$r['sessions'],
            'minutes' => round((float)$r['minutes']), 'revenue' => (float)$r['revenue'], 'earning' => (float)$r['earning'], 'missed' => (int)$r['missed']], $top),
        'live' => ['sessions' => (int)$live['sessions'], 'viewers' => (int)$live['viewers'], 'avg_viewers' => round((float)$live['avg_viewers'], 1),
            'minutes' => (int)$live['minutes'], 'comments' => (int)$liveComments['comments'], 'donations' => (int)$liveComments['donations'], 'donated' => (float)$liveComments['donated'],
            'top' => $topLive],
        'bookings' => ['appointments' => $appts, 'poojas' => $poojas, 'series' => $bookSeries],
    ]);
}

/* ---------------- admin: revenue & payments ---------------- */

function h_admin_an_revenue(): void
{
    require_admin();
    $p = an_params();
    [$a, $b] = $p['range'];
    [$pa, $pb] = $p['prev'];
    $g = $p['group'];
    $sum = function (array $r) {
        return [
            'recharges' => an_val("SELECT COALESCE(SUM(amount),0) FROM payments WHERE purpose = 'wallet' AND status = 'success' AND paid_at BETWEEN ? AND ?", $r),
            'store' => an_val("SELECT COALESCE(SUM(amount),0) FROM payments WHERE purpose = 'order' AND status = 'success' AND paid_at BETWEEN ? AND ?", $r)
                + an_val("SELECT COALESCE(SUM(total),0) FROM orders WHERE payment_method = 'cod' AND payment_status = 'paid' AND updated_at BETWEEN ? AND ?", $r),
            'donations' => an_val("SELECT COALESCE(SUM(amount),0) FROM donations WHERE payment_status = 'paid' AND created_at BETWEEN ? AND ?", $r),
            'poojas' => an_val("SELECT COALESCE(SUM(amount),0) FROM pooja_bookings WHERE payment_status = 'paid' AND created_at BETWEEN ? AND ?", $r),
            'packages' => an_val('SELECT COALESCE(SUM(amount_paid),0) FROM user_packages WHERE created_at BETWEEN ? AND ?', $r),
            'subscriptions' => an_val("SELECT COALESCE(SUM(price),0) FROM user_subscriptions WHERE status IN ('active','expired') AND created_at BETWEEN ? AND ?", $r),
            'gifts' => an_val('SELECT COALESCE(SUM(price),0) FROM gift_sends WHERE created_at BETWEEN ? AND ?', $r),
            // Paid from outside the wallet (wallet spending is already counted as a recharge)
            'external_seva' => an_val("SELECT COALESCE(SUM(amount),0) FROM donations WHERE payment_status = 'paid' AND COALESCE(method,'') <> 'wallet' AND created_at BETWEEN ? AND ?", $r)
                + an_val("SELECT COALESCE(SUM(amount),0) FROM pooja_bookings WHERE payment_status = 'paid' AND COALESCE(method,'') <> 'wallet' AND created_at BETWEEN ? AND ?", $r),
            'external_premium' => an_val("SELECT COALESCE(SUM(amount),0) FROM payments WHERE purpose = 'premium' AND status = 'success' AND paid_at BETWEEN ? AND ?", $r),
            'refunds' => an_val("SELECT COALESCE(SUM(amount),0) FROM refunds WHERE status = 'completed' AND updated_at BETWEEN ? AND ?", $r),
        ];
    };
    $now = $sum([$a, $b]);
    $prev = $sum([$pa, $pb]);
    $gross = fn($s) => $s['recharges'] + $s['store'] + $s['external_seva'] + $s['external_premium'] + $s['packages'];
    $consult = q("SELECT COALESCE(SUM(amount),0) spent, COALESCE(SUM(amount - astro_earning),0) commission, COALESCE(SUM(astro_earning),0) earnings
                  FROM consultations WHERE created_at BETWEEN ? AND ? AND status = 'completed'", [$a, $b])->fetch();
    $payouts = an_val("SELECT COALESCE(SUM(amount),0) FROM withdrawals WHERE status = 'paid' AND updated_at BETWEEN ? AND ?", [$a, $b]);

    $series = an_series($p, 'SELECT ' . an_bucket_sql('paid_at', $g) . " b, SUM(CASE WHEN purpose = 'wallet' THEN amount ELSE 0 END) recharges,
        SUM(CASE WHEN purpose = 'order' THEN amount ELSE 0 END) store FROM payments WHERE status = 'success' AND paid_at BETWEEN ? AND ? GROUP BY b", [$a, $b], ['recharges', 'store']);
    $don = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $g) . " b, COALESCE(SUM(amount),0) donations FROM donations WHERE payment_status = 'paid' AND created_at BETWEEN ? AND ? GROUP BY b", [$a, $b], ['donations']);
    $poo = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $g) . " b, COALESCE(SUM(amount),0) poojas FROM pooja_bookings WHERE payment_status = 'paid' AND created_at BETWEEN ? AND ? GROUP BY b", [$a, $b], ['poojas']);
    $ref = an_series($p, 'SELECT ' . an_bucket_sql('updated_at', $g) . " b, COALESCE(SUM(amount),0) refunds FROM refunds WHERE status = 'completed' AND updated_at BETWEEN ? AND ? GROUP BY b", [$a, $b], ['refunds']);
    foreach ($series as $i => $r) $series[$i] += ['donations' => $don[$i]['donations'], 'poojas' => $poo[$i]['poojas'], 'refunds' => $ref[$i]['refunds']];

    json_out([
        'totals' => $now + ['gross' => $gross($now), 'net' => $gross($now) - $now['refunds'],
            'gross_growth' => an_growth($gross($now), $gross($prev)), 'consult_spend' => (float)$consult['spent'], 'commission' => (float)$consult['commission'],
            'astro_earnings' => (float)$consult['earnings'], 'payouts' => $payouts],
        'previous' => $prev + ['gross' => $gross($prev)],
        'series' => $series,
        'payments_by_method' => q("SELECT COALESCE(NULLIF(method,''), gateway) method, COUNT(*) n, COALESCE(SUM(amount),0) amount FROM payments WHERE status = 'success' AND paid_at BETWEEN ? AND ? GROUP BY 1 ORDER BY amount DESC", [$a, $b])->fetchAll(),
        'payments_by_status' => q('SELECT status, COUNT(*) n, COALESCE(SUM(amount),0) amount FROM payments WHERE created_at BETWEEN ? AND ? GROUP BY status', [$a, $b])->fetchAll(),
        'refunds_by_status' => q('SELECT status, COUNT(*) n, COALESCE(SUM(amount),0) amount FROM refunds WHERE created_at BETWEEN ? AND ? GROUP BY status', [$a, $b])->fetchAll(),
        'packages' => q('SELECT package_name name, COUNT(*) sold, COALESCE(SUM(amount_paid),0) amount FROM user_packages WHERE created_at BETWEEN ? AND ? GROUP BY package_name ORDER BY sold DESC', [$a, $b])->fetchAll(),
        'subscription_plans' => q("SELECT plan_name name, COUNT(*) sold, COALESCE(SUM(price),0) amount FROM user_subscriptions WHERE status IN ('active','expired') AND created_at BETWEEN ? AND ? GROUP BY plan_name ORDER BY sold DESC", [$a, $b])->fetchAll(),
        'active_members' => (int)an_val("SELECT COUNT(DISTINCT user_id) FROM user_subscriptions WHERE status = 'active' AND ends_at > NOW() AND created_at BETWEEN ? AND ? + INTERVAL 100 YEAR", [$a, $b]),
        'top_donation_purposes' => q("SELECT purpose, COUNT(*) n, COALESCE(SUM(amount),0) amount FROM donations WHERE payment_status = 'paid' AND created_at BETWEEN ? AND ? GROUP BY purpose ORDER BY amount DESC LIMIT 8", [$a, $b])->fetchAll(),
        'paying_users' => (int)an_val("SELECT COUNT(DISTINCT user_id) FROM payments WHERE status = 'success' AND paid_at BETWEEN ? AND ?", [$a, $b]),
    ]);
}

/* ---------------- admin: notifications (delivery, opens, clicks, attribution) ---------------- */

function h_admin_an_notifications(): void
{
    require_admin();
    $p = an_params();
    [$a, $b] = $p['range'];
    $channels = [];
    foreach (q("SELECT channel, COUNT(*) total, SUM(status = 'sent') sent, SUM(status = 'failed') failed, SUM(status = 'skipped') skipped, SUM(status = 'queued') queued,
                SUM(opened_at IS NOT NULL) opened, SUM(clicked_at IS NOT NULL) clicked FROM notification_log WHERE created_at BETWEEN ? AND ? GROUP BY channel", [$a, $b])->fetchAll() as $r) {
        $sent = (int)$r['sent'];
        $channels[$r['channel']] = ['total' => (int)$r['total'], 'sent' => $sent, 'failed' => (int)$r['failed'], 'skipped' => (int)$r['skipped'], 'queued' => (int)$r['queued'],
            'opened' => (int)$r['opened'], 'clicked' => (int)$r['clicked'],
            'delivery_rate' => ($sent + (int)$r['failed']) ? round($sent / ($sent + (int)$r['failed']) * 100, 1) : null,
            'open_rate' => $sent ? round((int)$r['opened'] / $sent * 100, 1) : null, 'click_rate' => $sent ? round((int)$r['clicked'] / $sent * 100, 1) : null];
    }
    $series = an_series($p, 'SELECT ' . an_bucket_sql('created_at', $p['group']) . " b, SUM(status = 'sent') sent, SUM(opened_at IS NOT NULL) opened, SUM(clicked_at IS NOT NULL) clicked
        FROM notification_log WHERE created_at BETWEEN ? AND ? GROUP BY b", [$a, $b], ['sent', 'opened', 'clicked']);

    // Campaign attribution: people who received it and paid / consulted within 3 days.
    $camps = q("SELECT * FROM notification_campaigns WHERE status IN ('sent','sending') AND sent_at BETWEEN ? AND ? ORDER BY sent_at DESC LIMIT 30", [$a, $b])->fetchAll();
    $campaigns = [];
    foreach ($camps as $c) {
        $st = q("SELECT COUNT(DISTINCT CASE WHEN status = 'sent' THEN owner_id END) reached, SUM(status = 'sent') sent, SUM(opened_at IS NOT NULL) opened,
                 SUM(clicked_at IS NOT NULL) clicked FROM notification_log WHERE campaign_id = ?", [$c['id']])->fetch();
        $conv = ['users' => 0, 'revenue' => 0.0, 'consultations' => 0];
        if ($c['audience'] === 'users' && (int)$st['reached'] > 0) {
            $conv = q("SELECT COUNT(DISTINCT x.user_id) users, COALESCE(SUM(x.amount),0) revenue, 0 consultations FROM (
                         SELECT DISTINCT l.owner_id user_id, p.id pid, p.amount FROM notification_log l JOIN payments p ON p.user_id = l.owner_id AND p.status = 'success'
                         AND p.paid_at BETWEEN ? AND DATE_ADD(?, INTERVAL 3 DAY) WHERE l.campaign_id = ? AND l.status = 'sent' AND l.owner_type = 'user') x",
                [$c['sent_at'], $c['sent_at'], $c['id']])->fetch();
            $conv['consultations'] = (int)an_val("SELECT COUNT(DISTINCT c.user_id) FROM consultations c WHERE c.status = 'completed' AND c.created_at BETWEEN ? AND DATE_ADD(?, INTERVAL 3 DAY)
                AND c.user_id IN (SELECT owner_id FROM notification_log WHERE campaign_id = ? AND status = 'sent' AND owner_type = 'user')", [$c['sent_at'], $c['sent_at'], $c['id']]);
        }
        $reached = (int)$st['reached'];
        $campaigns[] = ['id' => (int)$c['id'], 'title' => $c['title'], 'category' => $c['category'], 'channels' => $c['channels'], 'sent_at' => iso($c['sent_at']),
            'targeted' => (int)$c['targeted'], 'reached' => $reached, 'sent' => (int)$st['sent'], 'opened' => (int)$st['opened'], 'clicked' => (int)$st['clicked'],
            'converted' => (int)$conv['users'], 'conversion_rate' => $reached ? round((int)$conv['users'] / $reached * 100, 1) : null,
            'revenue' => (float)$conv['revenue'], 'consulted' => (int)$conv['consultations']];
    }
    $events = q("SELECT event_key, COUNT(*) total, SUM(status = 'sent') sent, SUM(opened_at IS NOT NULL) opened, SUM(clicked_at IS NOT NULL) clicked
                 FROM notification_log WHERE created_at BETWEEN ? AND ? AND campaign_id IS NULL GROUP BY event_key ORDER BY total DESC LIMIT 15", [$a, $b])->fetchAll();
    $labels = array_map(fn($e) => $e[0], notify_events());
    json_out([
        'channels' => (object)$channels, 'series' => $series, 'campaigns' => $campaigns,
        'events' => array_map(fn($e) => ['event' => $labels[$e['event_key']] ?? $e['event_key'], 'total' => (int)$e['total'], 'sent' => (int)$e['sent'],
            'opened' => (int)$e['opened'], 'clicked' => (int)$e['clicked']], $events),
        'tracking' => ['email' => 'Opens (image pixel – some mail apps block images) and clicks on the campaign button',
            'push' => 'Taps on the notification (open = click)', 'whatsapp' => 'Read receipts via the Meta webhook (Notifications → Settings)', 'inapp' => 'Delivery only'],
    ]);
}

/* ---------------- admin: funnels & cohorts ---------------- */

function h_admin_an_funnels(): void
{
    require_admin();
    $p = an_params();
    [$a, $b] = $p['range'];
    $step = fn(string $where, array $args = []) => (int)an_val("SELECT COUNT(*) FROM app_users u WHERE u.created_at BETWEEN ? AND ? AND $where", array_merge([$a, $b], $args));
    $signed = (int)an_val('SELECT COUNT(*) FROM app_users WHERE created_at BETWEEN ? AND ?', [$a, $b]);
    // Each step only counts people who also passed every earlier step (a true funnel).
    $chain = function (array $steps) use ($step, $signed): array {
        $out = [['Signed up', $signed]];
        $conds = [];
        foreach ($steps as [$label, $cond]) {
            $conds[] = "($cond)";
            $out[] = [$label, $step(implode(' AND ', $conds))];
        }
        return $out;
    };
    $funnels = [
        'consult' => ['label' => 'New user → paying consultation', 'steps' => $chain([
            ['Browsed astrologers', "EXISTS (SELECT 1 FROM feature_daily f WHERE f.owner_id = u.id AND f.feature = 'astrology')"],
            ['Added birth details', 'u.birth_date IS NOT NULL'],
            ['First consultation', "EXISTS (SELECT 1 FROM consultations c WHERE c.user_id = u.id AND c.status = 'completed')"],
            ['Recharged wallet', "EXISTS (SELECT 1 FROM payments p WHERE p.user_id = u.id AND p.purpose = 'wallet' AND p.status = 'success')"],
            ['Repeat consultation (2+)', "(SELECT COUNT(*) FROM consultations c WHERE c.user_id = u.id AND c.status = 'completed') >= 2"],
        ])],
        'shop' => ['label' => 'New user → store order', 'steps' => $chain([
            ['Visited the shop', "EXISTS (SELECT 1 FROM feature_daily f WHERE f.owner_id = u.id AND f.feature = 'shop')"],
            ['Placed an order', 'EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id)'],
            ['Order delivered', "EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id AND o.status = 'delivered')"],
            ['Ordered again (2+)', '(SELECT COUNT(*) FROM orders o WHERE o.user_id = u.id) >= 2'],
        ])],
        'seva' => ['label' => 'New user → seva (pooja / donation)', 'steps' => $chain([
            ['Opened E-Pooja, temples or donations', "EXISTS (SELECT 1 FROM feature_daily f WHERE f.owner_id = u.id AND f.feature IN ('epooja','temples','donation'))"],
            ['Booked a pooja or donated', '(EXISTS (SELECT 1 FROM pooja_bookings b WHERE b.user_id = u.id) OR EXISTS (SELECT 1 FROM donations d WHERE d.user_id = u.id))'],
            ['Payment verified', "(EXISTS (SELECT 1 FROM pooja_bookings b WHERE b.user_id = u.id AND b.payment_status = 'paid') OR EXISTS (SELECT 1 FROM donations d WHERE d.user_id = u.id AND d.payment_status = 'paid'))"],
        ])],
    ];
    foreach ($funnels as $k => $f) {
        $first = max(1, $f['steps'][0][1]);
        $prev = null;
        $funnels[$k]['steps'] = array_map(function ($s) use ($first, &$prev) {
            $out = ['label' => $s[0], 'users' => $s[1], 'of_start' => round($s[1] / $first * 100, 1), 'of_previous' => $prev ? round($s[1] / $prev * 100, 1) : 100.0];
            $prev = max(1, $s[1]);
            return $out;
        }, $f['steps']);
    }

    // Weekly cohorts: of the people who joined in week W, how many came back in week W+1, W+2, …
    $weeks = min(12, (int)ceil($p['days'] / 7));
    $cohorts = [];
    for ($i = $weeks - 1; $i >= 0; $i--) {
        $wStart = date('Y-m-d', strtotime('monday this week', strtotime($p['to'])) - $i * 7 * 86400);
        $wEnd = date('Y-m-d', strtotime("$wStart +6 day"));
        $ids = q('SELECT id FROM app_users WHERE created_at BETWEEN ? AND ?', [$wStart . ' 00:00:00', $wEnd . ' 23:59:59'])->fetchAll(PDO::FETCH_COLUMN);
        $row = ['week' => $wStart, 'size' => count($ids), 'retention' => []];
        if ($ids) {
            $in = implode(',', array_map('intval', $ids));
            for ($w = 1; $w <= $i; $w++) {
                $s = date('Y-m-d', strtotime("$wStart +" . (7 * $w) . ' day'));
                $e = date('Y-m-d', strtotime("$s +6 day"));
                $n = (int)an_val("SELECT COUNT(DISTINCT owner_id) FROM daily_active WHERE owner_type = 'user' AND owner_id IN ($in) AND day BETWEEN ? AND ?", [$s, $e]);
                $row['retention'][] = round($n / count($ids) * 100, 1);
            }
        }
        $cohorts[] = $row;
    }
    json_out(['funnels' => array_values(array_map(fn($k, $f) => ['key' => $k] + $f, array_keys($funnels), $funnels)), 'cohorts' => $cohorts]);
}
