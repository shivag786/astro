<?php
declare(strict_types=1);

/* =====================================================================================
   Engagement & retention: Panchang + vrats, daily inspiration, check-ins & streaks, coins,
   badges, referrals, promo codes, interests & consent, feedback, surveys, announcements,
   and the daily automatic messages (festival / vrat / anniversary / re-engagement / streaks).
   ===================================================================================== */

const ENGAGE_DEFAULTS = [
    'coin_checkin' => '5', 'coin_streak7' => '50', 'coin_streak30' => '300', 'coin_consult' => '10', 'coin_order' => '20', 'coin_review' => '10', 'coin_badge' => '20',
    'coins_per_rupee' => '10', 'coin_min_redeem' => '100',
    'referral_bonus' => '100', 'referee_bonus' => '50', 'referral_coins' => '100', 'referral_window_days' => '14',
    'reengage_on' => '1', 'reengage_days' => '7', 'reengage_every_days' => '14',
    'reengage_title' => 'We miss you, {{first_name}} 🙏', 'reengage_body' => 'Your stars have news for you. Check today\'s horoscope and talk to an astrologer.',
    'inspiration_push' => '0', 'festival_greetings' => '1', 'vrat_reminders' => '1', 'anniversary_on' => '1', 'streak_reminder' => '1', 'streak_reminder_time' => '19:00',
    'panchang_city' => 'Ujjain', 'panchang_lat' => '23.1765', 'panchang_lon' => '75.7885', 'panchang_tz' => '5.5',
];

function eng(string $key): string
{
    return app_setting($key, ENGAGE_DEFAULTS[$key] ?? '');
}

/* ================= Panchang ================= */

const TITHIS = ['Pratipada', 'Dwitiya', 'Tritiya', 'Chaturthi', 'Panchami', 'Shashthi', 'Saptami', 'Ashtami', 'Navami', 'Dashami', 'Ekadashi', 'Dwadashi', 'Trayodashi', 'Chaturdashi'];
const YOGAS = ['Vishkambha', 'Priti', 'Ayushman', 'Saubhagya', 'Shobhana', 'Atiganda', 'Sukarma', 'Dhriti', 'Shula', 'Ganda', 'Vriddhi', 'Dhruva', 'Vyaghata', 'Harshana',
    'Vajra', 'Siddhi', 'Vyatipata', 'Variyana', 'Parigha', 'Shiva', 'Siddha', 'Sadhya', 'Shubha', 'Shukla', 'Brahma', 'Indra', 'Vaidhriti'];
const KARANAS = ['Bava', 'Balava', 'Kaulava', 'Taitila', 'Gara', 'Vanija', 'Vishti (Bhadra)'];
const VAARS = ['Ravivar (Sunday)', 'Somvar (Monday)', 'Mangalvar (Tuesday)', 'Budhvar (Wednesday)', 'Guruvar (Thursday)', 'Shukravar (Friday)', 'Shanivar (Saturday)'];
/** Recurring vrats from the tithi at sunrise (1–15 Shukla, 16–30 Krishna). */
const VRATS = [
    'ekadashi' => ['Ekadashi Vrat', [11, 26], 'Fast for Lord Vishnu; break it the next morning after sunrise.'],
    'pradosh' => ['Pradosh Vrat', [13, 28], 'Worship Lord Shiva in the evening (pradosh kaal).'],
    'purnima' => ['Purnima', [15], 'Full moon — Satyanarayan katha, charity and holy bath are auspicious.'],
    'amavasya' => ['Amavasya', [30], 'New moon — offerings to ancestors (pitru tarpan) and charity.'],
    'sankashti' => ['Sankashti Chaturthi', [19], 'Fast for Lord Ganesha; break it after seeing the moon.'],
    'vinayaka' => ['Vinayaka Chaturthi', [4], 'Worship Lord Ganesha for new beginnings.'],
    'shivratri' => ['Masik Shivratri', [29], 'Night worship of Lord Shiva.'],
];

/** Schlyter day number for a unix timestamp. */
function dn_ts(int $ts): float
{
    return ($ts - 946598400) / 86400.0; // 1999-12-31 00:00 UTC = day 0
}

/** Sidereal Sun and Moon longitudes at a unix timestamp. */
function sun_moon(int $ts): array
{
    $d = dn_ts($ts);
    $p = tropical_positions($d);
    $ay = lahiri_ayanamsa($d);
    return [norm360($p['Sun'] - $ay), norm360($p['Moon'] - $ay)];
}

/** Sunrise / sunset as unix timestamps (NOAA approximation). */
function sun_times(string $date, float $lat, float $lon, float $tz): array
{
    $g = 2 * M_PI / 365 * ((int)date('z', strtotime($date)));
    $eq = 229.18 * (0.000075 + 0.001868 * cos($g) - 0.032077 * sin($g) - 0.014615 * cos(2 * $g) - 0.040849 * sin(2 * $g));
    $decl = 0.006918 - 0.399912 * cos($g) + 0.070257 * sin($g) - 0.006758 * cos(2 * $g) + 0.000907 * sin(2 * $g) - 0.002697 * cos(3 * $g) + 0.00148 * sin(3 * $g);
    $cosHa = cos(deg2rad(90.833)) / (cos(deg2rad($lat)) * cos($decl)) - tan(deg2rad($lat)) * tan($decl);
    $ha = rad2deg(acos(max(-1, min(1, $cosHa))));
    $base = strtotime("$date 00:00:00 UTC");
    return [$base + (int)round((720 - 4 * ($lon + $ha) - $eq) * 60), $base + (int)round((720 - 4 * ($lon - $ha) - $eq) * 60)];
}

function tithi_index(int $ts): int
{
    [$s, $m] = sun_moon($ts);
    return (int)floor(norm360($m - $s) / 12) + 1; // 1..30
}

function nakshatra_index(int $ts): int
{
    return (int)floor(sun_moon($ts)[1] / (360 / 27));
}

/** When $fn($ts) first changes after $start (searching up to 32 hours), or null. */
function next_change(callable $fn, int $start): ?int
{
    $v = $fn($start);
    $prev = $start;
    for ($t = $start + 3600; $t <= $start + 32 * 3600; $t += 3600) {
        if ($fn($t) !== $v) {
            [$lo, $hi] = [$prev, $t];
            while ($hi - $lo > 60) {
                $mid = intdiv($lo + $hi, 2);
                if ($fn($mid) === $v) $lo = $mid; else $hi = $mid;
            }
            return $hi;
        }
        $prev = $t;
    }
    return null;
}

function tithi_name(int $i): string
{
    if ($i === 15) return 'Purnima';
    if ($i === 30) return 'Amavasya';
    return TITHIS[($i - 1) % 15];
}

function panchang_place(): array
{
    $lat = isset($_GET['lat']) && is_numeric($_GET['lat']) ? (float)$_GET['lat'] : (float)eng('panchang_lat');
    $lon = isset($_GET['lon']) && is_numeric($_GET['lon']) ? (float)$_GET['lon'] : (float)eng('panchang_lon');
    $tz = isset($_GET['tz']) && is_numeric($_GET['tz']) ? (float)$_GET['tz'] : (float)eng('panchang_tz');
    $city = isset($_GET['lat']) ? (string)($_GET['city'] ?? 'Your location') : eng('panchang_city');
    return [$lat, $lon, $tz, $city];
}

/** Full Panchang for a date (values at sunrise, with end times). $full = false skips the slow end-time search. */
function panchang_for(string $date, float $lat, float $lon, float $tz, bool $full = true): array
{
    [$rise, $set] = sun_times($date, $lat, $lon, $tz);
    [$s, $m] = sun_moon($rise);
    $tithi = (int)floor(norm360($m - $s) / 12) + 1;
    $nak = (int)floor($m / (360 / 27));
    $yoga = (int)floor(norm360($s + $m) / (360 / 27));
    $k = (int)floor(norm360($m - $s) / 6); // 0..59
    $karana = $k === 0 ? 'Kimstughna' : ($k >= 57 ? ['Shakuni', 'Chatushpada', 'Naga'][$k - 57] : KARANAS[($k - 1) % 7]);
    $local = fn(?int $ts) => $ts === null ? null : gmdate('Y-m-d H:i', $ts + (int)round($tz * 3600));
    $wd = (int)date('w', strtotime($date));
    $part = ($set - $rise) / 8;
    $rahuSlot = [8, 2, 7, 5, 6, 4, 3][$wd] - 1;
    $vrats = [];
    foreach (VRATS as $key => [$name, $tithis, $note]) {
        if (in_array($tithi, $tithis, true)) $vrats[] = ['key' => $key, 'name' => $name, 'note' => $note];
    }
    $out = [
        'date' => $date, 'vaar' => VAARS[$wd],
        'sunrise' => $local($rise), 'sunset' => $local($set),
        'tithi' => ['index' => $tithi, 'name' => tithi_name($tithi), 'paksha' => $tithi <= 15 ? 'Shukla' : 'Krishna'],
        'nakshatra' => ['index' => $nak, 'name' => NAKSHATRAS[$nak]],
        'yoga' => YOGAS[$yoga], 'karana' => $karana,
        'moon_rashi' => RASHIS[(int)floor($m / 30)][0] . ' (' . RASHIS[(int)floor($m / 30)][1] . ')',
        'sun_rashi' => RASHIS[(int)floor($s / 30)][0] . ' (' . RASHIS[(int)floor($s / 30)][1] . ')',
        'rahu_kaal' => [$local((int)($rise + $part * $rahuSlot)), $local((int)($rise + $part * ($rahuSlot + 1)))],
        'abhijit' => [$local((int)(($rise + $set) / 2 - 24 * 60)), $local((int)(($rise + $set) / 2 + 24 * 60))],
        'vrats' => $vrats,
    ];
    if ($full) {
        $out['tithi']['ends_at'] = $local(next_change('tithi_index', $rise));
        $out['nakshatra']['ends_at'] = $local(next_change('nakshatra_index', $rise));
    }
    return $out;
}

function festivals_between(string $from, string $to): array
{
    return array_map(fn($f) => ['id' => (int)$f['id'], 'name' => $f['name'], 'date' => $f['date'], 'type' => $f['type'], 'description' => $f['description'], 'image' => $f['image']],
        q('SELECT * FROM festivals WHERE is_active = 1 AND date BETWEEN ? AND ? ORDER BY date, id', [$from, $to])->fetchAll());
}

/** GET /app/panchang?date=&lat=&lon=&tz= : today's (or any day's) Panchang. */
function h_app_panchang(): void
{
    app_viewer();
    [$lat, $lon, $tz, $city] = panchang_place();
    $date = preg_match('/^\d{4}-\d{2}-\d{2}$/', (string)($_GET['date'] ?? '')) ? $_GET['date'] : date('Y-m-d');
    json_out(panchang_for($date, $lat, $lon, $tz) + ['place' => $city, 'festivals' => festivals_between($date, $date),
        'note' => 'Calculated for sunrise at ' . $city . '. Times can differ by a few minutes from printed panchangs.']);
}

/** GET /app/calendar?month=YYYY-MM : tithi, vrats and festivals for every day of a month. */
function h_app_calendar(): void
{
    $me = app_viewer();
    [$lat, $lon, $tz, $city] = panchang_place();
    $month = preg_match('/^\d{4}-\d{2}$/', (string)($_GET['month'] ?? '')) ? $_GET['month'] : date('Y-m');
    $first = "$month-01";
    $last = date('Y-m-t', strtotime($first));
    $fest = [];
    foreach (festivals_between($first, $last) as $f) $fest[$f['date']][] = $f;
    $days = [];
    for ($t = strtotime($first); $t <= strtotime($last); $t += 86400) {
        $d = date('Y-m-d', $t);
        $p = panchang_for($d, $lat, $lon, $tz, false);
        $days[] = ['date' => $d, 'tithi' => $p['tithi']['name'], 'paksha' => $p['tithi']['paksha'], 'nakshatra' => $p['nakshatra']['name'],
            'vrats' => $p['vrats'], 'festivals' => $fest[$d] ?? []];
    }
    json_out(['month' => $month, 'place' => $city, 'days' => $days,
        'vrat_types' => array_map(fn($k, $v) => ['key' => $k, 'name' => $v[0], 'note' => $v[2]], array_keys(VRATS), VRATS),
        'following' => $me['role'] === 'user' ? json_list($me['row']['vrat_follows'] ?? null) : []]);
}

/** POST /app/vrats {follows: [...]} : vrat reminders the user wants. */
function h_app_vrats(): void
{
    $me = app_auth('user');
    $keys = array_values(array_intersect(array_keys(VRATS), (array)(body()['follows'] ?? [])));
    q('UPDATE app_users SET vrat_follows = ? WHERE id = ?', [json_encode($keys), $me['id']]);
    json_out(['following' => $keys]);
}

/* ================= daily inspiration ================= */

/** Same pick for everyone on a given day (rotates daily). */
function pick_of_day(array $rows, string $salt): ?array
{
    return $rows ? $rows[crc32(date('Y-m-d') . $salt) % count($rows)] : null;
}

function daily_inspiration(): array
{
    $track = fn(?array $t) => $t ? ['id' => (int)$t['id'], 'title' => $t['title'], 'category' => $t['category'], 'deity' => $t['deity'], 'artist' => $t['artist'],
        'audio' => $t['audio'], 'image' => $t['image'], 'duration' => $t['duration'], 'lyrics' => $t['lyrics']] : null;
    $mantras = q("SELECT * FROM media_tracks WHERE is_active = 1 AND category IN ('mantra','chalisa','aarti') ORDER BY id")->fetchAll();
    $bhajans = q("SELECT * FROM media_tracks WHERE is_active = 1 AND category = 'bhajan' ORDER BY id")->fetchAll();
    $quotes = q('SELECT id, text, author FROM spiritual_quotes WHERE is_active = 1 ORDER BY sort_order, id')->fetchAll();
    $q = pick_of_day($quotes, 'quote');
    return ['mantra' => $track(pick_of_day($mantras, 'mantra')), 'bhajan' => $track(pick_of_day($bhajans, 'bhajan')),
        'quote' => $q ? ['text' => $q['text'], 'author' => $q['author']] : null];
}

/* ================= coins ================= */

/** Adds (or with a negative amount, spends) coins once per $ref. Returns true when it happened. */
function award_coins(int $userId, int $amount, string $reason, ?string $note = null, ?string $ref = null): bool
{
    if ($amount === 0) return false;
    $ins = q('INSERT IGNORE INTO coin_txns (user_id, amount, reason, note, ref, created_at) VALUES (?, ?, ?, ?, ?, NOW())', [$userId, $amount, $reason, $note, $ref]);
    if (!$ins->rowCount()) return false;
    q('UPDATE app_users SET coins = coins + ? WHERE id = ?', [$amount, $userId]);
    return true;
}

/* ================= badges ================= */

/** key => [name, how to earn, icon, metric, target] */
const BADGES = [
    'first_checkin' => ['First Step', 'Check in for the first time', 'flag', 'checkins', 1],
    'streak_7' => ['7-Day Devotee', 'Check in 7 days in a row', 'local_fire_department', 'best_streak', 7],
    'streak_30' => ['30-Day Sadhak', 'Check in 30 days in a row', 'whatshot', 'best_streak', 30],
    'streak_100' => ['100-Day Yogi', 'Check in 100 days in a row', 'self_improvement', 'best_streak', 100],
    'first_consult' => ['Seeker', 'Complete your first consultation', 'forum', 'consults', 1],
    'consult_10' => ['Regular Seeker', 'Complete 10 consultations', 'workspace_premium', 'consults', 10],
    'kundli' => ['Star Mapper', 'Create a kundli or family profile', 'auto_awesome', 'kundlis', 1],
    'family' => ['Family Guardian', 'Add 2 family profiles', 'family_restroom', 'kundlis', 2],
    'devotee' => ['Bhakt', 'Listen to mantras or bhajans on 10 days', 'music_note', 'devotion_days', 10],
    'shopper' => ['Blessed Buyer', 'Place your first store order', 'shopping_bag', 'orders', 1],
    'seva' => ['Sevak', 'Make a donation or book a pooja', 'volunteer_activism', 'seva', 1],
    'reviewer' => ['Voice of Truth', 'Review an astrologer', 'rate_review', 'reviews', 1],
    'referrer' => ['Connector', 'Invite a friend who joins and recharges', 'group_add', 'referrals', 1],
    'referrer_5' => ['Community Builder', 'Invite 5 friends who join and recharge', 'diversity_3', 'referrals', 5],
];

function badge_metrics(int $uid): array
{
    $v = fn(string $sql) => (int)q($sql, [$uid])->fetchColumn();
    return [
        'checkins' => $v('SELECT COUNT(*) FROM user_checkins WHERE user_id = ?'),
        'best_streak' => $v('SELECT COALESCE(MAX(streak),0) FROM user_checkins WHERE user_id = ?'),
        'consults' => $v("SELECT COUNT(*) FROM consultations WHERE user_id = ? AND status = 'completed'"),
        'kundlis' => $v('SELECT COUNT(*) FROM kundlis WHERE user_id = ?'),
        'devotion_days' => $v("SELECT COUNT(DISTINCT day) FROM feature_daily WHERE owner_id = ? AND feature IN ('mantra','bhajan')"),
        'orders' => $v("SELECT COUNT(*) FROM orders WHERE user_id = ? AND status <> 'cancelled'"),
        'seva' => $v("SELECT (SELECT COUNT(*) FROM donations WHERE user_id = u.id) + (SELECT COUNT(*) FROM pooja_bookings WHERE user_id = u.id) FROM app_users u WHERE u.id = ?"),
        'reviews' => $v('SELECT COUNT(*) FROM astro_reviews WHERE user_id = ?'),
        'referrals' => $v('SELECT COUNT(*) FROM app_users WHERE referred_by = ? AND referral_rewarded = 1'),
    ];
}

/** Awards any badges the user has newly earned (coins + notification). Returns the new badge keys. */
function evaluate_badges(int $uid): array
{
    $m = badge_metrics($uid);
    $have = array_flip(q('SELECT badge FROM user_badges WHERE user_id = ?', [$uid])->fetchAll(PDO::FETCH_COLUMN));
    $new = [];
    foreach (BADGES as $key => [$name, , , $metric, $target]) {
        if (isset($have[$key]) || ($m[$metric] ?? 0) < $target) continue;
        if (q('INSERT IGNORE INTO user_badges (user_id, badge, awarded_at) VALUES (?, ?, NOW())', [$uid, $key])->rowCount()) {
            $new[] = $key;
            award_coins($uid, (int)eng('coin_badge'), 'badge', "Badge: $name", "badge:$uid:$key");
            notify_event('badge_earned', 'user', $uid, ['badge' => $name, 'coins' => eng('coin_badge')], ['data' => ['type' => 'rewards'], 'dedupe' => "badge:$uid:$key"]);
        }
    }
    return $new;
}

function badges_payload(int $uid): array
{
    $m = badge_metrics($uid);
    $have = q('SELECT badge, awarded_at FROM user_badges WHERE user_id = ?', [$uid])->fetchAll(PDO::FETCH_KEY_PAIR);
    $out = [];
    foreach (BADGES as $key => [$name, $how, $icon, $metric, $target]) {
        $out[] = ['key' => $key, 'name' => $name, 'how' => $how, 'icon' => $icon, 'earned' => isset($have[$key]), 'earned_at' => iso($have[$key] ?? null),
            'progress' => min($target, $m[$metric] ?? 0), 'target' => $target];
    }
    return $out;
}

/* ================= check-in & streaks ================= */

function streak_info(int $uid): array
{
    $last = q('SELECT day, streak FROM user_checkins WHERE user_id = ? ORDER BY day DESC LIMIT 1', [$uid])->fetch();
    $today = date('Y-m-d');
    $alive = $last && in_array($last['day'], [$today, date('Y-m-d', strtotime('-1 day'))], true);
    return [
        'checked_in_today' => $last && $last['day'] === $today,
        'streak' => $alive ? (int)$last['streak'] : 0,
        'best' => (int)q('SELECT COALESCE(MAX(streak),0) FROM user_checkins WHERE user_id = ?', [$uid])->fetchColumn(),
        'total_days' => (int)q('SELECT COUNT(*) FROM user_checkins WHERE user_id = ?', [$uid])->fetchColumn(),
        'next_reward' => (int)eng('coin_checkin'),
        'days' => q('SELECT day FROM user_checkins WHERE user_id = ? AND day >= DATE_SUB(CURDATE(), INTERVAL 34 DAY) ORDER BY day', [$uid])->fetchAll(PDO::FETCH_COLUMN),
    ];
}

/** POST /app/checkin : daily check-in; coins, streak bonuses at 7 and 30 days, badges. */
function h_app_checkin(): void
{
    $me = app_auth('user');
    $uid = $me['id'];
    $today = date('Y-m-d');
    $prev = q('SELECT streak FROM user_checkins WHERE user_id = ? AND day = ?', [$uid, date('Y-m-d', strtotime('-1 day'))])->fetchColumn();
    $streak = $prev ? (int)$prev + 1 : 1;
    $coins = (int)eng('coin_checkin');
    $plan = premium_perks($uid);
    if ($plan && (float)$plan['coin_multiplier'] > 1) $coins = (int)round($coins * (float)$plan['coin_multiplier']);
    $ins = q('INSERT IGNORE INTO user_checkins (user_id, day, streak, coins) VALUES (?, ?, ?, ?)', [$uid, $today, $streak, $coins]);
    $earned = 0;
    $bonus = null;
    if ($ins->rowCount()) {
        if (award_coins($uid, $coins, 'checkin', "Daily check-in (day $streak)", "checkin:$uid:$today")) $earned += $coins;
        foreach ([7 => 'coin_streak7', 30 => 'coin_streak30'] as $len => $key) {
            if ($streak % $len === 0 && award_coins($uid, (int)eng($key), 'streak', "$streak-day streak bonus", "streak:$uid:$today:$len")) {
                $earned += (int)eng($key);
                $bonus = "$streak-day streak bonus";
            }
        }
    }
    $new = evaluate_badges($uid);
    json_out(['already' => !$ins->rowCount(), 'earned' => $earned, 'bonus' => $bonus, 'coins' => (int)q('SELECT coins FROM app_users WHERE id = ?', [$uid])->fetchColumn(),
        'new_badges' => array_map(fn($k) => BADGES[$k][0], $new)] + streak_info($uid));
}

/* ================= today / home ================= */

/** GET /app/today : check-in, inspiration, Panchang, upcoming vrats & festivals, announcements and a survey. */
function h_app_today(): void
{
    $me = app_viewer();
    [$lat, $lon, $tz, $city] = panchang_place();
    $today = date('Y-m-d');
    $p = panchang_for($today, $lat, $lon, $tz);
    // upcoming: next 30 days of vrats + festivals
    $fest = festivals_between($today, date('Y-m-d', strtotime('+30 day')));
    $up = array_map(fn($f) => ['date' => $f['date'], 'name' => $f['name'], 'type' => $f['type']], $fest);
    for ($i = 0; $i <= 30 && count($up) < 12; $i++) {
        $d = date('Y-m-d', strtotime("+$i day"));
        foreach (panchang_for($d, $lat, $lon, $tz, false)['vrats'] as $v) $up[] = ['date' => $d, 'name' => $v['name'], 'type' => 'vrat', 'key' => $v['key']];
    }
    usort($up, fn($a, $b) => strcmp($a['date'], $b['date']));
    $out = ['date' => $today, 'place' => $city, 'panchang' => $p, 'inspiration' => daily_inspiration(), 'upcoming' => array_slice($up, 0, 8),
        'announcements' => announcements_for($me), 'survey' => null, 'checkin' => null, 'coins' => null];
    if ($me['role'] === 'user') {
        $out['checkin'] = streak_info($me['id']);
        $out['coins'] = (int)$me['row']['coins'];
        $out['survey'] = pending_surveys($me)[0] ?? null;
    }
    json_out($out);
}

/* ================= rewards hub ================= */

/** GET /app/rewards : coins, history, streak, badges, referral, offers. */
function h_app_rewards(): void
{
    $me = app_auth('user');
    $uid = $me['id'];
    evaluate_badges($uid);
    $u = q('SELECT * FROM app_users WHERE id = ?', [$uid])->fetch();
    $perRupee = max(1, (int)eng('coins_per_rupee'));
    $invited = q('SELECT name, created_at, referral_rewarded FROM app_users WHERE referred_by = ? ORDER BY id DESC LIMIT 50', [$uid])->fetchAll();
    json_out([
        'coins' => (int)$u['coins'], 'coins_per_rupee' => $perRupee, 'min_redeem' => (int)eng('coin_min_redeem'),
        'coins_value' => floor((int)$u['coins'] / $perRupee),
        'history' => array_map(fn($t) => ['amount' => (int)$t['amount'], 'reason' => $t['reason'], 'note' => $t['note'], 'at' => iso($t['created_at'])],
            q('SELECT * FROM coin_txns WHERE user_id = ? ORDER BY id DESC LIMIT 40', [$uid])->fetchAll()),
        'streak' => streak_info($uid),
        'badges' => badges_payload($uid),
        'earn_rules' => [
            ['Daily check-in', (int)eng('coin_checkin')], ['7-day streak bonus', (int)eng('coin_streak7')], ['30-day streak bonus', (int)eng('coin_streak30')],
            ['Each completed consultation', (int)eng('coin_consult')], ['Each store order', (int)eng('coin_order')], ['Reviewing an astrologer', (int)eng('coin_review')],
            ['Each badge', (int)eng('coin_badge')], ['Each friend who joins and recharges', (int)eng('referral_coins')],
        ],
        'referral' => [
            'code' => $u['referral_code'], 'invited' => count($invited), 'rewarded' => count(array_filter($invited, fn($i) => $i['referral_rewarded'])),
            'friends' => array_map(fn($i) => ['name' => $i['name'] ?: 'New user', 'joined' => iso($i['created_at']), 'rewarded' => (bool)$i['referral_rewarded']], $invited),
            'you_get' => (float)eng('referral_bonus'), 'you_get_coins' => (int)eng('referral_coins'), 'friend_gets' => (float)eng('referee_bonus'),
            'can_apply' => !$u['referred_by'] && strtotime($u['created_at']) > time() - (int)eng('referral_window_days') * 86400,
            'share_text' => 'Join me on ' . (app_setting('dharm_app_name', 'Astrovani') ?: 'Astrovani') . ' for horoscopes and talking to verified astrologers. Use my code '
                . $u['referral_code'] . ' when you sign up and get ₹' . eng('referee_bonus') . ' bonus on your first recharge.',
        ],
        'offers' => array_map(fn($o) => offer_public($o), q('SELECT * FROM offers WHERE is_active = 1 AND valid_till IS NOT NULL AND valid_till >= CURDATE() ORDER BY valid_till LIMIT 10')->fetchAll()),
        'coupons' => array_map('coupon_public', q('SELECT * FROM coupons WHERE is_active = 1 AND valid_till IS NOT NULL AND valid_till >= CURDATE() ORDER BY valid_till LIMIT 10')->fetchAll()),
    ]);
}

/** POST /app/rewards/redeem {coins} : coins → bonus wallet balance. */
function h_app_redeem_coins(): void
{
    $me = app_auth('user');
    $per = max(1, (int)eng('coins_per_rupee'));
    $coins = (int)(body()['coins'] ?? 0);
    $coins -= $coins % $per;
    $have = (int)q('SELECT coins FROM app_users WHERE id = ?', [$me['id']])->fetchColumn();
    if ($coins < (int)eng('coin_min_redeem')) fail('Redeem at least ' . eng('coin_min_redeem') . ' coins');
    if ($coins > $have) fail('You have only ' . $have . ' coins');
    $rupees = $coins / $per;
    $ref = 'redeem:' . $me['id'] . ':' . bin2hex(random_bytes(6));
    award_coins($me['id'], -$coins, 'redeem', "Redeemed for ₹$rupees bonus", $ref);
    wallet_credit($me['id'], 0, $rupees, 'bonus', 'Coins Redeemed', "$coins coins");
    json_out(['ok' => true, 'rupees' => $rupees, 'coins' => $have - $coins, 'wallet' => wallet_summary($me['id'])]);
}

/** POST /app/promo {code} : redeem a promo code (coins or ₹ bonus). */
function h_app_promo(): void
{
    $me = app_auth('user');
    $code = strtoupper(trim((string)(body()['code'] ?? '')));
    if ($code === '') fail('Enter a promo code');
    $p = q('SELECT * FROM promo_codes WHERE code = ? AND is_active = 1', [$code])->fetch();
    if (!$p) fail('This code is not valid');
    $today = date('Y-m-d');
    if (($p['starts_on'] && $p['starts_on'] > $today) || ($p['ends_on'] && $p['ends_on'] < $today)) fail('This code has expired');
    if ($p['max_uses'] !== null && (int)$p['used_count'] >= (int)$p['max_uses']) fail('This code has been fully used');
    $used = (int)q('SELECT COUNT(*) FROM promo_redemptions WHERE code_id = ? AND user_id = ?', [$p['id'], $me['id']])->fetchColumn();
    if ($used >= max(1, (int)$p['per_user'])) fail('You have already used this code');
    if (!q('UPDATE promo_codes SET used_count = used_count + 1 WHERE id = ? AND (max_uses IS NULL OR used_count < max_uses)', [$p['id']])->rowCount()) fail('This code has been fully used');
    q('INSERT INTO promo_redemptions (code_id, user_id, created_at) VALUES (?, ?, NOW())', [$p['id'], $me['id']]);
    $label = $p['title'] ?: "Promo $code";
    if ($p['reward'] === 'coins') {
        award_coins($me['id'], (int)$p['amount'], 'promo', $label, "promo:{$p['id']}:{$me['id']}:" . ($used + 1));
        $msg = (int)$p['amount'] . ' coins added';
    } else {
        wallet_credit($me['id'], 0, (float)$p['amount'], 'bonus', 'Promo Code', "$label ($code)");
        $msg = '₹' . (float)$p['amount'] . ' bonus added to your wallet';
    }
    json_out(['ok' => true, 'message' => $msg]);
}

/* ================= referrals ================= */

/** POST /app/referral/apply {code} : a new user enters a friend's code. */
function h_app_referral_apply(): void
{
    $me = app_auth('user');
    $u = $me['row'];
    if ($u['referred_by']) fail('You have already used a referral code');
    if (strtotime($u['created_at']) < time() - (int)eng('referral_window_days') * 86400) fail('Referral codes can be used only by new accounts');
    $code = strtoupper(trim((string)(body()['code'] ?? '')));
    $ref = $code !== '' ? q('SELECT id, name FROM app_users WHERE referral_code = ?', [$code])->fetch() : null;
    if (!$ref) fail('This referral code is not valid');
    if ((int)$ref['id'] === $me['id']) fail('You cannot use your own code');
    q('UPDATE app_users SET referred_by = ? WHERE id = ? AND referred_by IS NULL', [$ref['id'], $me['id']]);
    log_activity('user', $me['id'], 'referral_applied', 'Code ' . $code);
    json_out(['ok' => true, 'message' => 'Code applied! You and ' . ($ref['name'] ?: 'your friend') . ' get rewards after your first recharge.']);
}

/** Pays both sides of a referral after the new user's first successful recharge (called from apply_payment). */
function referral_check_reward(int $userId): void
{
    try {
        $u = q('SELECT id, name, referred_by, referral_rewarded FROM app_users WHERE id = ?', [$userId])->fetch();
        if (!$u || !$u['referred_by'] || $u['referral_rewarded']) return;
        if (!q('UPDATE app_users SET referral_rewarded = 1 WHERE id = ? AND referral_rewarded = 0', [$userId])->rowCount()) return;
        $rid = (int)$u['referred_by'];
        $you = (float)eng('referral_bonus');
        $friend = (float)eng('referee_bonus');
        if ($you > 0) wallet_credit($rid, 0, $you, 'bonus', 'Referral Reward', ($u['name'] ?: 'A friend') . ' joined with your code');
        award_coins($rid, (int)eng('referral_coins'), 'referral', 'Friend joined: ' . ($u['name'] ?: 'new user'), "referral:$userId");
        if ($friend > 0) wallet_credit($userId, 0, $friend, 'bonus', 'Welcome Referral Bonus', 'For joining with a friend\'s code');
        notify_event('referral_reward', 'user', $rid, ['friend' => $u['name'] ?: 'Your friend', 'amount' => number_format($you), 'coins' => eng('referral_coins')], ['data' => ['type' => 'rewards']]);
        evaluate_badges($rid);
    } catch (Throwable $e) {
        error_log('referral_check_reward: ' . $e->getMessage());
    }
}

/* ================= interests & consent ================= */

const INTERESTS = [
    'love' => ['Love & relationships', ['Love & Relationship']], 'marriage' => ['Marriage', ['Marriage', 'Kundli Matching']], 'career' => ['Career & job', ['Career']],
    'finance' => ['Money & business', ['Finance']], 'health' => ['Health', ['Health']], 'education' => ['Education', ['Education']], 'family' => ['Children & family', ['Child']],
    'property' => ['Property & vastu', ['Property', 'Vastu']], 'spiritual' => ['Spiritual growth', ['Spiritual', 'Remedies']], 'tarot' => ['Tarot', ['Tarot']],
    'numerology' => ['Numerology', ['Numerology', 'Name Correction']], 'legal' => ['Legal matters', ['Legal']],
];

function h_app_interests(): void
{
    $me = app_auth('user');
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        $b = body();
        $keys = array_values(array_intersect(array_keys(INTERESTS), (array)($b['interests'] ?? [])));
        q('UPDATE app_users SET interests = ?, personalize = ? WHERE id = ?', [json_encode($keys), !isset($b['personalize']) || !empty($b['personalize']) ? 1 : 0, $me['id']]);
        $me['row'] = q('SELECT * FROM app_users WHERE id = ?', [$me['id']])->fetch();
    }
    json_out(['options' => array_map(fn($k, $v) => ['key' => $k, 'label' => $v[0]], array_keys(INTERESTS), INTERESTS),
        'interests' => json_list($me['row']['interests'] ?? null), 'personalize' => (bool)($me['row']['personalize'] ?? 1)]);
}

/** Skills matching the user's interests (for recommended astrologers), when they allowed personalisation. */
function interest_skills(array $user): array
{
    if (empty($user['personalize'])) return [];
    $skills = [];
    foreach (json_list($user['interests'] ?? null) as $k) $skills = array_merge($skills, INTERESTS[$k][1] ?? []);
    return array_values(array_unique($skills));
}

/* ================= feedback, surveys, announcements ================= */

/** POST /app/feedback {rating, message, context} */
function h_app_feedback(): void
{
    $me = app_auth();
    rate_limit('feedback:' . $me['role'] . ':' . $me['id'], 5, 86400, 'Thank you! You have already sent feedback several times today.');
    $b = body();
    $rating = isset($b['rating']) ? max(1, min(5, (int)$b['rating'])) : null;
    $msg = trim((string)($b['message'] ?? ''));
    if (!$rating && $msg === '') fail('Give a rating or write a message');
    q('INSERT INTO app_feedback (owner_type, owner_id, rating, message, context) VALUES (?, ?, ?, ?, ?)', [$me['role'], $me['id'], $rating, mb_substr($msg, 0, 3000) ?: null, str_in($b, 'context', 60)]);
    json_out(['ok' => true, 'message' => 'Thank you for your feedback! 🙏'], 201);
}

/** "type | question | a, b, c" per line → [{type, question, options}] */
function survey_questions(string $text): array
{
    $out = [];
    foreach (preg_split('/\r?\n/', trim($text)) as $i => $line) {
        $parts = array_map('trim', explode('|', $line));
        if (count($parts) < 2 || $parts[1] === '') continue;
        $type = in_array(strtolower($parts[0]), ['choice', 'multi', 'rating', 'text'], true) ? strtolower($parts[0]) : 'text';
        $opts = isset($parts[2]) ? array_values(array_filter(array_map('trim', explode(',', $parts[2])), 'strlen')) : [];
        if (in_array($type, ['choice', 'multi'], true) && count($opts) < 2) $type = 'text';
        $out[] = ['index' => count($out), 'type' => $type, 'question' => $parts[1], 'options' => $opts];
    }
    return $out;
}

function pending_surveys(array $me): array
{
    if ($me['role'] === 'guest') return [];
    $aud = $me['role'] === 'astrologer' ? 'astrologers' : 'users';
    $rows = q("SELECT * FROM surveys s WHERE s.is_active = 1 AND s.audience = ? AND (s.starts_on IS NULL OR s.starts_on <= CURDATE()) AND (s.ends_on IS NULL OR s.ends_on >= CURDATE())
               AND NOT EXISTS (SELECT 1 FROM survey_responses r WHERE r.survey_id = s.id AND r.owner_type = ? AND r.owner_id = ?) ORDER BY s.id DESC", [$aud, $me['role'], $me['id']])->fetchAll();
    return array_map(fn($s) => ['id' => (int)$s['id'], 'title' => $s['title'], 'description' => $s['description'], 'reward_coins' => (int)$s['reward_coins'],
        'questions' => survey_questions($s['questions'])], $rows);
}

function h_app_surveys(): void
{
    json_out(['items' => pending_surveys(app_auth())]);
}

/** POST /app/surveys/{id} {answers: {index: value}} */
function h_app_survey_answer(string $id): void
{
    $me = app_auth();
    $s = array_values(array_filter(pending_surveys($me), fn($x) => $x['id'] === (int)$id))[0] ?? null;
    if (!$s) fail('This survey is closed or already answered', 404);
    $answers = (array)(body()['answers'] ?? []);
    $clean = [];
    foreach ($s['questions'] as $q) {
        $a = $answers[$q['index']] ?? $answers[(string)$q['index']] ?? null;
        $clean[$q['index']] = match ($q['type']) {
            'choice' => in_array($a, $q['options'], true) ? $a : null,
            'multi' => array_values(array_intersect($q['options'], (array)$a)),
            'rating' => $a !== null ? max(1, min(5, (int)$a)) : null,
            default => $a !== null ? mb_substr(trim((string)$a), 0, 1000) : null,
        };
    }
    if (!array_filter($clean, fn($v) => $v !== null && $v !== [] && $v !== '')) fail('Please answer at least one question');
    q('INSERT IGNORE INTO survey_responses (survey_id, owner_type, owner_id, answers) VALUES (?, ?, ?, ?)', [$s['id'], $me['role'], $me['id'], json_encode($clean, JSON_UNESCAPED_UNICODE)]);
    if ($me['role'] === 'user' && $s['reward_coins'] > 0) award_coins($me['id'], $s['reward_coins'], 'survey', 'Survey: ' . $s['title'], "survey:{$s['id']}:{$me['id']}");
    json_out(['ok' => true, 'coins' => $me['role'] === 'user' ? $s['reward_coins'] : 0]);
}

function announcements_for(array $me): array
{
    $aud = $me['role'] === 'astrologer' ? 'astrologers' : 'users';
    $rows = q("SELECT * FROM announcements a WHERE a.is_active = 1 AND a.audience IN (?, 'all') AND (a.starts_on IS NULL OR a.starts_on <= CURDATE()) AND (a.ends_on IS NULL OR a.ends_on >= CURDATE())
               AND NOT EXISTS (SELECT 1 FROM announcement_seen s WHERE s.announcement_id = a.id AND s.owner_type = ? AND s.owner_id = ?) ORDER BY a.id DESC LIMIT 5",
        [$aud, $me['role'] === 'astrologer' ? 'astrologer' : 'user', (int)$me['id']])->fetchAll();
    return array_map(fn($a) => ['id' => (int)$a['id'], 'title' => $a['title'], 'body' => $a['body'], 'image' => $a['image'], 'link' => $a['link'], 'style' => $a['style']], $rows);
}

function h_app_announcements(): void
{
    json_out(['items' => announcements_for(app_viewer())]);
}

/** POST /app/announcements/{id}/dismiss */
function h_app_dismiss_announcement(string $id): void
{
    $me = app_auth();
    q('INSERT IGNORE INTO announcement_seen (announcement_id, owner_type, owner_id, dismissed_at) VALUES (?, ?, ?, NOW())', [(int)$id, $me['role'], $me['id']]);
    json_out(['ok' => true]);
}

/* ================= hooks from the rest of the API ================= */

/** Completed consultation → coins + badges (called from finish_consultation). */
function engage_after_consultation(array $c): void
{
    try {
        award_coins((int)$c['user_id'], (int)eng('coin_consult'), 'consultation', ucfirst((string)$c['type']) . ' consultation', 'consult:' . $c['id']);
        evaluate_badges((int)$c['user_id']);
    } catch (Throwable $e) {
        error_log('engage_after_consultation: ' . $e->getMessage());
    }
}

function engage_after_order(int $userId, int $orderId, string $code): void
{
    award_coins($userId, (int)eng('coin_order'), 'order', "Order $code", "order:$orderId");
    evaluate_badges($userId);
}

function engage_after_review(int $userId, int $consultationId): void
{
    award_coins($userId, (int)eng('coin_review'), 'review', 'Reviewed an astrologer', "review:$consultationId");
    evaluate_badges($userId);
}

/* ================= daily automatic messages (from cron) ================= */

/** Festival greetings, vrat reminders for tomorrow, anniversaries, daily inspiration, re-engagement. Runs once a day. */
function engage_daily(): array
{
    $today = date('Y-m-d');
    $out = ['festival' => 0, 'vrat' => 0, 'anniversary' => 0, 'inspiration' => 0, 'reengage' => 0];
    $users = fn(string $extra = '', array $args = []) => q("SELECT id FROM app_users WHERE status = 'active' $extra", $args)->fetchAll(PDO::FETCH_COLUMN);

    if (eng('festival_greetings') === '1') {
        foreach (q("SELECT * FROM festivals WHERE is_active = 1 AND date = ? AND greeting IS NOT NULL AND greeting <> ''", [$today])->fetchAll() as $f) {
            foreach ($users() as $uid) {
                notify_event('festival_greeting', 'user', (int)$uid, ['festival' => $f['name'], 'greeting' => $f['greeting']],
                    ['dedupe' => "fest:{$f['id']}:$uid", 'image' => $f['image'] ? notify_base_url() . '/' . ltrim($f['image'], '/') : null, 'data' => ['type' => 'calendar']]);
                $out['festival']++;
            }
        }
    }
    if (eng('vrat_reminders') === '1') {
        $tomorrow = date('Y-m-d', strtotime('+1 day'));
        $p = panchang_for($tomorrow, (float)eng('panchang_lat'), (float)eng('panchang_lon'), (float)eng('panchang_tz'), false);
        $adminVrats = q("SELECT name, description FROM festivals WHERE is_active = 1 AND type = 'vrat' AND date = ?", [$tomorrow])->fetchAll();
        foreach ($p['vrats'] as $v) {
            foreach ($users("AND vrat_follows LIKE ?", ['%"' . $v['key'] . '"%']) as $uid) {
                notify_event('vrat_reminder', 'user', (int)$uid, ['vrat' => $v['name'], 'note' => $v['note'], 'when' => 'tomorrow'], ['dedupe' => "vrat:$tomorrow:{$v['key']}:$uid", 'data' => ['type' => 'calendar']]);
                $out['vrat']++;
            }
        }
        foreach ($adminVrats as $v) {
            foreach ($users("AND vrat_follows IS NOT NULL AND vrat_follows <> '[]'") as $uid) {
                notify_event('vrat_reminder', 'user', (int)$uid, ['vrat' => $v['name'], 'note' => (string)$v['description'], 'when' => 'tomorrow'],
                    ['dedupe' => "vrat:$tomorrow:" . md5($v['name']) . ":$uid", 'data' => ['type' => 'calendar']]);
                $out['vrat']++;
            }
        }
    }
    if (eng('anniversary_on') === '1') {
        foreach ($users('AND anniversary_date IS NOT NULL AND DATE_FORMAT(anniversary_date, "%m-%d") = ?', [date('m-d')]) as $uid) {
            notify_event('anniversary', 'user', (int)$uid, [], ['dedupe' => 'anniv:' . date('Y') . ":$uid", 'data' => ['type' => 'horoscope']]);
            $out['anniversary']++;
        }
    }
    if (eng('inspiration_push') === '1') {
        $insp = daily_inspiration();
        if ($insp['quote']) {
            foreach ($users() as $uid) {
                notify_event('daily_inspiration', 'user', (int)$uid, ['quote' => $insp['quote']['text'], 'author' => $insp['quote']['author'] ?? '', 'mantra' => $insp['mantra']['title'] ?? ''],
                    ['dedupe' => "insp:$today:$uid", 'data' => ['type' => 'today']]);
                $out['inspiration']++;
            }
        }
    }
    if (eng('reengage_on') === '1') {
        $days = max(1, (int)eng('reengage_days'));
        $every = max(1, (int)eng('reengage_every_days'));
        $rows = q("SELECT u.id FROM app_users u WHERE u.status = 'active' AND COALESCE(u.last_seen_at, u.created_at) < DATE_SUB(NOW(), INTERVAL ? DAY)
                   AND NOT EXISTS (SELECT 1 FROM notification_log l WHERE l.owner_type = 'user' AND l.owner_id = u.id AND l.event_key = 'reengage' AND l.created_at > DATE_SUB(NOW(), INTERVAL ? DAY))
                   LIMIT 2000", [$days, $every])->fetchAll(PDO::FETCH_COLUMN);
        foreach ($rows as $uid) {
            notify_event('reengage', 'user', (int)$uid, ['title' => eng('reengage_title'), 'message' => eng('reengage_body')], ['dedupe' => "reengage:$today:$uid", 'data' => ['type' => 'today']]);
            $out['reengage']++;
        }
    }
    return $out;
}

/** Evening reminder for people whose streak breaks if they do not check in today. */
function engage_streak_reminders(): int
{
    if (eng('streak_reminder') !== '1') return 0;
    $n = 0;
    $rows = q("SELECT c.user_id, c.streak FROM user_checkins c WHERE c.day = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND c.streak >= 2
               AND NOT EXISTS (SELECT 1 FROM user_checkins t WHERE t.user_id = c.user_id AND t.day = CURDATE())")->fetchAll();
    foreach ($rows as $r) {
        notify_event('streak_reminder', 'user', (int)$r['user_id'], ['streak' => $r['streak']], ['dedupe' => 'streak:' . date('Y-m-d') . ':' . $r['user_id'], 'data' => ['type' => 'today']]);
        $n++;
    }
    return $n;
}

/* ================= admin: engagement page ================= */

function h_admin_engage_overview(): void
{
    require_admin();
    $v = fn(string $sql, array $a = []) => (float)q($sql, $a)->fetchColumn();
    $badgeCounts = q('SELECT badge, COUNT(*) n FROM user_badges GROUP BY badge')->fetchAll(PDO::FETCH_KEY_PAIR);
    json_out([
        'checkins' => ['today' => (int)$v('SELECT COUNT(*) FROM user_checkins WHERE day = CURDATE()'),
            'last_7_days' => (int)$v('SELECT COUNT(DISTINCT user_id) FROM user_checkins WHERE day >= DATE_SUB(CURDATE(), INTERVAL 6 DAY)'),
            'avg_streak' => round($v('SELECT COALESCE(AVG(streak),0) FROM user_checkins WHERE day = CURDATE()'), 1),
            'best_streak' => (int)$v('SELECT COALESCE(MAX(streak),0) FROM user_checkins')],
        'top_streaks' => q("SELECT u.id, u.name, c.streak FROM user_checkins c JOIN app_users u ON u.id = c.user_id WHERE c.day >= DATE_SUB(CURDATE(), INTERVAL 1 DAY)
                            ORDER BY c.streak DESC LIMIT 10")->fetchAll(),
        'coins' => ['issued' => (int)$v('SELECT COALESCE(SUM(amount),0) FROM coin_txns WHERE amount > 0'), 'redeemed' => (int)-$v('SELECT COALESCE(SUM(amount),0) FROM coin_txns WHERE amount < 0'),
            'outstanding' => (int)$v('SELECT COALESCE(SUM(coins),0) FROM app_users'), 'by_reason' => q('SELECT reason, SUM(amount) total, COUNT(*) n FROM coin_txns GROUP BY reason ORDER BY total DESC')->fetchAll()],
        'badges' => array_map(fn($k, $b) => ['key' => $k, 'name' => $b[0], 'how' => $b[1], 'count' => (int)($badgeCounts[$k] ?? 0)], array_keys(BADGES), BADGES),
        'referrals' => ['applied' => (int)$v('SELECT COUNT(*) FROM app_users WHERE referred_by IS NOT NULL'), 'rewarded' => (int)$v('SELECT COUNT(*) FROM app_users WHERE referral_rewarded = 1'),
            'top' => q('SELECT r.id, r.name, COUNT(*) invited, SUM(u.referral_rewarded) rewarded FROM app_users u JOIN app_users r ON r.id = u.referred_by GROUP BY r.id ORDER BY invited DESC LIMIT 10')->fetchAll()],
        'promos' => q('SELECT code, title, reward, amount, used_count, max_uses, ends_on, is_active FROM promo_codes ORDER BY id DESC LIMIT 20')->fetchAll(),
        'feedback' => ['count' => (int)$v('SELECT COUNT(*) FROM app_feedback'), 'new' => (int)$v("SELECT COUNT(*) FROM app_feedback WHERE status = 'new'"),
            'avg_rating' => round($v('SELECT COALESCE(AVG(rating),0) FROM app_feedback WHERE rating IS NOT NULL'), 2),
            'by_rating' => q('SELECT rating, COUNT(*) n FROM app_feedback WHERE rating IS NOT NULL GROUP BY rating ORDER BY rating DESC')->fetchAll(PDO::FETCH_KEY_PAIR)],
        'interests' => (function () {
            $c = array_fill_keys(array_keys(INTERESTS), 0);
            foreach (q('SELECT interests FROM app_users WHERE interests IS NOT NULL')->fetchAll(PDO::FETCH_COLUMN) as $j) foreach (json_list($j) as $k) if (isset($c[$k])) $c[$k]++;
            return array_map(fn($k) => ['key' => $k, 'label' => INTERESTS[$k][0], 'users' => $c[$k]], array_keys($c));
        })(),
        'personalize_off' => (int)$v('SELECT COUNT(*) FROM app_users WHERE personalize = 0'),
        'vrat_followers' => (int)$v("SELECT COUNT(*) FROM app_users WHERE vrat_follows IS NOT NULL AND vrat_follows <> '[]'"),
    ]);
}

function h_admin_feedback(): void
{
    require_admin();
    $where = !empty($_GET['status']) ? 'WHERE f.status = ?' : '';
    $rows = q("SELECT f.*, COALESCE(u.name, a.name) person FROM app_feedback f LEFT JOIN app_users u ON f.owner_type = 'user' AND u.id = f.owner_id
               LEFT JOIN astrologers a ON f.owner_type = 'astrologer' AND a.id = f.owner_id $where ORDER BY f.id DESC LIMIT 200", $where ? [$_GET['status']] : [])->fetchAll();
    json_out(['items' => array_map(fn($f) => ['id' => (int)$f['id'], 'person' => $f['person'] ?: 'Deleted account', 'owner_type' => $f['owner_type'], 'owner_id' => (int)$f['owner_id'],
        'rating' => $f['rating'] !== null ? (int)$f['rating'] : null, 'message' => $f['message'], 'context' => $f['context'], 'status' => $f['status'], 'created_at' => iso($f['created_at'])], $rows)]);
}

function h_admin_feedback_update(string $id): void
{
    require_admin();
    $s = body()['status'] ?? '';
    if (!in_array($s, ['new', 'read', 'done'], true)) fail('Invalid status');
    q('UPDATE app_feedback SET status = ? WHERE id = ?', [$s, (int)$id]);
    json_out(['ok' => true]);
}

/** GET /admin/engage/surveys : every survey with tallies per question. */
function h_admin_survey_results(): void
{
    require_admin();
    $out = [];
    foreach (q('SELECT * FROM surveys ORDER BY id DESC LIMIT 50')->fetchAll() as $s) {
        $qs = survey_questions($s['questions']);
        $resp = q('SELECT answers FROM survey_responses WHERE survey_id = ?', [$s['id']])->fetchAll(PDO::FETCH_COLUMN);
        foreach ($qs as &$qq) {
            $vals = array_map(fn($r) => (json_decode($r, true) ?: [])[$qq['index']] ?? null, $resp);
            $vals = array_filter($vals, fn($x) => $x !== null && $x !== '' && $x !== []);
            if ($qq['type'] === 'choice' || $qq['type'] === 'multi') {
                $t = array_fill_keys($qq['options'], 0);
                foreach ($vals as $x) foreach ((array)$x as $o) if (isset($t[$o])) $t[$o]++;
                $qq['tally'] = array_map(fn($k, $n) => ['option' => $k, 'count' => $n], array_keys($t), $t);
            } elseif ($qq['type'] === 'rating') {
                $qq['average'] = $vals ? round(array_sum($vals) / count($vals), 2) : null;
                $qq['tally'] = array_map(fn($r) => ['option' => "$r ★", 'count' => count(array_filter($vals, fn($x) => (int)$x === $r))], [5, 4, 3, 2, 1]);
            } else {
                $qq['answers'] = array_slice(array_values($vals), 0, 50);
            }
            $qq['answered'] = count($vals);
        }
        unset($qq);
        $out[] = ['id' => (int)$s['id'], 'title' => $s['title'], 'audience' => $s['audience'], 'is_active' => (bool)$s['is_active'], 'starts_on' => $s['starts_on'], 'ends_on' => $s['ends_on'],
            'reward_coins' => (int)$s['reward_coins'], 'responses' => count($resp), 'questions' => $qs];
    }
    json_out(['items' => $out]);
}

function h_admin_engage_settings(): void
{
    require_admin();
    $s = all_settings();
    $out = [];
    foreach (ENGAGE_DEFAULTS as $k => $d) $out[$k] = ($s[$k] ?? '') !== '' ? $s[$k] : $d;
    json_out($out);
}

function h_admin_engage_save_settings(): void
{
    require_admin();
    $b = body();
    $writes = [];
    foreach (ENGAGE_DEFAULTS as $k => $d) {
        if (!array_key_exists($k, $b)) continue;
        $v = trim((string)$b[$k]);
        if (in_array($k, ['reengage_on', 'inspiration_push', 'festival_greetings', 'vrat_reminders', 'anniversary_on', 'streak_reminder'], true)) $v = in_array($v, ['1', 'true', 'on'], true) ? '1' : '0';
        elseif (in_array($k, ['reengage_title', 'reengage_body', 'panchang_city'], true)) { if ($v === '') fail('Fill in the re-engagement message and Panchang city'); }
        elseif ($k === 'streak_reminder_time') { if (!preg_match('/^\d{2}:\d{2}$/', $v)) fail('Time must look like 19:00'); }
        elseif (in_array($k, ['panchang_lat', 'panchang_lon', 'panchang_tz'], true)) { if (!is_numeric($v)) fail('Latitude, longitude and time zone must be numbers'); }
        else { if (!is_numeric($v) || (float)$v < 0) fail('Coin and day values must be 0 or more'); $v = (string)(0 + $v); }
        $writes[$k] = mb_substr($v, 0, 500);
    }
    if (isset($writes['coins_per_rupee']) && (int)$writes['coins_per_rupee'] < 1) fail('Coins per ₹1 must be at least 1');
    foreach ($writes as $k => $v) set_setting($k, $v);
    h_admin_engage_settings();
}
