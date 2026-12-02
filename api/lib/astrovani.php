<?php
declare(strict_types=1);

/*
 * Astrovani features for the user app and pandit app:
 * OTP login & onboarding, wallet + payments, offers, appointments, spiritual store
 * (cart, wishlist, addresses, coupons, orders), refunds, notifications, support,
 * and the pandit side (registration, verification, earnings, payouts, availability).
 */

/* ================= helpers ================= */

function gen_code(string $prefix): string
{
    return $prefix . date('Ymd') . strtoupper(substr(bin2hex(random_bytes(3)), 0, 5));
}

function now_sql(): string
{
    return date('Y-m-d H:i:s');
}

function notify(string $ownerType, ?int $ownerId, string $title, ?string $body = null, string $kind = 'info'): void
{
    q('INSERT INTO notifications (owner_type, owner_id, title, body, kind, created_at) VALUES (?, ?, ?, ?, ?, ?)',
        [$ownerType, $ownerId, mb_substr($title, 0, 160), $body ? mb_substr($body, 0, 500) : null, $kind, now_sql()]);
}

function astro_rate(array $astro, string $type): float
{
    return (float)match ($type) {
        'chat' => $astro['chat_rate'],
        'audio' => ($astro['audio_rate'] ?? 0) > 0 ? $astro['audio_rate'] : $astro['chat_rate'],
        default => $astro['call_rate'],
    };
}

function commission_for(int $astroId): float
{
    $own = q('SELECT commission_percent FROM astrologers WHERE id = ?', [$astroId])->fetchColumn();
    return $own !== null && $own !== false ? (float)$own : (float)app_setting('commission_percent', '30');
}

function astro_sort(string $sort): string
{
    return match ($sort) {
        'price_low' => 'a.chat_rate ASC, a.rating DESC',
        'price_high' => 'a.chat_rate DESC',
        'rating' => 'a.rating DESC, a.rating_count DESC',
        'experience' => 'a.experience_years DESC',
        'popular' => 'a.total_consultations DESC',
        'newest' => 'a.created_at DESC, a.id DESC',
        default => 'online_now DESC, busy ASC, a.sort_order ASC, a.rating DESC, a.id DESC',
    };
}

/** Adds money to a user's wallet and logs it. */
function wallet_credit(int $userId, float $main, float $bonus, string $kind, string $title, ?string $subtitle = null,
                       ?string $refType = null, ?int $refId = null, ?int $paymentId = null): int
{
    q('UPDATE app_users SET wallet_balance = wallet_balance + ?, bonus_balance = bonus_balance + ? WHERE id = ?', [$main, $bonus, $userId]);
    return wallet_log($userId, 'credit', $main, $bonus, $kind, $title, $subtitle, $refType, $refId, $paymentId);
}

/** Takes money from a user's wallet (bonus balance is used first). Returns false when the balance is too low. */
function wallet_debit(int $userId, float $amount, string $kind, string $title, ?string $subtitle = null,
                      ?string $refType = null, ?int $refId = null, bool $allowPartial = true): bool
{
    $u = q('SELECT wallet_balance, bonus_balance FROM app_users WHERE id = ? FOR UPDATE', [$userId])->fetch();
    $bonusUse = min((float)$u['bonus_balance'], $amount);
    $mainUse = min((float)$u['wallet_balance'], $amount - $bonusUse);
    if (!$allowPartial && $bonusUse + $mainUse + 0.001 < $amount) return false;
    q('UPDATE app_users SET wallet_balance = wallet_balance - ?, bonus_balance = bonus_balance - ? WHERE id = ?', [$mainUse, $bonusUse, $userId]);
    wallet_log($userId, 'debit', $mainUse, $bonusUse, $kind, $title, $subtitle, $refType, $refId, null);
    return true;
}

function wallet_log(int $userId, string $dir, float $main, float $bonus, string $kind, string $title, ?string $subtitle,
                    ?string $refType, ?int $refId, ?int $paymentId): int
{
    $bal = q('SELECT wallet_balance + bonus_balance FROM app_users WHERE id = ?', [$userId])->fetchColumn();
    q('INSERT INTO wallet_transactions (user_id, txn_code, kind, direction, amount, bonus_amount, title, subtitle, ref_type, ref_id, payment_id, status, balance_after, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, \'success\', ?, ?)',
        [$userId, gen_code('TXN'), $kind, $dir, round($main, 2), round($bonus, 2), mb_substr($title, 0, 160), $subtitle, $refType, $refId, $paymentId, $bal, now_sql()]);
    return (int)db()->lastInsertId();
}

function txn_public(array $t): array
{
    return [
        'id' => (int)$t['id'], 'code' => $t['txn_code'], 'kind' => $t['kind'], 'direction' => $t['direction'],
        'amount' => round((float)$t['amount'] + (float)$t['bonus_amount'], 2), 'main_amount' => (float)$t['amount'], 'bonus_amount' => (float)$t['bonus_amount'],
        'title' => $t['title'], 'subtitle' => $t['subtitle'], 'ref_type' => $t['ref_type'], 'ref_id' => $t['ref_id'] ? (int)$t['ref_id'] : null,
        'status' => $t['status'], 'balance_after' => $t['balance_after'] !== null ? (float)$t['balance_after'] : null, 'created_at' => iso($t['created_at']),
    ];
}

function astrovani_config(): array
{
    $s = all_settings();
    return [
        'payment_gateway' => $s['payment_gateway'] ?? 'test',
        'min_recharge' => (float)($s['min_recharge'] ?? 100),
        'shipping_charge' => (float)($s['shipping_charge'] ?? 99),
        'free_shipping_above' => (float)($s['free_shipping_above'] ?? 3300),
        'cod_max_amount' => (float)($s['cod_max_amount'] ?? 10000),
        'min_withdrawal' => (float)($s['min_withdrawal'] ?? 500),
        'consult_categories' => consult_categories(),
    ];
}

/** Category tiles used by the user app (home + "Astrology Categories"); each maps to an astrologer skill. */
const CONSULT_CATEGORIES = [
    ['key' => 'love', 'label' => 'Love & Relationship', 'skill' => 'Love & Relationship', 'desc' => 'Get guidance for love, marriage and relationships.'],
    ['key' => 'career', 'label' => 'Career & Job', 'skill' => 'Career', 'desc' => 'Find the right career path and achieve professional growth.'],
    ['key' => 'health', 'label' => 'Health & Wellness', 'skill' => 'Health', 'desc' => 'Get astrology solutions for better health and a balanced life.'],
    ['key' => 'marriage', 'label' => 'Marriage & Family', 'skill' => 'Marriage', 'desc' => 'Get advice for marriage, family harmony and compatibility.'],
    ['key' => 'finance', 'label' => 'Finance & Wealth', 'skill' => 'Finance', 'desc' => 'Attract prosperity and financial stability.'],
    ['key' => 'child', 'label' => 'Child & Parenthood', 'skill' => 'Child', 'desc' => 'Guidance for child birth, education and bright future.'],
    ['key' => 'education', 'label' => 'Education', 'skill' => 'Education', 'desc' => 'Make the right study choices and achieve academic success.'],
    ['key' => 'property', 'label' => 'Property & Real Estate', 'skill' => 'Property', 'desc' => 'Get insights for buying property, home and vehicle.'],
    ['key' => 'legal', 'label' => 'Legal Matters', 'skill' => 'Legal', 'desc' => 'Find solutions for legal issues and disputes.'],
    ['key' => 'spiritual', 'label' => 'Spiritual Growth', 'skill' => 'Spiritual', 'desc' => 'Discover your spiritual path and inner peace.'],
    ['key' => 'kundli', 'label' => 'Kundli & Horoscope', 'skill' => 'Vedic', 'desc' => 'Detailed Kundli analysis and personalized predictions.'],
    ['key' => 'numerology', 'label' => 'Numerology', 'skill' => 'Numerology', 'desc' => 'Discover the power of numbers and your lucky digits.'],
    ['key' => 'vastu', 'label' => 'Vastu Shastra', 'skill' => 'Vastu', 'desc' => 'Create positive energy in your home and workplace.'],
    ['key' => 'remedies', 'label' => 'Remedies & Pooja', 'skill' => 'Remedies', 'desc' => 'Get effective remedies, mantra and pooja guidance.'],
];

/* ================= OTP login & onboarding ================= */

function normalize_phone(string $raw): string
{
    $p = preg_replace('/\D/', '', $raw);
    if (strlen($p) === 12 && str_starts_with($p, '91')) $p = substr($p, 2);
    return $p;
}

function send_sms_otp(string $phone, string $code): bool
{
    $sms = cfg('sms') ?: [];
    $url = app_setting('sms_api_url') ?: ($sms['url'] ?? '');
    if ($url === '') return false;
    $url = str_replace(['{phone}', '{otp}'], [rawurlencode($phone), rawurlencode($code)], $url);
    $ctx = stream_context_create(['http' => ['timeout' => 8, 'ignore_errors' => true]]);
    return @file_get_contents($url, false, $ctx) !== false;
}

function h_otp_send(): void
{
    $b = body();
    require_login_method(($b['role'] ?? 'user') === 'astrologer' ? 'astrologer' : 'user', 'mobile');
    $phone = normalize_phone((string)($b['phone'] ?? ''));
    if (strlen($phone) < 10 || strlen($phone) > 13) fail('Please enter a valid mobile number');
    $last = q('SELECT created_at FROM otp_codes WHERE phone = ? ORDER BY id DESC LIMIT 1', [$phone])->fetchColumn();
    if ($last && strtotime($last) > time() - 25) fail('Please wait a few seconds before requesting a new OTP');
    rate_limit('otp:phone:' . $phone, 5, 3600, 'Too many OTP requests for this number. Please try again in an hour.');
    rate_limit('otp:ip:' . client_ip(), 20, 3600, 'Too many OTP requests. Please try again later.');

    $code = (string)random_int(100000, 999999);
    q('DELETE FROM otp_codes WHERE phone = ? OR expires_at < NOW()', [$phone]);
    q('INSERT INTO otp_codes (phone, code_hash, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 10 MINUTE))', [$phone, hash('sha256', $phone . $code)]);
    $sent = send_login_otp($phone, $code);

    $out = ['ok' => true, 'phone' => $phone, 'resend_after' => 30, 'channel' => login_setting('otp_channel')];
    // The code is shown in the app only in OTP test mode (Admin → Security) or debug — never on a live server.
    if (otp_test_mode()) {
        $out['dev_otp'] = $code;
    } elseif (!$sent) {
        q('DELETE FROM otp_codes WHERE phone = ?', [$phone]);
        fail('We could not send the OTP right now. Please try again in a minute or log in with email.', 503);
    }
    json_out($out);
}

function h_otp_verify(): void
{
    rate_limit('otpv:ip:' . client_ip(), 30, 600, 'Too many attempts. Please wait 10 minutes and try again.');
    $b = body();
    $phone = normalize_phone((string)($b['phone'] ?? ''));
    $code = preg_replace('/\D/', '', (string)($b['otp'] ?? ''));
    $role = ($b['role'] ?? 'user') === 'astrologer' ? 'astrologer' : 'user';
    require_login_method($role, 'mobile');
    $row = q('SELECT * FROM otp_codes WHERE phone = ? AND expires_at > NOW() ORDER BY id DESC LIMIT 1', [$phone])->fetch();
    if (!$row) fail('OTP expired. Please request a new one.');
    if ((int)$row['attempts'] >= 5) fail('Too many wrong attempts. Please request a new OTP.');
    if (!hash_equals($row['code_hash'], hash('sha256', $phone . $code))) {
        q('UPDATE otp_codes SET attempts = attempts + 1 WHERE id = ?', [$row['id']]);
        fail('Incorrect OTP, please try again');
    }
    q('DELETE FROM otp_codes WHERE phone = ?', [$phone]);

    $isNew = false;
    if ($role === 'astrologer') {
        $acc = q("SELECT * FROM astrologers WHERE phone IN (?, ?) LIMIT 1", [$phone, '+91' . $phone])->fetch();
        if (!$acc) json_out(['registered' => false, 'phone' => $phone]);
    } else {
        $acc = q("SELECT * FROM app_users WHERE phone IN (?, ?) LIMIT 1", [$phone, '+91' . $phone])->fetch();
        if (!$acc) {
            q('INSERT INTO app_users (name, phone, password_hash, referral_code) VALUES (?, ?, ?, ?)',
                ['', $phone, password_hash(bin2hex(random_bytes(16)), PASSWORD_DEFAULT), new_referral_code()]);
            $acc = q('SELECT * FROM app_users WHERE id = ?', [(int)db()->lastInsertId()])->fetch();
            $isNew = true;
        }
        if ($acc['status'] === 'blocked') fail('Your account has been blocked. Please contact support.', 403);
    }
    if ($isNew) notify_event('welcome', 'user', (int)$acc['id'], [], ['dedupe' => 'welcome:u:' . $acc['id']]);
    json_out(['registered' => true, 'is_new' => $isNew, 'token' => issue_app_token($role, (int)$acc['id'])] + account_payload($role, $acc));
}

/** Birth details, language, notification choice and terms acceptance (onboarding steps). */
function h_app_onboard(): void
{
    $me = app_auth('user');
    $b = body();
    $u = $me['row'];
    $sets = [];
    $args = [];
    $put = function (string $col, $val) use (&$sets, &$args) {
        $sets[] = "$col = ?";
        $args[] = $val;
    };
    if (($v = str_in($b, 'name', 120)) !== null) $put('name', $v);
    if (($v = str_in($b, 'gender', 20)) !== null) $put('gender', $v);
    if (($v = str_in($b, 'birth_date', 10)) !== null && preg_match('/^\d{4}-\d{2}-\d{2}$/', $v)) $put('birth_date', $v);
    if (($v = str_in($b, 'birth_time', 8)) !== null && preg_match('/^\d{2}:\d{2}/', $v)) $put('birth_time', $v);
    if (($v = str_in($b, 'birth_place', 150)) !== null) $put('birth_place', $v);
    if (array_key_exists('anniversary_date', $b)) $put('anniversary_date', preg_match('/^\d{4}-\d{2}-\d{2}$/', (string)$b['anniversary_date']) ? $b['anniversary_date'] : null);
    if (($v = num_in($b, 'lat')) !== null) $put('birth_lat', $v);
    if (($v = num_in($b, 'lon')) !== null) $put('birth_lon', $v);
    if (($v = str_in($b, 'city', 120)) !== null) $put('city', $v);
    if (($v = str_in($b, 'email', 150)) !== null) {
        if (!filter_var($v, FILTER_VALIDATE_EMAIL)) fail('Please enter a valid email');
        if (q('SELECT id FROM app_users WHERE email = ? AND id <> ?', [$v, $me['id']])->fetch()) fail('This email is used by another account');
        $put('email', $v);
    }
    if (($v = str_in($b, 'language', 10)) !== null) $put('language', $v);
    if (array_key_exists('notify', $b)) $put('notify_enabled', !empty($b['notify']) ? 1 : 0);
    $firstTerms = !empty($b['accept_terms']) && empty($u['terms_accepted_at']);
    if ($firstTerms) $put('terms_accepted_at', now_sql());
    if ($sets) q('UPDATE app_users SET ' . implode(', ', $sets) . ' WHERE id = ?', [...$args, $me['id']]);
    $changed = array_intersect(['name', 'gender', 'birth_date', 'birth_time', 'birth_place'], array_map(fn($s) => explode(' ', $s)[0], $sets));
    if ($changed) log_activity('user', $me['id'], 'profile_updated', implode(', ', str_replace('_', ' ', $changed)));

    if ($firstTerms) {
        $bonus = (float)app_setting('welcome_bonus', '0');
        if ($bonus > 0) {
            wallet_credit($me['id'], 0, $bonus, 'bonus', 'Welcome Bonus', 'Bonus credit for joining Astrovani');
            notify('user', $me['id'], 'Welcome to Astrovani!', "₹$bonus bonus has been added to your wallet.", 'wallet');
        }
    }
    json_out(account_payload('user', q('SELECT * FROM app_users WHERE id = ?', [$me['id']])->fetch()));
}

function h_app_avatar(): void
{
    $me = app_auth();
    $files = uploaded_files('photo');
    if (!$files) fail('Please choose a photo');
    $path = save_image($files[0], $me['role'] === 'user' ? 'users' : 'astrologers');
    $table = $me['role'] === 'user' ? 'app_users' : 'astrologers';
    delete_upload($me['row']['photo'] ?? null);
    q("UPDATE $table SET photo = ? WHERE id = ?", [$path, $me['id']]);
    json_out(account_payload($me['role'], q("SELECT * FROM $table WHERE id = ?", [$me['id']])->fetch()));
}

function h_app_delete_account(): void
{
    $me = app_auth('user');
    q('DELETE FROM app_users WHERE id = ?', [$me['id']]);
    json_out(['ok' => true]);
}

/* ================= home extras ================= */

function h_astro_home(): void
{
    $me = app_viewer();
    $top = q('SELECT ' . ASTRO_SELECT . " FROM astrologers a WHERE a.is_visible = 1 AND a.approval_status = 'approved'
              ORDER BY online_now DESC, a.rating DESC, a.total_consultations DESC LIMIT 10")->fetchAll();
    $sign = null;
    if ($me['role'] === 'user' && !empty($me['row']['birth_date'])) $sign = sun_sign_of($me['row']['birth_date']);
    $products = q('SELECT p.*, c.name AS category_name FROM products p LEFT JOIN product_categories c ON c.id = p.category_id
                   WHERE p.is_active = 1 ORDER BY p.is_bestseller DESC, p.sold_count DESC LIMIT 8')->fetchAll();
    $wishIds = $me['role'] === 'user' ? wishlist_ids($me['id']) : [];
    $unread = $me['role'] === 'user' ? unread_notifications('user', $me['id']) : 0;
    json_out([
        'user_name' => $me['row']['name'] ?? '',
        'wallet' => $me['role'] === 'user' ? round((float)$me['row']['wallet_balance'] + (float)$me['row']['bonus_balance'], 2) : 0,
        'unread_notifications' => $unread,
        'top_astrologers' => tr_items(array_map('astro_public', $top), ['designation', 'short_bio']),
        'my_sign' => $sign,
        'horoscope_date' => date('Y-m-d'),
        'categories' => consult_categories(),
        'banners' => array_map(fn($b) => [
            'id' => (int)$b['id'], 'title' => $b['title'], 'subtitle' => $b['subtitle'], 'image' => $b['image'],
            'button_text' => $b['button_text'] ?: 'View Now', 'link_type' => $b['link_type'],
            'link_id' => $b['link_id'] ? (int)$b['link_id'] : null, 'link_url' => $b['link_url'],
        ], q('SELECT * FROM banners WHERE is_active = 1 ORDER BY sort_order, id DESC LIMIT 8')->fetchAll()),
        'products' => array_map(fn($p) => product_public($p, $wishIds), $products),
        // "Talk to astrologer for FREE" banner: free mode, or free trial minutes for new users.
        'free_chat' => app_setting('consult_free_mode', '1') === '1' || (int)app_setting('free_trial_minutes', '0') > 0,
        'free_minutes' => app_setting('consult_free_mode', '1') === '1' ? 0 : (int)app_setting('free_trial_minutes', '0'),
        'live_videos' => astro_videos_public(),
    ]);
}

/** Admin's short videos for Home → Live Astrologers (Content → Live Videos). */
function astro_videos_public(): array
{
    try {
        $rows = q("SELECT v.*, a.name AS astro_name, a.photo AS astro_photo, a.designation AS astro_designation
                   FROM astro_videos v LEFT JOIN astrologers a ON a.id = v.astrologer_id AND a.is_visible = 1
                   WHERE v.is_active = 1 ORDER BY v.sort_order, v.id DESC LIMIT 20")->fetchAll();
    } catch (Throwable $e) {
        return []; // table not created yet (run database/astrovani.sql)
    }
    return array_values(array_filter(array_map(fn($v) => [
        'id' => (int)$v['id'],
        'kind' => 'video',
        'title' => $v['title'],
        'photo' => ($v['photo'] ?: $v['astro_photo']) ?: null,
        'youtube_id' => youtube_id($v['youtube_url']),
        'astrologer_id' => $v['astro_name'] !== null ? (int)$v['astrologer_id'] : null,
        'astrologer_name' => $v['astro_name'],
        'astrologer_designation' => $v['astro_designation'],
    ], $rows), fn($v) => $v['youtube_id'] !== null));
}

function sun_sign_of(string $date): string
{
    $md = (int)date('md', strtotime($date));
    $edges = [[120, 'capricorn'], [219, 'aquarius'], [320, 'pisces'], [420, 'aries'], [521, 'taurus'], [621, 'gemini'],
              [722, 'cancer'], [823, 'leo'], [923, 'virgo'], [1023, 'libra'], [1122, 'scorpio'], [1222, 'sagittarius'], [1231, 'capricorn']];
    foreach ($edges as [$edge, $sign]) if ($md < $edge) return $sign;
    return 'capricorn';
}

/* ================= wallet & payments ================= */

function wallet_summary(int $userId): array
{
    $u = q('SELECT wallet_balance, bonus_balance FROM app_users WHERE id = ?', [$userId])->fetch();
    $t = q("SELECT COALESCE(SUM(CASE WHEN direction='credit' AND kind IN ('recharge','refund','adjustment') THEN amount END),0) added,
                   COALESCE(SUM(CASE WHEN direction='debit' THEN amount + bonus_amount END),0) used,
                   COALESCE(SUM(CASE WHEN direction='credit' THEN bonus_amount END),0) bonus
            FROM wallet_transactions WHERE user_id = ? AND status = 'success'", [$userId])->fetch();
    return [
        'balance' => round((float)$u['wallet_balance'] + (float)$u['bonus_balance'], 2),
        'main_balance' => (float)$u['wallet_balance'], 'bonus_balance' => (float)$u['bonus_balance'],
        'total_added' => (float)$t['added'], 'total_used' => (float)$t['used'], 'total_bonus' => (float)$t['bonus'],
    ];
}

function h_wallet(): void
{
    $me = app_auth('user');
    $recent = q('SELECT * FROM wallet_transactions WHERE user_id = ? ORDER BY id DESC LIMIT 5', [$me['id']])->fetchAll();
    json_out(wallet_summary($me['id']) + ['recent' => array_map('txn_public', $recent)]);
}

function h_wallet_transactions(): void
{
    $me = app_auth('user');
    $where = ['user_id = ?'];
    $args = [$me['id']];
    $kind = $_GET['kind'] ?? '';
    if ($kind === 'added') $where[] = "direction = 'credit' AND kind IN ('recharge','adjustment')";
    elseif ($kind === 'used') $where[] = "direction = 'debit'";
    elseif (in_array($kind, ['bonus', 'refund', 'recharge', 'consultation', 'order'], true)) {
        $where[] = 'kind = ?';
        $args[] = $kind;
    }
    if (!empty($_GET['from'])) { $where[] = 'created_at >= ?'; $args[] = $_GET['from'] . ' 00:00:00'; }
    if (!empty($_GET['to'])) { $where[] = 'created_at <= ?'; $args[] = $_GET['to'] . ' 23:59:59'; }
    $rows = q('SELECT * FROM wallet_transactions WHERE ' . implode(' AND ', $where) . ' ORDER BY id DESC LIMIT 200', $args)->fetchAll();
    json_out(wallet_summary($me['id']) + ['items' => array_map('txn_public', $rows)]);
}

function h_wallet_transaction(string $id): void
{
    $me = app_auth('user');
    $t = q('SELECT * FROM wallet_transactions WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$t) fail('Transaction not found', 404);
    $out = txn_public($t);
    if ($t['payment_id']) {
        $p = q('SELECT * FROM payments WHERE id = ?', [$t['payment_id']])->fetch();
        if ($p) $out['payment'] = payment_public($p);
    }
    json_out($out);
}

function recharge_bonus(float $amount, ?int $offerId): array
{
    $plan = q('SELECT * FROM recharge_plans WHERE is_active = 1 AND amount = ? LIMIT 1', [$amount])->fetch();
    $bonus = $plan ? (float)$plan['bonus'] : 0;
    $offer = null;
    if ($offerId) {
        $offer = q("SELECT * FROM offers WHERE id = ? AND is_active = 1 AND (valid_till IS NULL OR valid_till >= CURDATE())", [$offerId])->fetch() ?: null;
        if ($offer && $amount >= (float)$offer['min_amount']) {
            $bonus = max($bonus, round($amount * (float)$offer['bonus_percent'] / 100 + (float)$offer['flat_bonus'], 2));
        } else {
            $offer = null;
        }
    }
    return [$bonus, $offer];
}

function h_recharge_options(): void
{
    $me = app_viewer();
    $plans = q('SELECT * FROM recharge_plans WHERE is_active = 1 ORDER BY sort_order, amount')->fetchAll();
    $offers = q("SELECT * FROM offers WHERE is_active = 1 AND kind = 'recharge' AND (valid_till IS NULL OR valid_till >= CURDATE()) ORDER BY sort_order, id")->fetchAll();
    json_out([
        'balance' => $me['role'] === 'user' ? round((float)$me['row']['wallet_balance'] + (float)$me['row']['bonus_balance'], 2) : 0,
        'min_amount' => (float)app_setting('min_recharge', '100'),
        'gateway' => app_setting('payment_gateway', 'test'),
        'plans' => array_map(fn($p) => ['id' => (int)$p['id'], 'amount' => (float)$p['amount'], 'bonus' => (float)$p['bonus'], 'tag' => $p['tag']], $plans),
        'offers' => array_map('offer_public', $offers),
        'methods' => payment_methods(),
    ]);
}

function payment_methods(): array
{
    return [
        ['key' => 'upi', 'label' => 'UPI', 'subtitle' => 'Google Pay, PhonePe, Paytm, BHIM & more'],
        ['key' => 'card', 'label' => 'Credit / Debit Card', 'subtitle' => 'Visa, MasterCard, RuPay & more'],
        ['key' => 'netbanking', 'label' => 'Net Banking', 'subtitle' => 'All major banks supported'],
        ['key' => 'wallets', 'label' => 'Wallets', 'subtitle' => 'Paytm, Amazon Pay, MobiKwik & more'],
    ];
}

function offer_public(array $o): array
{
    return [
        'id' => (int)$o['id'], 'title' => $o['title'], 'subtitle' => $o['subtitle'], 'kind' => $o['kind'],
        'bonus_percent' => (float)$o['bonus_percent'], 'flat_bonus' => (float)$o['flat_bonus'], 'min_amount' => (float)$o['min_amount'],
        'badge' => $o['badge'], 'image' => $o['image'], 'valid_till' => $o['valid_till'],
    ];
}

function payment_public(array $p): array
{
    return [
        'id' => (int)$p['id'], 'purpose' => $p['purpose'], 'ref_id' => $p['ref_id'] ? (int)$p['ref_id'] : null,
        'amount' => (float)$p['amount'], 'bonus' => (float)$p['bonus'], 'method' => $p['method'], 'gateway' => $p['gateway'],
        'gateway_ref' => $p['gateway_ref'], 'pay_url' => $p['pay_url'], 'utr' => $p['utr'], 'status' => $p['status'],
        'created_at' => iso($p['created_at']), 'paid_at' => iso($p['paid_at']),
        'upi_link' => $p['status'] === 'pending' && $p['gateway'] === 'upi' ? upi_link((float)$p['amount'], 'Astrovani ' . payment_label($p['purpose']) . ' #' . $p['id']) : null,
    ];
}

function payment_label(string $purpose): string
{
    return ['wallet' => 'Wallet', 'order' => 'Order', 'donation' => 'Donation', 'pooja' => 'E-Pooja', 'premium' => 'Premium'][$purpose] ?? 'Payment';
}

/** Creates a payment for the active gateway. 'test' completes immediately (for development / demo). */
function create_payment(int $userId, string $purpose, float $amount, float $bonus, ?int $refId, ?int $offerId, string $method): array
{
    $gateway = app_setting('payment_gateway', 'test');
    q('INSERT INTO payments (user_id, purpose, ref_id, amount, bonus, offer_id, method, gateway, status, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, \'pending\', ?)',
        [$userId, $purpose, $refId, $amount, $bonus, $offerId, $method, $gateway, now_sql()]);
    $id = (int)db()->lastInsertId();
    $p = q('SELECT * FROM payments WHERE id = ?', [$id])->fetch();

    if ($gateway === 'test') {
        apply_payment($p);
    } elseif ($gateway === 'razorpay') {
        $link = razorpay_create_link($p);
        q('UPDATE payments SET gateway_ref = ?, pay_url = ? WHERE id = ?', [$link['id'], $link['short_url'], $id]);
    } elseif ($gateway === 'upi' && app_setting('upi_id', '') === '') {
        fail('Online payment is not configured yet. Please contact support.', 503);
    }
    return q('SELECT * FROM payments WHERE id = ?', [$id])->fetch();
}

/** Marks a payment successful and applies its effect exactly once. */
function apply_payment(array $p): void
{
    $done = q("UPDATE payments SET status = 'success', paid_at = NOW() WHERE id = ? AND status IN ('pending','submitted')", [$p['id']])->rowCount();
    if (!$done) return;
    if ($p['purpose'] === 'wallet') {
        $sub = 'Recharge via ' . strtoupper((string)$p['method'] ?: 'UPI');
        wallet_credit((int)$p['user_id'], (float)$p['amount'], 0, 'recharge', 'Wallet Recharge', $sub, 'payment', (int)$p['id'], (int)$p['id']);
        if ((float)$p['bonus'] > 0) wallet_credit((int)$p['user_id'], 0, (float)$p['bonus'], 'bonus', 'Bonus Credit', 'Recharge bonus', 'payment', (int)$p['id'], (int)$p['id']);
        $u = q('SELECT wallet_balance, bonus_balance FROM app_users WHERE id = ?', [$p['user_id']])->fetch();
        referral_check_reward((int)$p['user_id']);
        notify_event('payment_received', 'user', (int)$p['user_id'], [
            'amount' => number_format((float)$p['amount']), 'bonus' => number_format((float)$p['bonus']),
            'balance' => number_format((float)$u['wallet_balance'] + (float)$u['bonus_balance']), 'ref' => $p['gateway_ref'] ?: $p['utr'] ?: 'AV' . $p['id'], 'date' => date('d M Y, h:i A'),
        ], ['data' => ['type' => 'wallet']]);
    } elseif ($p['purpose'] === 'order' && $p['ref_id']) {
        q("UPDATE orders SET payment_status = 'paid', status = IF(status = 'pending_payment', 'placed', status) WHERE id = ?", [$p['ref_id']]);
        order_timeline((int)$p['ref_id'], 'placed');
        notify_order_placed((int)$p['ref_id']);
    } elseif ($p['purpose'] === 'donation' && $p['ref_id']) {
        donation_mark_paid((int)$p['ref_id'], 'online', $p['gateway_ref'] ?: $p['utr'] ?: 'AV' . $p['id']);
    } elseif ($p['purpose'] === 'pooja' && $p['ref_id']) {
        q('UPDATE pooja_bookings SET payment_ref = COALESCE(payment_ref, ?) WHERE id = ?', [$p['gateway_ref'] ?: $p['utr'] ?: 'AV' . $p['id'], $p['ref_id']]);
        booking_mark_paid((int)$p['ref_id'], 'online');
    } elseif ($p['purpose'] === 'premium' && $p['ref_id']) {
        premium_activate((int)$p['ref_id']);
    }
}

function razorpay_request(string $method, string $path, ?array $data = null): array
{
    $rz = cfg('razorpay') ?: [];
    if (empty($rz['key_id']) || empty($rz['key_secret'])) fail('Razorpay keys are missing in config.php', 503);
    $ch = curl_init('https://api.razorpay.com/v1' . $path);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 15, CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_USERPWD => $rz['key_id'] . ':' . $rz['key_secret'], CURLOPT_HTTPHEADER => ['Content-Type: application/json'],
    ]);
    if ($data !== null) curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($data));
    $res = json_decode((string)curl_exec($ch), true) ?: [];
    curl_close($ch);
    if (!empty($res['error'])) fail('Payment gateway: ' . ($res['error']['description'] ?? 'error'), 502);
    return $res;
}

function razorpay_create_link(array $p): array
{
    $u = q('SELECT name, phone, email FROM app_users WHERE id = ?', [$p['user_id']])->fetch();
    return razorpay_request('POST', '/payment_links', [
        'amount' => (int)round((float)$p['amount'] * 100), 'currency' => 'INR', 'reference_id' => 'AV' . $p['id'],
        'description' => 'Astrovani ' . strtolower(payment_label($p['purpose'])) . ($p['purpose'] === 'wallet' ? ' recharge' : ''),
        'customer' => array_filter(['name' => $u['name'], 'contact' => $u['phone'], 'email' => $u['email']]),
        'notify' => ['sms' => false, 'email' => false], 'reminder_enable' => false,
    ]);
}

/** Re-checks a pending gateway payment (Razorpay payment link status). */
function refresh_payment(array $p): array
{
    if ($p['status'] === 'pending' && $p['gateway'] === 'razorpay' && $p['gateway_ref']) {
        $link = razorpay_request('GET', '/payment_links/' . $p['gateway_ref']);
        if (($link['status'] ?? '') === 'paid') apply_payment($p);
        elseif (in_array($link['status'] ?? '', ['cancelled', 'expired'], true)) q("UPDATE payments SET status = 'failed' WHERE id = ?", [$p['id']]);
        $p = q('SELECT * FROM payments WHERE id = ?', [$p['id']])->fetch();
    }
    return $p;
}

function h_recharge(): void
{
    $me = app_auth('user');
    $b = body();
    $amount = round((float)($b['amount'] ?? 0), 2);
    $min = (float)app_setting('min_recharge', '100');
    if ($amount < $min) fail("Minimum recharge amount is ₹$min");
    if ($amount > 50000) fail('Maximum recharge amount is ₹50,000');
    [$bonus, $offer] = recharge_bonus($amount, !empty($b['offer_id']) ? (int)$b['offer_id'] : null);
    $p = create_payment($me['id'], 'wallet', $amount, $bonus, null, $offer ? (int)$offer['id'] : null, str_in($b, 'method', 40) ?? 'upi');
    json_out(payment_public($p) + ['wallet' => wallet_summary($me['id'])], 201);
}

function my_payment(int $userId, int $id): array
{
    $p = q('SELECT * FROM payments WHERE id = ? AND user_id = ?', [$id, $userId])->fetch();
    if (!$p) fail('Payment not found', 404);
    return $p;
}

function h_payment(string $id): void
{
    $me = app_auth('user');
    $p = refresh_payment(my_payment($me['id'], (int)$id));
    json_out(payment_public($p) + ['wallet' => wallet_summary($me['id'])]);
}

function h_payment_utr(string $id): void
{
    $me = app_auth('user');
    $p = my_payment($me['id'], (int)$id);
    $utr = str_in(body(), 'utr', 80);
    if (!$utr || strlen($utr) < 6) fail('Please enter the UPI transaction ID / UTR');
    if ($p['status'] !== 'pending') fail('This payment is already ' . $p['status']);
    q("UPDATE payments SET utr = ?, status = 'submitted' WHERE id = ?", [$utr, $p['id']]);
    json_out(payment_public(q('SELECT * FROM payments WHERE id = ?', [$p['id']])->fetch()));
}

/* ================= offers & coupons ================= */

function h_offers(): void
{
    $me = app_viewer();
    $rows = q("SELECT * FROM offers WHERE is_active = 1 AND (valid_till IS NULL OR valid_till >= CURDATE()) ORDER BY sort_order, id")->fetchAll();
    $coupons = q("SELECT * FROM coupons WHERE is_active = 1 AND (valid_till IS NULL OR valid_till >= CURDATE()) ORDER BY sort_order, id")->fetchAll();
    json_out([
        'wallet' => $me['role'] === 'user' ? wallet_summary($me['id']) : null,
        'offers' => array_map('offer_public', $rows),
        'coupons' => array_map('coupon_public', $coupons),
        'referral_code' => $me['role'] === 'user' ? ($me['row']['referral_code'] ?? null) : null,
        'referral_bonus' => (float)app_setting('referral_bonus', '100'),
    ]);
}

function coupon_public(array $c): array
{
    return [
        'id' => (int)$c['id'], 'code' => $c['code'], 'title' => $c['title'], 'description' => $c['description'], 'kind' => $c['kind'],
        'value' => (float)$c['value'], 'max_discount' => $c['max_discount'] !== null ? (float)$c['max_discount'] : null,
        'min_order' => (float)$c['min_order'], 'badge' => $c['badge'], 'valid_till' => $c['valid_till'],
    ];
}

/* ================= appointments ================= */

const DAY_KEYS = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];

function default_availability(): array
{
    $out = [];
    foreach (DAY_KEYS as $d) $out[$d] = ['on' => true, 'from' => '09:00', 'to' => '21:00'];
    return $out;
}

function astro_availability(array $a): array
{
    $saved = json_decode((string)($a['availability'] ?? ''), true);
    return is_array($saved) ? array_merge(default_availability(), $saved) : default_availability();
}

function h_astro_slots(string $id): void
{
    app_viewer();
    $a = load_astro((int)$id);
    if (!$a) fail('Astrologer not found', 404);
    $date = $_GET['date'] ?? date('Y-m-d');
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) fail('Invalid date');
    $day = astro_availability($a)[DAY_KEYS[(int)date('w', strtotime($date))]];
    $booked = array_map(fn($t) => substr($t, 0, 5), array_column(q("SELECT slot_time FROM appointments WHERE astrologer_id = ? AND slot_date = ? AND status IN ('pending','confirmed')", [$a['id'], $date])->fetchAll(), 'slot_time'));
    $slots = [];
    if (!empty($day['on'])) {
        for ($t = strtotime("$date {$day['from']}"); $t < strtotime("$date {$day['to']}"); $t += 3600) {
            $hm = date('H:i', $t);
            $slots[] = ['time' => $hm, 'label' => date('h:i A', $t), 'available' => $t > time() + 1800 && !in_array($hm, $booked, true)];
        }
    }
    json_out(['date' => $date, 'slots' => $slots, 'rates' => ['chat' => (float)$a['chat_rate'], 'audio' => astro_rate($a, 'audio'), 'video' => (float)$a['call_rate']]]);
}

function appointment_public(array $p): array
{
    $a = load_astro((int)$p['astrologer_id']);
    $start = strtotime($p['slot_date'] . ' ' . $p['slot_time']);
    $out = [
        'id' => (int)$p['id'], 'code' => $p['code'], 'type' => $p['type'], 'date' => $p['slot_date'], 'time' => substr($p['slot_time'], 0, 5),
        'start_at' => iso(date('Y-m-d H:i:s', $start)), 'end_at' => iso(date('Y-m-d H:i:s', $start + (int)$p['duration_min'] * 60)),
        'duration_min' => (int)$p['duration_min'], 'rate' => (float)$p['rate'], 'amount' => (float)$p['amount'],
        'status' => $p['status'], 'display_status' => appointment_display_status($p), 'cancel_reason' => $p['cancel_reason'],
        'note' => $p['note'], 'rescheduled_from' => $p['rescheduled_from'], 'created_at' => iso($p['created_at']),
        'can_join' => in_array($p['status'], ['confirmed', 'pending'], true) && time() >= $start - 300 && time() <= $start + (int)$p['duration_min'] * 60,
        'can_change' => in_array($p['status'], ['confirmed', 'pending'], true) && time() < $start,
        'astrologer' => $a ? astro_public($a) : null,
    ];
    if (($GLOBALS['__astro_view'] ?? false)) {
        $u = q('SELECT * FROM app_users WHERE id = ?', [$p['user_id']])->fetch();
        $out['user'] = $u ? user_for_astrologer($u) : null;
    }
    return $out;
}

function appointment_display_status(array $p): string
{
    if (in_array($p['status'], ['cancelled', 'rejected', 'completed'], true)) return $p['status'];
    $end = strtotime($p['slot_date'] . ' ' . $p['slot_time']) + (int)$p['duration_min'] * 60;
    return $end < time() ? 'completed' : 'upcoming';
}

function h_appointments(): void
{
    $me = app_auth('user');
    $rows = q('SELECT * FROM appointments WHERE user_id = ? ORDER BY slot_date DESC, slot_time DESC LIMIT 200', [$me['id']])->fetchAll();
    $items = array_map('appointment_public', $rows);
    $status = $_GET['status'] ?? '';
    if ($status !== '') $items = array_values(array_filter($items, fn($i) => $i['display_status'] === $status || ($status === 'cancelled' && $i['status'] === 'rejected')));
    json_out(['items' => $items]);
}

function my_appointment(array $me, int $id): array
{
    $col = $me['role'] === 'user' ? 'user_id' : 'astrologer_id';
    $p = q("SELECT * FROM appointments WHERE id = ? AND $col = ?", [$id, $me['id']])->fetch();
    if (!$p) fail('Appointment not found', 404);
    return $p;
}

function h_appointment(string $id): void
{
    $me = app_auth();
    $GLOBALS['__astro_view'] = $me['role'] === 'astrologer';
    json_out(appointment_public(my_appointment($me, (int)$id)));
}

function check_slot(array $astro, string $date, string $time, ?int $ignoreId = null): void
{
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date) || !preg_match('/^\d{2}:\d{2}$/', $time)) fail('Please select a date and time');
    if (strtotime("$date $time") < time() + 1800) fail('Please choose a time at least 30 minutes from now');
    $day = astro_availability($astro)[DAY_KEYS[(int)date('w', strtotime($date))]];
    if (empty($day['on']) || $time < $day['from'] || $time >= $day['to']) fail($astro['name'] . ' is not available at this time');
    $taken = q("SELECT 1 FROM appointments WHERE astrologer_id = ? AND slot_date = ? AND slot_time = ? AND status IN ('pending','confirmed') AND id <> ?",
        [$astro['id'], $date, "$time:00", $ignoreId ?? 0])->fetch();
    if ($taken) fail('This slot was just booked. Please pick another time.');
}

function h_book_appointment(): void
{
    $me = app_auth('user');
    $b = body();
    $astro = load_astro((int)($b['astrologer_id'] ?? 0));
    if (!$astro || !$astro['is_visible']) fail('Astrologer not available', 404);
    $type = in_array($b['type'] ?? '', ['chat', 'audio', 'video'], true) ? $b['type'] : 'video';
    $date = (string)($b['date'] ?? '');
    $time = (string)($b['time'] ?? '');
    $duration = in_array((int)($b['duration'] ?? 30), [15, 30, 45, 60], true) ? (int)$b['duration'] : 30;
    check_slot($astro, $date, $time);
    $rate = astro_rate($astro, $type);
    q('INSERT INTO appointments (code, user_id, astrologer_id, type, slot_date, slot_time, duration_min, rate, amount, status, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, \'confirmed\', ?)',
        [gen_code('APT'), $me['id'], $astro['id'], $type, $date, "$time:00", $duration, $rate, $rate * $duration, str_in($b, 'note', 500)]);
    $id = (int)db()->lastInsertId();
    $when = date('D, d M Y \a\t h:i A', strtotime("$date $time"));
    $data = ['data' => ['type' => 'appointment', 'appointment_id' => (string)$id]];
    $apt = q('SELECT code, amount FROM appointments WHERE id = ?', [$id])->fetch();
    notify_event('appointment_booked', 'user', $me['id'], ['astrologer' => $astro['name'], 'type' => $type, 'when' => $when, 'amount' => number_format((float)$apt['amount']), 'code' => $apt['code']], $data);
    notify_event('astro_appointment', 'astrologer', (int)$astro['id'], ['user' => $me['row']['name'] ?: 'A user', 'type' => $type, 'when' => $when, 'change' => 'booked'], $data);
    json_out(appointment_public(q('SELECT * FROM appointments WHERE id = ?', [$id])->fetch()), 201);
}

function h_reschedule_appointment(string $id): void
{
    $me = app_auth('user');
    $p = my_appointment($me, (int)$id);
    if (!appointment_public($p)['can_change']) fail('This appointment can no longer be rescheduled');
    $b = body();
    $astro = load_astro((int)$p['astrologer_id']);
    $date = (string)($b['date'] ?? '');
    $time = (string)($b['time'] ?? '');
    check_slot($astro, $date, $time, (int)$p['id']);
    q('UPDATE appointments SET slot_date = ?, slot_time = ?, rescheduled_from = ?, status = \'confirmed\' WHERE id = ?',
        [$date, "$time:00", $p['slot_date'] . ' ' . substr($p['slot_time'], 0, 5), $p['id']]);
    $when = date('D, d M Y \a\t h:i A', strtotime("$date $time"));
    notify_event('astro_appointment', 'astrologer', (int)$p['astrologer_id'], ['user' => $me['row']['name'] ?: 'A user', 'type' => $p['type'], 'when' => $when, 'change' => 'rescheduled'],
        ['data' => ['type' => 'appointment', 'appointment_id' => (string)$p['id']]]);
    json_out(appointment_public(q('SELECT * FROM appointments WHERE id = ?', [$p['id']])->fetch()));
}

function h_cancel_appointment(string $id): void
{
    $me = app_auth();
    $p = my_appointment($me, (int)$id);
    if (!in_array($p['status'], ['pending', 'confirmed'], true)) fail('This appointment is already ' . $p['status']);
    $b = body();
    $reason = str_in($b, 'reason', 160) ?? 'Cancelled';
    $note = str_in($b, 'note', 200);
    cancel_appointment($me, $p, $note ? "$reason - $note" : $reason);
    $GLOBALS['__astro_view'] = $me['role'] === 'astrologer';
    json_out(appointment_public(q('SELECT * FROM appointments WHERE id = ?', [$p['id']])->fetch()));
}

function cancel_appointment(array $me, array $p, string $reason): void
{
    q("UPDATE appointments SET status = ?, cancel_reason = ?, cancelled_by = ? WHERE id = ?",
        [$me['role'] === 'astrologer' ? 'rejected' : 'cancelled', $reason, $me['role'], $p['id']]);
    $when = date('d M, h:i A', strtotime($p['slot_date'] . ' ' . $p['slot_time']));
    $data = ['data' => ['type' => 'appointment', 'appointment_id' => (string)$p['id']]];
    if ($me['role'] === 'user') {
        notify_event('astro_appointment', 'astrologer', (int)$p['astrologer_id'], ['user' => $me['row']['name'] ?: 'A user', 'type' => $p['type'], 'when' => $when, 'change' => 'cancelled by the user'], $data);
    } else {
        notify_event('appointment_changed', 'user', (int)$p['user_id'], ['astrologer' => $me['row']['name'], 'when' => $when, 'change' => 'cancelled by the astrologer (no charges applied)'], $data);
    }
}

/* ================= store ================= */

function wishlist_ids(int $userId): array
{
    return array_map('intval', array_column(q('SELECT product_id FROM wishlist WHERE user_id = ?', [$userId])->fetchAll(), 'product_id'));
}

function product_public(array $p, array $wishIds = []): array
{
    $mrp = $p['mrp'] !== null ? (float)$p['mrp'] : null;
    $price = (float)$p['price'];
    return [
        'id' => (int)$p['id'], 'category_id' => $p['category_id'] ? (int)$p['category_id'] : null, 'category' => $p['category_name'] ?? null,
        'name' => $p['name'], 'subtitle' => $p['subtitle'], 'image' => $p['image'],
        'images' => array_values(array_filter([$p['image'], $p['image2'] ?? null, $p['image3'] ?? null, $p['image4'] ?? null, $p['image5'] ?? null])),
        'price' => $price, 'mrp' => $mrp, 'discount_percent' => $mrp && $mrp > $price ? (int)round(($mrp - $price) / $mrp * 100) : 0,
        'badges' => array_values(array_filter(array_map('trim', explode(',', (string)$p['badges'])))),
        'variant' => $p['variant'], 'origin' => $p['origin'], 'color' => $p['color'],
        'rating' => round((float)$p['rating'], 1), 'rating_count' => (int)$p['rating_count'], 'in_stock' => (int)$p['stock'] > 0,
        'is_bestseller' => (bool)$p['is_bestseller'], 'wishlisted' => in_array((int)$p['id'], $wishIds, true),
    ];
}

const PRODUCT_SELECT = 'SELECT p.*, c.name AS category_name FROM products p LEFT JOIN product_categories c ON c.id = p.category_id';

function viewer_wish(): array
{
    $me = app_viewer();
    return $me['role'] === 'user' ? wishlist_ids($me['id']) : [];
}

function h_store_home(): void
{
    $wish = viewer_wish();
    $cats = q('SELECT c.*, (SELECT COUNT(*) FROM products p WHERE p.category_id = c.id AND p.is_active = 1) AS product_count
               FROM product_categories c WHERE c.is_active = 1 ORDER BY c.sort_order, c.id')->fetchAll();
    $best = q(PRODUCT_SELECT . ' WHERE p.is_active = 1 ORDER BY p.is_bestseller DESC, p.sold_count DESC, p.id DESC LIMIT 10')->fetchAll();
    $featured = q(PRODUCT_SELECT . ' WHERE p.is_active = 1 AND p.is_featured = 1 ORDER BY p.sort_order, p.id DESC LIMIT 6')->fetchAll();
    json_out([
        'categories' => array_map('category_public', $cats),
        'bestsellers' => array_map(fn($p) => product_public($p, $wish), $best),
        'featured' => array_map(fn($p) => product_public($p, $wish), $featured),
        'cart_count' => cart_count(),
    ]);
}

function category_public(array $c): array
{
    return ['id' => (int)$c['id'], 'name' => $c['name'], 'subtitle' => $c['subtitle'], 'image' => $c['image'], 'color' => $c['color'],
            'product_count' => (int)($c['product_count'] ?? 0)];
}

function h_store_categories(): void
{
    $cats = q('SELECT c.*, (SELECT COUNT(*) FROM products p WHERE p.category_id = c.id AND p.is_active = 1) AS product_count
               FROM product_categories c WHERE c.is_active = 1 ORDER BY c.sort_order, c.id')->fetchAll();
    json_out(['items' => array_map('category_public', $cats)]);
}

function h_products(): void
{
    $wish = viewer_wish();
    $where = ['p.is_active = 1'];
    $args = [];
    $g = $_GET;
    if (!empty($g['category'])) {
        $ids = array_filter(array_map('intval', explode(',', (string)$g['category'])));
        if ($ids) {
            $where[] = 'p.category_id IN (' . implode(',', $ids) . ')';
        }
    }
    if (!empty($g['q'])) {
        $where[] = '(p.name LIKE ? OR p.subtitle LIKE ? OR p.variant LIKE ? OR c.name LIKE ?)';
        $like = '%' . $g['q'] . '%';
        array_push($args, $like, $like, $like, $like);
    }
    if (isset($g['min']) && $g['min'] !== '') { $where[] = 'p.price >= ?'; $args[] = (float)$g['min']; }
    if (isset($g['max']) && $g['max'] !== '') { $where[] = 'p.price <= ?'; $args[] = (float)$g['max']; }
    if (!empty($g['rating'])) { $where[] = 'p.rating >= ?'; $args[] = (float)$g['rating']; }
    foreach (['variant', 'origin', 'color'] as $col) {
        if (empty($g[$col])) continue;
        $vals = array_filter(array_map('trim', explode(',', (string)$g[$col])));
        if (!$vals) continue;
        $where[] = "p.$col IN (" . implode(',', array_fill(0, count($vals), '?')) . ')';
        array_push($args, ...$vals);
    }
    if (!empty($g['badge'])) {
        foreach (array_filter(array_map('trim', explode(',', (string)$g['badge']))) as $badge) {
            $where[] = 'p.badges LIKE ?';
            $args[] = "%$badge%";
        }
    }
    $order = match ($g['sort'] ?? '') {
        'price_low' => 'p.price ASC',
        'price_high' => 'p.price DESC',
        'rating' => 'p.rating DESC',
        'newest' => 'p.id DESC',
        default => 'p.is_bestseller DESC, p.sold_count DESC, p.sort_order, p.id DESC',
    };
    $rows = q(PRODUCT_SELECT . ' WHERE ' . implode(' AND ', $where) . " ORDER BY $order LIMIT 200", $args)->fetchAll();
    json_out(['items' => array_map(fn($p) => product_public($p, $wish), $rows), 'total' => count($rows), 'cart_count' => cart_count()]);
}

function h_product_filters(): void
{
    $distinct = fn($col) => array_values(array_filter(array_column(q("SELECT DISTINCT $col AS v FROM products WHERE is_active = 1 AND $col IS NOT NULL AND $col <> '' ORDER BY $col")->fetchAll(), 'v')));
    $badges = [];
    foreach (q("SELECT badges FROM products WHERE is_active = 1 AND badges IS NOT NULL")->fetchAll() as $r) {
        foreach (explode(',', $r['badges']) as $b) if (trim($b) !== '') $badges[trim($b)] = true;
    }
    $cats = q('SELECT * FROM product_categories WHERE is_active = 1 ORDER BY sort_order, id')->fetchAll();
    json_out([
        'categories' => array_map('category_public', $cats),
        'variants' => $distinct('variant'), 'origins' => $distinct('origin'), 'colors' => $distinct('color'),
        'badges' => array_keys($badges), 'max_price' => (float)q('SELECT COALESCE(MAX(price), 50000) FROM products WHERE is_active = 1')->fetchColumn(),
    ]);
}

function h_product(string $id): void
{
    $wish = viewer_wish();
    $p = q(PRODUCT_SELECT . ' WHERE p.id = ? AND p.is_active = 1', [(int)$id])->fetch();
    if (!$p) fail('Product not found', 404);
    $related = q(PRODUCT_SELECT . ' WHERE p.is_active = 1 AND p.category_id = ? AND p.id <> ? ORDER BY p.sold_count DESC LIMIT 8', [$p['category_id'], $p['id']])->fetchAll();
    json_out(product_public($p, $wish) + [
        'description' => $p['description'], 'stock' => (int)$p['stock'],
        'related' => array_map(fn($r) => product_public($r, $wish), $related), 'cart_count' => cart_count(),
    ]);
}

function h_search_suggest(): void
{
    $qText = trim((string)($_GET['q'] ?? ''));
    $top = array_column(q('SELECT name FROM product_categories WHERE is_active = 1 ORDER BY sort_order LIMIT 8')->fetchAll(), 'name');
    $suggest = [];
    if ($qText !== '') {
        $suggest = array_column(q('SELECT name FROM products WHERE is_active = 1 AND (name LIKE ? OR variant LIKE ?) ORDER BY sold_count DESC LIMIT 10', ["%$qText%", "%$qText%"])->fetchAll(), 'name');
    }
    json_out(['top' => $top, 'suggestions' => $suggest]);
}

/* ---------- cart ---------- */

function cart_count(): int
{
    $me = app_viewer();
    if ($me['role'] !== 'user') return 0;
    return (int)q('SELECT COALESCE(SUM(qty), 0) FROM cart_items WHERE user_id = ?', [$me['id']])->fetchColumn();
}

/** Cart lines + totals, optionally with a coupon. Returns [summary, couponError]. */
function cart_summary(int $userId, ?string $couponCode): array
{
    $rows = q('SELECT ci.qty, p.*, c.name AS category_name FROM cart_items ci JOIN products p ON p.id = ci.product_id
               LEFT JOIN product_categories c ON c.id = p.category_id WHERE ci.user_id = ? AND p.is_active = 1 ORDER BY ci.id', [$userId])->fetchAll();
    $wish = wishlist_ids($userId);
    $items = [];
    $subtotal = 0.0;
    $mrpTotal = 0.0;
    $count = 0;
    foreach ($rows as $r) {
        $item = product_public($r, $wish) + ['qty' => (int)$r['qty'], 'line_total' => round((float)$r['price'] * (int)$r['qty'], 2)];
        $items[] = $item;
        $subtotal += $item['line_total'];
        $mrpTotal += (float)($r['mrp'] ?: $r['price']) * (int)$r['qty'];
        $count += (int)$r['qty'];
    }
    $shippingBase = (float)app_setting('shipping_charge', '99');
    $freeAbove = (float)app_setting('free_shipping_above', '3300');
    $shipping = $subtotal > 0 && $subtotal < $freeAbove ? $shippingBase : 0.0;

    $discount = 0.0;
    $coupon = null;
    $couponError = null;
    if ($couponCode) {
        $c = q("SELECT * FROM coupons WHERE code = ? AND is_active = 1 AND (valid_till IS NULL OR valid_till >= CURDATE())", [strtoupper(trim($couponCode))])->fetch();
        if (!$c) {
            $couponError = 'This coupon code is not valid';
        } elseif ($subtotal < (float)$c['min_order']) {
            $couponError = 'Add items worth ₹' . number_format((float)$c['min_order'] - $subtotal) . ' more to use ' . $c['code'];
        } elseif ($c['first_order_only'] && q("SELECT 1 FROM orders WHERE user_id = ? AND status <> 'cancelled'", [$userId])->fetch()) {
            $couponError = $c['code'] . ' is valid only on your first order';
        } else {
            $coupon = coupon_public($c);
            if ($c['kind'] === 'percent') $discount = round($subtotal * (float)$c['value'] / 100, 2);
            elseif ($c['kind'] === 'flat') $discount = (float)$c['value'];
            else $shipping = 0.0;
            if ($c['max_discount'] !== null && $discount > (float)$c['max_discount']) $discount = (float)$c['max_discount'];
            $discount = min($discount, $subtotal);
        }
    }
    // Premium members: extra discount + free delivery
    $premiumDiscount = 0.0;
    $plan = premium_perks($userId);
    if ($plan && $subtotal > 0) {
        $premiumDiscount = round(($subtotal - $discount) * (float)$plan['store_discount_percent'] / 100, 2);
        $discount += $premiumDiscount;
        if ($plan['free_shipping']) $shipping = 0.0;
    }
    $total = round($subtotal - $discount + $shipping, 2);
    return [[
        'premium_discount' => $premiumDiscount, 'premium_free_shipping' => (bool)($plan['free_shipping'] ?? false), 'premium_plan' => $plan['name'] ?? null,
        'items' => $items, 'count' => $count, 'subtotal' => round($subtotal, 2), 'mrp_total' => round($mrpTotal, 2),
        'discount' => $discount, 'shipping' => $shipping, 'shipping_base' => $shippingBase, 'free_shipping_above' => $freeAbove,
        'free_shipping_gap' => $subtotal > 0 && $subtotal < $freeAbove ? round($freeAbove - $subtotal, 2) : 0,
        'you_save' => round($mrpTotal - $subtotal + $discount + ($subtotal >= $freeAbove || ($coupon['kind'] ?? '') === 'free_shipping' ? ($subtotal > 0 ? $shippingBase : 0) : 0), 2),
        'total' => $total, 'coupon' => $coupon, 'coupon_error' => $couponError,
        'cod_available' => $total <= (float)app_setting('cod_max_amount', '10000'),
    ], $couponError];
}

function h_cart(): void
{
    $me = app_auth('user');
    [$sum] = cart_summary($me['id'], $_GET['coupon'] ?? null);
    json_out($sum);
}

function h_cart_set(): void
{
    $me = app_auth('user');
    $b = body();
    $pid = (int)($b['product_id'] ?? 0);
    $qty = (int)($b['qty'] ?? 1);
    $p = q('SELECT id, stock FROM products WHERE id = ? AND is_active = 1', [$pid])->fetch();
    if (!$p) fail('Product not available', 404);
    if ($qty <= 0) {
        q('DELETE FROM cart_items WHERE user_id = ? AND product_id = ?', [$me['id'], $pid]);
    } else {
        if (!empty($b['add'])) {
            $qty += (int)q('SELECT qty FROM cart_items WHERE user_id = ? AND product_id = ?', [$me['id'], $pid])->fetchColumn();
        }
        $qty = min($qty, 10, max(1, (int)$p['stock']));
        q('INSERT INTO cart_items (user_id, product_id, qty) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE qty = VALUES(qty)', [$me['id'], $pid, $qty]);
    }
    [$sum] = cart_summary($me['id'], $b['coupon'] ?? null);
    json_out($sum);
}

function h_cart_coupon(): void
{
    $me = app_auth('user');
    [$sum, $err] = cart_summary($me['id'], (string)(body()['code'] ?? ''));
    if ($err) fail($err);
    json_out($sum);
}

function h_coupons(): void
{
    $me = app_auth('user');
    [$sum] = cart_summary($me['id'], null);
    $rows = q("SELECT * FROM coupons WHERE is_active = 1 AND (valid_till IS NULL OR valid_till >= CURDATE()) ORDER BY sort_order, id")->fetchAll();
    json_out(['subtotal' => $sum['subtotal'], 'items' => array_map(fn($c) => coupon_public($c) + ['applicable' => $sum['subtotal'] >= (float)$c['min_order']], $rows)]);
}

/* ---------- wishlist ---------- */

function h_wishlist(): void
{
    $me = app_auth('user');
    $rows = q(PRODUCT_SELECT . ' JOIN wishlist w ON w.product_id = p.id WHERE w.user_id = ? AND p.is_active = 1 ORDER BY w.id DESC', [$me['id']])->fetchAll();
    $wish = wishlist_ids($me['id']);
    json_out(['items' => array_map(fn($p) => product_public($p, $wish), $rows), 'cart_count' => cart_count()]);
}

function h_wishlist_toggle(): void
{
    $me = app_auth('user');
    $pid = (int)(body()['product_id'] ?? 0);
    if (!q('SELECT 1 FROM products WHERE id = ?', [$pid])->fetch()) fail('Product not found', 404);
    $on = !q('SELECT 1 FROM wishlist WHERE user_id = ? AND product_id = ?', [$me['id'], $pid])->fetch();
    if ($on) q('INSERT IGNORE INTO wishlist (user_id, product_id) VALUES (?, ?)', [$me['id'], $pid]);
    else q('DELETE FROM wishlist WHERE user_id = ? AND product_id = ?', [$me['id'], $pid]);
    json_out(['wishlisted' => $on]);
}

function h_wishlist_to_cart(): void
{
    $me = app_auth('user');
    q('INSERT INTO cart_items (user_id, product_id, qty) SELECT w.user_id, w.product_id, 1 FROM wishlist w JOIN products p ON p.id = w.product_id
       WHERE w.user_id = ? AND p.is_active = 1 AND p.stock > 0 ON DUPLICATE KEY UPDATE qty = cart_items.qty', [$me['id']]);
    json_out(['ok' => true, 'cart_count' => cart_count()]);
}

/* ---------- addresses ---------- */

function address_public(array $a): array
{
    return ['id' => (int)$a['id'], 'label' => $a['label'], 'name' => $a['name'], 'phone' => $a['phone'], 'pincode' => $a['pincode'],
            'line1' => $a['line1'], 'locality' => $a['locality'], 'city' => $a['city'], 'state' => $a['state'], 'is_default' => (bool)$a['is_default']];
}

function h_addresses(): void
{
    $me = app_auth('user');
    $rows = q('SELECT * FROM addresses WHERE user_id = ? ORDER BY is_default DESC, id DESC', [$me['id']])->fetchAll();
    json_out(['items' => array_map('address_public', $rows)]);
}

function h_address_save(): void
{
    $me = app_auth('user');
    $b = body();
    $data = [];
    foreach (['name' => 120, 'phone' => 20, 'pincode' => 10, 'line1' => 255, 'city' => 120, 'state' => 120] as $k => $max) {
        $data[$k] = str_in($b, $k, $max);
        if (!$data[$k]) fail('Please fill in ' . str_replace('line1', 'the address', $k));
    }
    if (!preg_match('/^\d{6}$/', $data['pincode'])) fail('Please enter a valid 6-digit pincode');
    $data['locality'] = str_in($b, 'locality', 160);
    $data['label'] = in_array($b['label'] ?? '', ['Home', 'Office', 'Other'], true) ? $b['label'] : 'Home';
    $isDefault = !empty($b['is_default']) || !q('SELECT 1 FROM addresses WHERE user_id = ?', [$me['id']])->fetch();
    if ($isDefault) q('UPDATE addresses SET is_default = 0 WHERE user_id = ?', [$me['id']]);
    $data['is_default'] = $isDefault ? 1 : 0;

    $id = (int)($b['id'] ?? 0);
    if ($id) {
        if (!q('SELECT 1 FROM addresses WHERE id = ? AND user_id = ?', [$id, $me['id']])->fetch()) fail('Address not found', 404);
        q('UPDATE addresses SET ' . implode(', ', array_map(fn($c) => "$c = ?", array_keys($data))) . ' WHERE id = ?', [...array_values($data), $id]);
    } else {
        $data['user_id'] = $me['id'];
        q('INSERT INTO addresses (' . implode(',', array_keys($data)) . ') VALUES (' . implode(',', array_fill(0, count($data), '?')) . ')', array_values($data));
        $id = (int)db()->lastInsertId();
    }
    json_out(address_public(q('SELECT * FROM addresses WHERE id = ?', [$id])->fetch()));
}

function h_address_delete(string $id): void
{
    $me = app_auth('user');
    q('DELETE FROM addresses WHERE id = ? AND user_id = ?', [(int)$id, $me['id']]);
    if (!q('SELECT 1 FROM addresses WHERE user_id = ? AND is_default = 1', [$me['id']])->fetch()) {
        q('UPDATE addresses SET is_default = 1 WHERE user_id = ? ORDER BY id DESC LIMIT 1', [$me['id']]);
    }
    json_out(['ok' => true]);
}

/* ---------- orders ---------- */

const ORDER_STEPS = ['placed', 'confirmed', 'processing', 'shipped', 'out_for_delivery', 'delivered'];

function order_timeline(int $orderId, string $status): void
{
    $o = q('SELECT timeline FROM orders WHERE id = ?', [$orderId])->fetch();
    $t = json_decode((string)($o['timeline'] ?? ''), true) ?: [];
    if (!isset($t[$status])) {
        $t[$status] = now_sql();
        q('UPDATE orders SET timeline = ? WHERE id = ?', [json_encode($t), $orderId]);
    }
}

function order_public(array $o, bool $full = false): array
{
    $items = q('SELECT * FROM order_items WHERE order_id = ? ORDER BY id', [$o['id']])->fetchAll();
    $timeline = json_decode((string)$o['timeline'], true) ?: [];
    $steps = [];
    foreach (ORDER_STEPS as $s) $steps[] = ['status' => $s, 'at' => isset($timeline[$s]) ? iso($timeline[$s]) : null, 'done' => isset($timeline[$s])];
    $out = [
        'id' => (int)$o['id'], 'code' => $o['code'], 'status' => $o['status'], 'payment_status' => $o['payment_status'],
        'payment_method' => $o['payment_method'], 'items_count' => (int)$o['items_count'], 'subtotal' => (float)$o['subtotal'],
        'discount' => (float)$o['discount'], 'shipping' => (float)$o['shipping'], 'total' => (float)$o['total'], 'coupon_code' => $o['coupon_code'],
        'courier' => $o['courier'], 'tracking_id' => $o['tracking_id'], 'expected_from' => $o['expected_from'], 'expected_to' => $o['expected_to'],
        'created_at' => iso($o['created_at']), 'cancel_reason' => $o['cancel_reason'],
        'can_cancel' => in_array($o['status'], ['pending_payment', 'placed', 'confirmed', 'processing'], true),
        'items' => array_map(fn($i) => [
            'product_id' => $i['product_id'] ? (int)$i['product_id'] : null, 'name' => $i['name'], 'subtitle' => $i['subtitle'], 'image' => $i['image'],
            'badges' => array_values(array_filter(array_map('trim', explode(',', (string)$i['badges'])))),
            'price' => (float)$i['price'], 'mrp' => $i['mrp'] !== null ? (float)$i['mrp'] : null, 'qty' => (int)$i['qty'],
        ], $items),
    ];
    if ($full) {
        $out['address'] = json_decode((string)$o['address'], true);
        $out['steps'] = $steps;
        $pay = q("SELECT * FROM payments WHERE purpose = 'order' AND ref_id = ? ORDER BY id DESC LIMIT 1", [$o['id']])->fetch();
        $out['payment'] = $pay ? payment_public($pay) : null;
    }
    return $out;
}

function h_create_order(): void
{
    $me = app_auth('user');
    $b = body();
    $addr = q('SELECT * FROM addresses WHERE id = ? AND user_id = ?', [(int)($b['address_id'] ?? 0), $me['id']])->fetch();
    if (!$addr) fail('Please select a delivery address');
    $method = in_array($b['payment_method'] ?? '', ['upi', 'card', 'netbanking', 'wallets', 'wallet', 'cod'], true) ? $b['payment_method'] : 'upi';
    [$sum, $err] = cart_summary($me['id'], $b['coupon'] ?? null);
    if (!$sum['items']) fail('Your cart is empty');
    if ($err) fail($err);
    if ($method === 'cod' && !$sum['cod_available']) fail('Cash on delivery is not available for this order amount');
    if ($method === 'wallet') {
        $bal = wallet_summary($me['id'])['balance'];
        if ($bal < $sum['total']) fail('Not enough wallet balance. Please add money or choose another payment method.');
    }

    $db = db();
    $db->beginTransaction();
    try {
        $code = 'AST' . date('Ymd') . '-' . random_int(1000, 9999);
        $status = in_array($method, ['cod', 'wallet'], true) ? 'placed' : 'pending_payment';
        $payStatus = $method === 'cod' ? 'cod' : ($method === 'wallet' ? 'paid' : 'pending');
        q('INSERT INTO orders (code, user_id, address, items_count, subtotal, discount, shipping, total, coupon_code, payment_method, payment_status, status, expected_from, expected_to, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, DATE_ADD(CURDATE(), INTERVAL 3 DAY), DATE_ADD(CURDATE(), INTERVAL 6 DAY), ?)', [
            $code, $me['id'], json_encode(address_public($addr)), $sum['count'], $sum['subtotal'], $sum['discount'], $sum['shipping'], $sum['total'],
            $sum['coupon']['code'] ?? null, $method, $payStatus, $status, now_sql(),
        ]);
        $orderId = (int)$db->lastInsertId();
        foreach ($sum['items'] as $i) {
            q('INSERT INTO order_items (order_id, product_id, name, subtitle, image, badges, price, mrp, qty) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                [$orderId, $i['id'], $i['name'], $i['subtitle'], $i['image'], implode(', ', $i['badges']), $i['price'], $i['mrp'], $i['qty']]);
            q('UPDATE products SET stock = GREATEST(0, stock - ?), sold_count = sold_count + ? WHERE id = ?', [$i['qty'], $i['qty'], $i['id']]);
        }
        q('DELETE FROM cart_items WHERE user_id = ?', [$me['id']]);
        if ($method === 'wallet') {
            wallet_debit($me['id'], $sum['total'], 'order', 'Store Order', $code, 'order', $orderId);
        }
        if ($status === 'placed') {
            order_timeline($orderId, 'placed');
            $placedOrderId = $orderId; // notified after commit
        }
        $db->commit();
        if (!empty($placedOrderId)) notify_order_placed((int)$placedOrderId);
    } catch (Throwable $e) {
        $db->rollBack();
        throw $e;
    }
    $payment = null;
    if ($status === 'pending_payment') $payment = create_payment($me['id'], 'order', $sum['total'], 0, $orderId, null, $method);
    $o = q('SELECT * FROM orders WHERE id = ?', [$orderId])->fetch();
    json_out(order_public($o, true) + ['new_payment' => $payment ? payment_public($payment) : null], 201);
}

function h_orders(): void
{
    $me = app_auth('user');
    $rows = q('SELECT * FROM orders WHERE user_id = ? ORDER BY id DESC LIMIT 100', [$me['id']])->fetchAll();
    json_out(['items' => array_map('order_public', $rows)]);
}

function h_order(string $id): void
{
    $me = app_auth('user');
    $o = q('SELECT * FROM orders WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$o) fail('Order not found', 404);
    json_out(order_public($o, true));
}

function h_cancel_order(string $id): void
{
    $me = app_auth('user');
    $o = q('SELECT * FROM orders WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$o) fail('Order not found', 404);
    if (!order_public($o)['can_cancel']) fail('This order can no longer be cancelled');
    $b = body();
    $reason = str_in($b, 'reason', 160) ?? 'Cancelled by customer';
    $comment = str_in($b, 'comment', 200);
    cancel_order($o, $comment ? "$reason - $comment" : $reason);
    json_out(order_public(q('SELECT * FROM orders WHERE id = ?', [$o['id']])->fetch(), true));
}

function cancel_order(array $o, string $reason): void
{
    q("UPDATE orders SET status = 'cancelled', cancel_reason = ? WHERE id = ?", [$reason, $o['id']]);
    order_timeline((int)$o['id'], 'cancelled');
    foreach (q('SELECT product_id, qty FROM order_items WHERE order_id = ?', [$o['id']])->fetchAll() as $i) {
        if ($i['product_id']) q('UPDATE products SET stock = stock + ?, sold_count = GREATEST(0, CAST(sold_count AS SIGNED) - ?) WHERE id = ?', [$i['qty'], $i['qty'], $i['product_id']]);
    }
    if ($o['payment_status'] === 'paid') {
        $toWallet = $o['payment_method'] === 'wallet';
        create_refund((int)$o['user_id'], 'Refund - Order Cancelled', 'order', (int)$o['id'], 'Order ' . $o['code'], (float)$o['total'],
            $toWallet ? 'wallet' : 'source', $o['payment_method'], $reason, $toWallet ? 'completed' : 'requested');
        q("UPDATE orders SET payment_status = 'refunded' WHERE id = ?", [$o['id']]);
    }
    notify_event('order_status', 'user', (int)$o['user_id'], ['code' => $o['code'], 'status' => 'cancelled', 'tracking' => ''], ['data' => ['type' => 'order', 'order_id' => (string)$o['id']]]);
}

function h_reorder(string $id): void
{
    $me = app_auth('user');
    $o = q('SELECT id FROM orders WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$o) fail('Order not found', 404);
    q('INSERT INTO cart_items (user_id, product_id, qty) SELECT ?, oi.product_id, oi.qty FROM order_items oi JOIN products p ON p.id = oi.product_id
       WHERE oi.order_id = ? AND p.is_active = 1 ON DUPLICATE KEY UPDATE qty = LEAST(10, cart_items.qty + VALUES(qty))', [$me['id'], $o['id']]);
    json_out(['ok' => true, 'cart_count' => cart_count()]);
}

/* ================= refunds ================= */

function create_refund(int $userId, string $title, string $refType, int $refId, string $refLabel, float $amount, string $to, ?string $method, ?string $reason, string $status = 'requested'): int
{
    $timeline = ['requested' => now_sql()];
    if ($status === 'completed') $timeline['completed'] = now_sql();
    q('INSERT INTO refunds (code, user_id, title, ref_type, ref_id, ref_label, amount, refund_to, payment_method, status, reason, timeline, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [gen_code('RFD'), $userId, $title, $refType, $refId, $refLabel, $amount, $to, $method, $status, $reason, json_encode($timeline), now_sql()]);
    $id = (int)db()->lastInsertId();
    if ($status === 'completed' && $to === 'wallet') wallet_credit($userId, $amount, 0, 'refund', 'Refund', $title, 'refund', $id);
    return $id;
}

const REFUND_STEPS = ['requested' => 'Refund Requested', 'under_review' => 'Under Review', 'initiated' => 'Refund Initiated', 'completed' => 'Refund Completed'];

function refund_public(array $r, bool $full = false): array
{
    $out = [
        'id' => (int)$r['id'], 'code' => $r['code'], 'title' => $r['title'], 'ref_type' => $r['ref_type'], 'ref_label' => $r['ref_label'],
        'amount' => (float)$r['amount'], 'refund_to' => $r['refund_to'], 'payment_method' => $r['payment_method'], 'status' => $r['status'],
        'reason' => $r['reason'], 'admin_note' => $r['admin_note'], 'created_at' => iso($r['created_at']),
    ];
    if ($full) {
        $t = json_decode((string)$r['timeline'], true) ?: [];
        $out['steps'] = array_map(fn($k, $label) => ['status' => $k, 'label' => $label, 'at' => isset($t[$k]) ? iso($t[$k]) : null, 'done' => isset($t[$k])],
            array_keys(REFUND_STEPS), REFUND_STEPS);
    }
    return $out;
}

function h_refunds(): void
{
    $me = app_auth('user');
    $where = 'user_id = ?';
    $args = [$me['id']];
    $st = $_GET['status'] ?? '';
    if ($st === 'processing') $where .= " AND status IN ('requested','under_review','initiated')";
    elseif (in_array($st, ['completed', 'failed', 'cancelled'], true)) { $where .= ' AND status = ?'; $args[] = $st; }
    $rows = q("SELECT * FROM refunds WHERE $where ORDER BY id DESC LIMIT 100", $args)->fetchAll();
    json_out(wallet_summary($me['id']) + ['items' => array_map('refund_public', $rows)]);
}

function h_refund(string $id): void
{
    $me = app_auth('user');
    $r = q('SELECT * FROM refunds WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$r) fail('Refund not found', 404);
    json_out(refund_public($r, true));
}

/* ================= notifications, support, pages ================= */

function unread_notifications(string $type, int $id): int
{
    return (int)q('SELECT COUNT(*) FROM notifications WHERE is_read = 0 AND owner_type = ? AND owner_id = ?', [$type, $id])->fetchColumn();
}

function h_notifications(): void
{
    $me = app_auth();
    $all = $me['role'] === 'user' ? 'all_users' : 'all_astrologers';
    $rows = q('SELECT * FROM notifications WHERE (owner_type = ? AND owner_id = ?) OR owner_type = ? ORDER BY id DESC LIMIT 100', [$me['role'], $me['id'], $all])->fetchAll();
    json_out(['items' => array_map(fn($n) => [
        'id' => (int)$n['id'], 'title' => $n['title'], 'body' => $n['body'], 'kind' => $n['kind'],
        'is_read' => (bool)$n['is_read'] || $n['owner_type'] === $all, 'created_at' => iso($n['created_at']),
    ], $rows)]);
}

function h_notifications_read(): void
{
    $me = app_auth();
    q('UPDATE notifications SET is_read = 1 WHERE owner_type = ? AND owner_id = ?', [$me['role'], $me['id']]);
    json_out(['ok' => true]);
}

function h_support_create(): void
{
    $me = app_auth();
    $b = body();
    $subject = str_in($b, 'subject', 160);
    $message = str_in($b, 'message', 3000);
    if (!$subject || !$message) fail('Please enter a subject and describe your issue');
    q('INSERT INTO support_tickets (owner_type, owner_id, owner_name, subject, message, priority, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [$me['role'], $me['id'], $me['row']['name'] ?? '', $subject, $message, in_array($b['priority'] ?? '', ['low', 'medium', 'high'], true) ? $b['priority'] : 'medium', now_sql()]);
    json_out(['ok' => true, 'id' => (int)db()->lastInsertId()], 201);
}

function h_support_list(): void
{
    $me = app_auth();
    $rows = q('SELECT * FROM support_tickets WHERE owner_type = ? AND owner_id = ? ORDER BY id DESC LIMIT 50', [$me['role'], $me['id']])->fetchAll();
    json_out(['items' => array_map(fn($t) => [
        'id' => (int)$t['id'], 'subject' => $t['subject'], 'message' => $t['message'], 'status' => $t['status'],
        'admin_reply' => $t['admin_reply'], 'created_at' => iso($t['created_at']),
    ], $rows)]);
}

const PAGE_KEYS = [
    'terms' => 'Terms & Conditions', 'privacy' => 'Privacy Policy', 'refund' => 'Refund & Cancellation Policy',
    'shipping' => 'Shipping & Delivery', 'disclaimer' => 'Disclaimer', 'guidelines' => 'Community Guidelines', 'about' => 'About Astrovani', 'faq' => 'FAQs',
];

function h_page(string $key): void
{
    if (!isset(PAGE_KEYS[$key])) fail('Page not found', 404);
    json_out(['key' => $key, 'title' => PAGE_KEYS[$key], 'body' => app_setting('page_' . $key, ''), 'updated_at' => iso(app_setting('page_' . $key . '_updated', '') ?: null)]);
}

/* ================= pandit app ================= */

const ASTRO_DOCS = ['id_proof' => 'Government ID Proof', 'certificate' => 'Certificate / Degree', 'experience_proof' => 'Experience Proof', 'profile_photo' => 'Profile Photo'];

function astro_docs(array $a): array
{
    $saved = json_decode((string)($a['documents'] ?? ''), true) ?: [];
    $out = [];
    foreach (ASTRO_DOCS as $k => $label) {
        $d = $saved[$k] ?? null;
        $out[] = ['key' => $k, 'label' => $label, 'path' => $d['path'] ?? ($k === 'profile_photo' ? $a['photo'] : null),
                  'status' => $d['status'] ?? (($k === 'profile_photo' && $a['photo']) ? 'verified' : 'missing')];
    }
    return $out;
}

function store_astro_docs(array $a): void
{
    $docs = json_decode((string)($a['documents'] ?? ''), true) ?: [];
    foreach (array_keys(ASTRO_DOCS) as $k) {
        $files = uploaded_files($k);
        if (!$files) continue;
        // ID documents are private (uploads/astro_docs is not web-readable); the photo is public.
        $path = save_image($files[0], $k === 'profile_photo' ? 'astrologers' : 'astro_docs');
        if ($k === 'profile_photo') {
            q('UPDATE astrologers SET photo = ? WHERE id = ?', [$path, $a['id']]);
        }
        $docs[$k] = ['path' => $path, 'status' => 'under_review'];
    }
    q('UPDATE astrologers SET documents = ? WHERE id = ?', [json_encode($docs), $a['id']]);
}

function h_pandit_register(): void
{
    $b = body();
    $name = str_in($b, 'name', 120);
    $email = str_in($b, 'email', 150);
    $phone = normalize_phone((string)($b['phone'] ?? ''));
    $password = (string)($b['password'] ?? '');
    if (!$name) fail('Please enter your full name');
    if (!$email || !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Please enter a valid email');
    if (strlen($phone) < 10) fail('Please enter a valid mobile number');
    if (strlen($password) < 6) fail('Password must be at least 6 characters');
    if (empty($b['accept_terms'])) fail('Please accept the terms to continue');
    if (q('SELECT 1 FROM astrologers WHERE email = ? OR phone = ?', [$email, $phone])->fetch()) fail('An account with this email or mobile already exists. Please log in.');

    $birth = str_in($b, 'birth_date', 10);
    q("INSERT INTO astrologers (name, designation, email, phone, password_hash, gender, city, birth_date, experience_years, languages, skills, short_bio, bio,
                                chat_rate, audio_rate, call_rate, is_visible, approval_status, is_online)
       VALUES (?, 'Astrologer', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 'pending', 0)", [
        $name, $email, $phone, password_hash($password, PASSWORD_DEFAULT), str_in($b, 'gender', 20), str_in($b, 'city', 120),
        $birth && preg_match('/^\d{4}-\d{2}-\d{2}$/', $birth) ? $birth : null, (int)($b['experience_years'] ?? 0),
        list_input($b['languages'] ?? []), list_input($b['skills'] ?? []), str_in($b, 'short_bio', 255), str_in($b, 'bio', 5000),
        (float)($b['chat_rate'] ?? 0), (float)($b['audio_rate'] ?? 0), (float)($b['call_rate'] ?? 0),
    ]);
    $id = (int)db()->lastInsertId();
    store_astro_docs(q('SELECT * FROM astrologers WHERE id = ?', [$id])->fetch());
    notify_event('astro_welcome', 'astrologer', $id, [], ['dedupe' => 'welcome:a:' . $id]);
    json_out(['token' => issue_app_token('astrologer', $id)] + account_payload('astrologer', q('SELECT * FROM astrologers WHERE id = ?', [$id])->fetch()), 201);
}

function h_pandit_documents(): void
{
    $me = app_auth('astrologer');
    store_astro_docs($me['row']);
    if ($me['row']['approval_status'] === 'rejected') q("UPDATE astrologers SET approval_status = 'pending' WHERE id = ?", [$me['id']]);
    h_pandit_verification();
}

function h_pandit_verification(): void
{
    $me = app_auth('astrologer');
    $a = q('SELECT * FROM astrologers WHERE id = ?', [$me['id']])->fetch();
    json_out(['status' => $a['approval_status'], 'reject_reason' => $a['reject_reason'], 'documents' => astro_docs($a),
              'personal_details' => 'verified', 'created_at' => iso($a['created_at'])]);
}

function astro_balance(int $astroId): array
{
    $earned = (float)q("SELECT COALESCE(SUM(astro_earning), 0) FROM consultations WHERE astrologer_id = ? AND status = 'completed'", [$astroId])->fetchColumn() + gift_earnings($astroId);
    $withdrawn = (float)q("SELECT COALESCE(SUM(amount), 0) FROM withdrawals WHERE astrologer_id = ? AND status IN ('requested','processing','paid')", [$astroId])->fetchColumn();
    $paid = (float)q("SELECT COALESCE(SUM(amount), 0) FROM withdrawals WHERE astrologer_id = ? AND status = 'paid'", [$astroId])->fetchColumn();
    return ['total_earnings' => round($earned, 2), 'available' => round(max(0, $earned - $withdrawn), 2), 'total_paid' => round($paid, 2), 'pending_payout' => round($withdrawn - $paid, 2)];
}

function h_pandit_earnings(): void
{
    $me = app_auth('astrologer');
    $id = $me['id'];
    // Consultation earnings + gifts received
    $sumSince = fn(string $since) => (float)q("SELECT COALESCE(SUM(astro_earning), 0) FROM consultations WHERE astrologer_id = ? AND status = 'completed' AND created_at >= ?", [$id, $since])->fetchColumn() + gift_earnings($id, $since);
    $countSince = fn(string $since) => (int)q("SELECT COUNT(*) FROM consultations WHERE astrologer_id = ? AND status = 'completed' AND created_at >= ?", [$id, $since])->fetchColumn();
    $daily = [];
    for ($i = 6; $i >= 0; $i--) $daily[date('Y-m-d', strtotime("-$i day"))] = 0.0;
    foreach (q("SELECT DATE(created_at) d, SUM(astro_earning) s FROM consultations WHERE astrologer_id = ? AND status = 'completed' AND created_at >= (CURDATE() - INTERVAL 6 DAY) GROUP BY DATE(created_at)", [$id])->fetchAll() as $r) {
        $daily[$r['d']] = (float)$r['s'];
    }
    foreach (q('SELECT DATE(created_at) d, SUM(astro_earning) s FROM gift_sends WHERE astrologer_id = ? AND created_at >= (CURDATE() - INTERVAL 6 DAY) GROUP BY DATE(created_at)', [$id])->fetchAll() as $r) {
        if (isset($daily[$r['d']])) $daily[$r['d']] += (float)$r['s'];
    }
    $recent = q("SELECT c.*, u.name AS user_name FROM consultations c JOIN app_users u ON u.id = c.user_id WHERE c.astrologer_id = ? AND c.status = 'completed' ORDER BY c.id DESC LIMIT 20", [$id])->fetchAll();
    $a = q('SELECT * FROM astrologers WHERE id = ?', [$id])->fetch();
    json_out(astro_balance($id) + [
        'today' => $sumSince(date('Y-m-d 00:00:00')), 'today_count' => $countSince(date('Y-m-d 00:00:00')),
        'week' => $sumSince(date('Y-m-d 00:00:00', strtotime('monday this week'))), 'week_count' => $countSince(date('Y-m-d 00:00:00', strtotime('monday this week'))),
        'month' => $sumSince(date('Y-m-01 00:00:00')), 'month_count' => $countSince(date('Y-m-01 00:00:00')),
        'year' => $sumSince(date('Y-01-01 00:00:00')),
        'gifts_month' => round(gift_earnings($id, date('Y-m-01 00:00:00')), 2),
        'gifts_total' => round(gift_earnings($id), 2),
        'commission_percent' => commission_for($id),
        'gross_month' => (float)q("SELECT COALESCE(SUM(amount), 0) FROM consultations WHERE astrologer_id = ? AND status = 'completed' AND created_at >= ?", [$id, date('Y-m-01 00:00:00')])->fetchColumn(),
        'daily' => array_map(fn($d, $v) => ['date' => $d, 'amount' => $v], array_keys($daily), $daily),
        'recent' => array_map(fn($c) => [
            'id' => (int)$c['id'], 'type' => $c['type'], 'user_name' => $c['user_name'], 'duration_seconds' => (int)$c['duration_seconds'],
            'amount' => (float)$c['amount'], 'earning' => (float)$c['astro_earning'], 'created_at' => iso($c['created_at']),
        ], $recent),
        'bank' => ['bank_name' => $a['bank_name'], 'bank_account' => $a['bank_account'] ? '••••' . substr($a['bank_account'], -4) : null,
                   'bank_ifsc' => $a['bank_ifsc'], 'bank_holder' => $a['bank_holder'], 'upi_id' => $a['upi_id']],
        'min_withdrawal' => (float)app_setting('min_withdrawal', '500'),
    ]);
}

function h_pandit_withdrawals(): void
{
    $me = app_auth('astrologer');
    $rows = q('SELECT * FROM withdrawals WHERE astrologer_id = ? ORDER BY id DESC LIMIT 100', [$me['id']])->fetchAll();
    json_out(astro_balance($me['id']) + ['items' => array_map(fn($w) => [
        'id' => (int)$w['id'], 'amount' => (float)$w['amount'], 'method' => $w['method'], 'status' => $w['status'],
        'admin_note' => $w['admin_note'], 'paid_ref' => $w['paid_ref'], 'created_at' => iso($w['created_at']),
    ], $rows)]);
}

function h_pandit_withdraw(): void
{
    $me = app_auth('astrologer');
    $a = $me['row'];
    $amount = round((float)(body()['amount'] ?? 0), 2);
    $min = (float)app_setting('min_withdrawal', '500');
    if ($amount < $min) fail("Minimum withdrawal amount is ₹$min");
    if ($amount > astro_balance($me['id'])['available']) fail('Amount is more than your available balance');
    if (!$a['bank_account'] && !$a['upi_id']) fail('Please add your bank account or UPI ID first');
    $method = $a['bank_account'] ? ($a['bank_name'] ?: 'Bank') . ' ••••' . substr($a['bank_account'], -4) : 'UPI ' . $a['upi_id'];
    q('INSERT INTO withdrawals (astrologer_id, amount, method, created_at) VALUES (?, ?, ?, ?)', [$me['id'], $amount, $method, now_sql()]);
    h_pandit_withdrawals();
}

function h_pandit_bank(): void
{
    $me = app_auth('astrologer');
    $b = body();
    $acc = preg_replace('/\D/', '', (string)($b['bank_account'] ?? ''));
    $ifsc = strtoupper(trim((string)($b['bank_ifsc'] ?? '')));
    if ($acc !== '' && (strlen($acc) < 8 || !preg_match('/^[A-Z]{4}0[A-Z0-9]{6}$/', $ifsc))) fail('Please enter a valid account number and IFSC code');
    q('UPDATE astrologers SET bank_name = ?, bank_account = ?, bank_ifsc = ?, bank_holder = ?, upi_id = ? WHERE id = ?', [
        str_in($b, 'bank_name', 120), $acc ?: null, $ifsc ?: null, str_in($b, 'bank_holder', 120), str_in($b, 'upi_id', 80), $me['id'],
    ]);
    h_pandit_earnings();
}

function h_pandit_availability(): void
{
    $me = app_auth('astrologer');
    json_out(['days' => astro_availability($me['row']), 'break_until' => iso($me['row']['break_until']), 'auto_reply' => $me['row']['auto_reply']]);
}

function h_pandit_save_availability(): void
{
    $me = app_auth('astrologer');
    $days = body()['days'] ?? [];
    $current = astro_availability($me['row']);
    $clean = [];
    foreach (DAY_KEYS as $d) {
        $x = $days[$d] ?? $current[$d];
        $from = preg_match('/^\d{2}:\d{2}$/', (string)($x['from'] ?? '')) ? $x['from'] : '09:00';
        $to = preg_match('/^\d{2}:\d{2}$/', (string)($x['to'] ?? '')) ? $x['to'] : '21:00';
        if ($to <= $from) fail('End time must be after start time for ' . ucfirst($d));
        $clean[$d] = ['on' => !empty($x['on']), 'from' => $from, 'to' => $to];
    }
    q('UPDATE astrologers SET availability = ? WHERE id = ?', [json_encode($clean), $me['id']]);
    json_out(['days' => $clean]);
}

/** Pandit profile settings (rates, services, bio, auto reply, break). */
function h_pandit_profile(): void
{
    $me = app_auth('astrologer');
    $b = body();
    $a = $me['row'];
    $rate = fn($k) => array_key_exists($k, $b) ? max(0, min(1000, (float)$b[$k])) : (float)$a[$k];
    $flag = fn($k) => array_key_exists($k, $b) ? (!empty($b[$k]) ? 1 : 0) : (int)$a[$k];
    $breakUntil = $a['break_until'];
    if (array_key_exists('break_minutes', $b)) {
        $m = (int)$b['break_minutes'];
        $breakUntil = $m > 0 ? date('Y-m-d H:i:s', time() + $m * 60) : null;
    }
    q('UPDATE astrologers SET short_bio = ?, bio = ?, languages = ?, skills = ?, chat_rate = ?, audio_rate = ?, call_rate = ?,
          chat_enabled = ?, audio_enabled = ?, call_enabled = ?, auto_reply = ?, break_until = ?, phone = ?, city = ? WHERE id = ?', [
        array_key_exists('short_bio', $b) ? str_in($b, 'short_bio', 255) : $a['short_bio'],
        array_key_exists('bio', $b) ? str_in($b, 'bio', 5000) : $a['bio'],
        array_key_exists('languages', $b) ? list_input($b['languages']) : $a['languages'],
        array_key_exists('skills', $b) ? list_input($b['skills']) : $a['skills'],
        $rate('chat_rate'), $rate('audio_rate'), $rate('call_rate'),
        $flag('chat_enabled'), $flag('audio_enabled'), $flag('call_enabled'),
        array_key_exists('auto_reply', $b) ? str_in($b, 'auto_reply', 500) : $a['auto_reply'], $breakUntil,
        array_key_exists('phone', $b) ? str_in($b, 'phone', 30) : $a['phone'],
        array_key_exists('city', $b) ? str_in($b, 'city', 120) : $a['city'], $me['id'],
    ]);
    json_out(account_payload('astrologer', q('SELECT * FROM astrologers WHERE id = ?', [$me['id']])->fetch()));
}

function h_pandit_reviews(): void
{
    $me = app_auth('astrologer');
    $rows = q('SELECT r.*, u.name FROM astro_reviews r JOIN app_users u ON u.id = r.user_id WHERE r.astrologer_id = ? ORDER BY r.id DESC LIMIT 100', [$me['id']])->fetchAll();
    $dist = array_fill(1, 5, 0);
    foreach ($rows as $r) $dist[(int)$r['rating']]++;
    $a = q('SELECT rating, rating_count FROM astrologers WHERE id = ?', [$me['id']])->fetch();
    json_out(['rating' => round((float)$a['rating'], 1), 'count' => (int)$a['rating_count'], 'distribution' => $dist,
        'items' => array_map(fn($r) => ['id' => (int)$r['id'], 'name' => $r['name'], 'rating' => (int)$r['rating'], 'comment' => $r['comment'], 'created_at' => iso($r['created_at'])], $rows)]);
}

function h_pandit_appointments(): void
{
    $me = app_auth('astrologer');
    $GLOBALS['__astro_view'] = true;
    $where = 'astrologer_id = ?';
    $args = [$me['id']];
    if (!empty($_GET['date'])) { $where .= ' AND slot_date = ?'; $args[] = $_GET['date']; }
    if (!empty($_GET['month']) && preg_match('/^\d{4}-\d{2}$/', $_GET['month'])) {
        $where .= ' AND slot_date >= ? AND slot_date < ?';
        array_push($args, $_GET['month'] . '-01', date('Y-m-01', strtotime($_GET['month'] . '-01 +1 month')));
    }
    $rows = q("SELECT * FROM appointments WHERE $where ORDER BY slot_date, slot_time LIMIT 300", $args)->fetchAll();
    json_out(['items' => array_map('appointment_public', $rows)]);
}

function h_pandit_update_appointment(string $id): void
{
    $me = app_auth('astrologer');
    $p = my_appointment($me, (int)$id);
    $status = (string)(body()['status'] ?? '');
    if (!in_array($status, ['confirmed', 'completed', 'rejected'], true)) fail('Invalid status');
    if ($status === 'rejected') {
        if (!in_array($p['status'], ['pending', 'confirmed'], true)) fail('This appointment is already ' . $p['status']);
        cancel_appointment($me, $p, str_in(body(), 'reason', 160) ?? 'Declined by astrologer');
    } else {
        q('UPDATE appointments SET status = ? WHERE id = ?', [$status, $p['id']]);
    }
    $GLOBALS['__astro_view'] = true;
    json_out(appointment_public(q('SELECT * FROM appointments WHERE id = ?', [$p['id']])->fetch()));
}

/** Incoming consultation requests: ringing calls + chats waiting for a reply. */
function h_pandit_requests(): void
{
    $me = app_auth('astrologer');
    $calls = [];
    foreach (q("SELECT * FROM consultations WHERE astrologer_id = ? AND type IN ('video','audio') AND status = 'ringing' ORDER BY id DESC", [$me['id']])->fetchAll() as $c) {
        $c = refresh_call($c);
        if ($c['status'] === 'ringing') $calls[] = call_payload($c, 'astrologer');
    }
    $chats = q("SELECT c.id, c.user_id, u.name, m.body, m.created_at FROM conversations c JOIN app_users u ON u.id = c.user_id
                JOIN messages m ON m.id = c.last_message_id WHERE c.astrologer_id = ? AND m.sender_type = 'user' AND m.id > c.astro_last_read_id
                ORDER BY m.id DESC LIMIT 30", [$me['id']])->fetchAll();
    json_out([
        'calls' => $calls,
        'chats' => array_map(fn($c) => ['conversation_id' => (int)$c['id'], 'user' => ['id' => (int)$c['user_id'], 'name' => $c['name']], 'last_message' => $c['body'], 'created_at' => iso($c['created_at'])], $chats),
        'appointments_today' => (int)q("SELECT COUNT(*) FROM appointments WHERE astrologer_id = ? AND slot_date = CURDATE() AND status IN ('pending','confirmed')", [$me['id']])->fetchColumn(),
    ]);
}

/* ================= admin ================= */

function h_admin_dashboard(): void
{
    require_admin();
    $from = $_GET['from'] ?? date('Y-m-d', strtotime('-29 day'));
    $to = $_GET['to'] ?? date('Y-m-d');
    $range = [$from . ' 00:00:00', $to . ' 23:59:59'];
    $prevFrom = date('Y-m-d 00:00:00', strtotime($from) - (strtotime($to) - strtotime($from)) - 86400);
    $prev = [$prevFrom, date('Y-m-d 23:59:59', strtotime($from) - 86400)];
    $count = fn(string $sql, array $r) => (float)q($sql, $r)->fetchColumn();
    $growth = fn(float $now, float $before) => $before > 0 ? round(($now - $before) / $before * 100, 1) : ($now > 0 ? 100.0 : 0.0);

    $metrics = [
        'users' => ['SELECT COUNT(*) FROM app_users', 'SELECT COUNT(*) FROM app_users WHERE created_at BETWEEN ? AND ?'],
        'astrologers' => ["SELECT COUNT(*) FROM astrologers WHERE approval_status = 'approved'", 'SELECT COUNT(*) FROM astrologers WHERE created_at BETWEEN ? AND ?'],
        'consultations' => ["SELECT COUNT(*) FROM consultations WHERE status = 'completed'", "SELECT COUNT(*) FROM consultations WHERE status = 'completed' AND created_at BETWEEN ? AND ?"],
        'orders' => ["SELECT COUNT(*) FROM orders WHERE status <> 'cancelled'", "SELECT COUNT(*) FROM orders WHERE status <> 'cancelled' AND created_at BETWEEN ? AND ?"],
        'revenue' => [null, "SELECT (SELECT COALESCE(SUM(amount),0) FROM payments WHERE status = 'success' AND paid_at BETWEEN ? AND ?)"],
        'payouts' => ["SELECT COALESCE(SUM(amount),0) FROM withdrawals WHERE status = 'paid'", "SELECT COALESCE(SUM(amount),0) FROM withdrawals WHERE status = 'paid' AND updated_at BETWEEN ? AND ?"],
    ];
    $cards = [];
    foreach ($metrics as $k => [$totalSql, $rangeSql]) {
        $now = $count($rangeSql, $range);
        $cards[$k] = ['total' => $totalSql ? $count($totalSql, []) : $now, 'period' => $now, 'growth' => $growth($now, $count($rangeSql, $prev))];
    }

    $days = [];
    for ($t = strtotime($from); $t <= strtotime($to); $t += 86400) $days[date('Y-m-d', $t)] = ['consultations' => 0.0, 'products' => 0.0, 'wallet' => 0.0];
    foreach (q("SELECT DATE(created_at) d, SUM(amount) s FROM consultations WHERE status = 'completed' AND created_at BETWEEN ? AND ? GROUP BY DATE(created_at)", $range)->fetchAll() as $r) {
        if (isset($days[$r['d']])) $days[$r['d']]['consultations'] = (float)$r['s'];
    }
    foreach (q("SELECT DATE(created_at) d, SUM(total) s FROM orders WHERE status <> 'cancelled' AND created_at BETWEEN ? AND ? GROUP BY DATE(created_at)", $range)->fetchAll() as $r) {
        if (isset($days[$r['d']])) $days[$r['d']]['products'] = (float)$r['s'];
    }
    foreach (q("SELECT DATE(paid_at) d, SUM(amount) s FROM payments WHERE purpose = 'wallet' AND status = 'success' AND paid_at BETWEEN ? AND ? GROUP BY DATE(paid_at)", $range)->fetchAll() as $r) {
        if (isset($days[$r['d']])) $days[$r['d']]['wallet'] = (float)$r['s'];
    }

    $months = [];
    for ($i = 5; $i >= 0; $i--) {
        $start = date('Y-m-01', strtotime("first day of -$i month"));
        $span = [$start, date('Y-m-01', strtotime("$start +1 month"))];
        $months[] = [
            'month' => date('M', strtotime($start)),
            'users' => (int)q('SELECT COUNT(*) FROM app_users WHERE created_at >= ? AND created_at < ?', $span)->fetchColumn(),
            'astrologers' => (int)q('SELECT COUNT(*) FROM astrologers WHERE created_at >= ? AND created_at < ?', $span)->fetchColumn(),
        ];
    }
    $types = [];
    foreach (q("SELECT type, COUNT(*) c FROM consultations WHERE status = 'completed' AND created_at BETWEEN ? AND ? GROUP BY type", $range)->fetchAll() as $r) $types[$r['type']] = (int)$r['c'];
    $types['appointment'] = (int)q("SELECT COUNT(*) FROM appointments WHERE created_at BETWEEN ? AND ?", $range)->fetchColumn();

    $recentCons = q("SELECT c.id, c.type, c.status, c.duration_seconds, c.amount, c.created_at, u.name AS user_name, a.name AS astrologer_name
                     FROM consultations c JOIN app_users u ON u.id = c.user_id JOIN astrologers a ON a.id = c.astrologer_id
                     WHERE c.status NOT IN ('ringing') ORDER BY c.id DESC LIMIT 6")->fetchAll();
    $recentOrders = q("SELECT o.id, o.code, o.total, o.status, o.created_at, u.name AS user_name,
                       (SELECT name FROM order_items WHERE order_id = o.id ORDER BY id LIMIT 1) AS product
                       FROM orders o JOIN app_users u ON u.id = o.user_id ORDER BY o.id DESC LIMIT 6")->fetchAll();
    $pendingAstro = q("SELECT id, name, designation, photo, skills, created_at FROM astrologers WHERE approval_status = 'pending' ORDER BY id DESC LIMIT 6")->fetchAll();
    $tickets = q("SELECT id, owner_name, subject, priority, status, created_at FROM support_tickets ORDER BY FIELD(status,'open','in_progress','resolved','closed'), id DESC LIMIT 6")->fetchAll();

    json_out([
        'range' => ['from' => $from, 'to' => $to], 'cards' => $cards,
        'revenue_daily' => array_map(fn($d, $v) => ['date' => $d] + $v, array_keys($days), $days),
        'growth_monthly' => $months, 'consultation_types' => $types,
        'users_by_city' => q("SELECT COALESCE(NULLIF(city, ''), 'Unknown') AS city, COUNT(*) AS total FROM app_users GROUP BY city ORDER BY total DESC LIMIT 6")->fetchAll(),
        'recent_consultations' => $recentCons, 'recent_orders' => $recentOrders,
        'pending' => [
            'astrologers' => array_map(fn($a) => $a + ['skills' => json_list($a['skills'])], $pendingAstro),
            'astrologers_count' => (int)q("SELECT COUNT(*) FROM astrologers WHERE approval_status = 'pending'")->fetchColumn(),
            'payments_count' => (int)q("SELECT COUNT(*) FROM payments WHERE status = 'submitted'")->fetchColumn(),
            'withdrawals_count' => (int)q("SELECT COUNT(*) FROM withdrawals WHERE status = 'requested'")->fetchColumn(),
            'refunds_count' => (int)q("SELECT COUNT(*) FROM refunds WHERE status IN ('requested','under_review')")->fetchColumn(),
            'low_stock' => (int)q('SELECT COUNT(*) FROM products WHERE is_active = 1 AND stock <= 5')->fetchColumn(),
        ],
        'tickets' => $tickets,
        'system' => [
            ['name' => 'Database', 'ok' => true],
            ['name' => 'Payment Gateway', 'ok' => app_setting('payment_gateway', 'test') !== 'razorpay' || !empty((cfg('razorpay') ?: [])['key_id']), 'note' => app_setting('payment_gateway', 'test')],
            ['name' => 'Live Call & Chat (Agora)', 'ok' => !empty((cfg('agora') ?: [])['app_id'])],
            ['name' => 'Mobile OTP (' . str_replace(['whatsapp_sms', 'whatsapp', 'sms'], ['WhatsApp + SMS', 'WhatsApp', 'SMS'], login_setting('otp_channel')) . ')', 'ok' => login_otp_ready(), 'note' => login_otp_ready() ? null : 'test mode'],
            ['name' => 'Email (SMTP)', 'ok' => app_setting('smtp_host') !== '', 'note' => app_setting('smtp_host') !== '' ? null : 'server mail()'],
            ['name' => 'Storage (uploads)', 'ok' => is_writable(__DIR__ . '/../uploads')],
        ],
    ]);
}

function h_admin_astro_approval(string $id): void
{
    require_admin();
    $b = body();
    $status = in_array($b['status'] ?? '', ['approved', 'rejected', 'pending'], true) ? $b['status'] : fail('Invalid status');
    $a = q('SELECT * FROM astrologers WHERE id = ?', [(int)$id])->fetch();
    if (!$a) fail('Astrologer not found', 404);
    $docs = json_decode((string)$a['documents'], true) ?: [];
    foreach ($docs as &$d) $d['status'] = $status === 'approved' ? 'verified' : ($status === 'rejected' ? 'rejected' : $d['status']);
    unset($d);
    q('UPDATE astrologers SET approval_status = ?, reject_reason = ?, is_visible = ?, documents = ? WHERE id = ?',
        [$status, $status === 'rejected' ? str_in($b, 'reason', 255) : null, $status === 'approved' ? 1 : 0, json_encode($docs), $a['id']]);
    notify_event('astro_approval', 'astrologer', (int)$a['id'], [
        'status' => $status === 'approved' ? 'approved' : ($status === 'rejected' ? 'not approved' : 'under review'),
        'reason' => $status === 'approved' ? 'You can now go online and start taking consultations.' : ($b['reason'] ?? 'Please check your documents.'),
    ]);
    json_out(['ok' => true]);
}

/** Streams a private verification document to the admin panel. */
function h_admin_astro_doc(string $id, string $key): void
{
    require_admin();
    $a = q('SELECT documents FROM astrologers WHERE id = ?', [(int)$id])->fetch();
    $path = (json_decode((string)($a['documents'] ?? ''), true) ?: [])[$key]['path'] ?? null;
    $full = $path && strpos($path, '..') === false ? __DIR__ . '/../' . $path : null;
    if (!$full || !is_file($full)) fail('Document not found', 404);
    header('Content-Type: ' . (mime_content_type($full) ?: 'application/octet-stream'));
    header('Cache-Control: private, no-store');
    readfile($full);
    exit;
}

function h_admin_astro_docs(string $id): void
{
    require_admin();
    $a = q('SELECT * FROM astrologers WHERE id = ?', [(int)$id])->fetch();
    if (!$a) fail('Astrologer not found', 404);
    json_out(['status' => $a['approval_status'], 'reject_reason' => $a['reject_reason'], 'documents' => astro_docs($a)]);
}

function h_admin_wallet_adjust(string $id): void
{
    require_admin();
    $b = body();
    $u = q('SELECT * FROM app_users WHERE id = ?', [(int)$id])->fetch();
    if (!$u) fail('User not found', 404);
    $amount = round(abs((float)($b['amount'] ?? 0)), 2);
    if ($amount <= 0) fail('Enter an amount');
    $note = str_in($b, 'note', 200) ?? 'Adjusted by admin';
    $isBonus = !empty($b['bonus']);
    if (($b['direction'] ?? 'credit') === 'debit') {
        wallet_debit((int)$u['id'], $amount, 'adjustment', 'Wallet Adjustment', $note);
    } else {
        wallet_credit((int)$u['id'], $isBonus ? 0 : $amount, $isBonus ? $amount : 0, $isBonus ? 'bonus' : 'adjustment', $isBonus ? 'Bonus Credit' : 'Wallet Credit', $note);
        notify('user', (int)$u['id'], 'Wallet credited', "₹$amount has been added to your wallet. $note", 'wallet');
    }
    log_activity('user', (int)$u['id'], 'wallet_adjusted', (($b['direction'] ?? 'credit') === 'debit' ? 'Debited' : 'Credited') . " ₹$amount · $note", admin_actor());
    json_out(wallet_summary((int)$u['id']));
}

/* ---------- admin resource hooks ---------- */

function hook_order(array $row, ?array $before): void
{
    if (!$before || $before['status'] === $row['status']) return;
    if ($row['status'] === 'cancelled') {
        q('UPDATE orders SET status = ? WHERE id = ?', [$before['status'], $row['id']]);
        cancel_order($row, $row['cancel_reason'] ?: 'Cancelled by store');
        return;
    }
    $steps = array_slice(ORDER_STEPS, 0, array_search($row['status'], ORDER_STEPS, true) + 1);
    foreach ($steps as $s) order_timeline((int)$row['id'], $s);
    $labels = ['confirmed' => 'confirmed', 'processing' => 'being processed', 'shipped' => 'shipped', 'out_for_delivery' => 'out for delivery', 'delivered' => 'delivered'];
    if (isset($labels[$row['status']])) {
        notify_event('order_status', 'user', (int)$row['user_id'], ['code' => $row['code'], 'status' => $labels[$row['status']], 'tracking' => $row['tracking_id'] ? 'Tracking: ' . $row['tracking_id'] : ''],
            ['data' => ['type' => 'order', 'order_id' => (string)$row['id']]]);
    }
    if ($row['status'] === 'delivered' && $row['payment_status'] === 'cod') q("UPDATE orders SET payment_status = 'paid' WHERE id = ?", [$row['id']]);
}

function hook_refund(array $row, ?array $before): void
{
    if (!$row['code']) q('UPDATE refunds SET code = ? WHERE id = ?', [gen_code('RFD'), $row['id']]);
    if ($before && $before['status'] === $row['status']) return;
    $t = json_decode((string)$row['timeline'], true) ?: [];
    foreach (array_keys(REFUND_STEPS) as $s) {
        if (!isset($t[$s])) $t[$s] = now_sql();
        if ($s === $row['status']) break;
    }
    if (in_array($row['status'], ['failed', 'cancelled'], true)) $t[$row['status']] = now_sql();
    q('UPDATE refunds SET timeline = ? WHERE id = ?', [json_encode($t), $row['id']]);
    if ($row['status'] === 'completed' && $row['refund_to'] === 'wallet') {
        wallet_credit((int)$row['user_id'], (float)$row['amount'], 0, 'refund', 'Refund', $row['title'], 'refund', (int)$row['id']);
    }
    notify_event('refund_update', 'user', (int)$row['user_id'], ['title' => $row['title'], 'amount' => number_format((float)$row['amount']), 'status' => str_replace('_', ' ', $row['status'])], ['data' => ['type' => 'wallet']]);
}

function hook_payment(array $row, ?array $before): void
{
    if (!$before || $before['status'] === $row['status']) return;
    if ($row['status'] === 'success') {
        q('UPDATE payments SET status = ? WHERE id = ?', [$before['status'], $row['id']]);
        apply_payment(q('SELECT * FROM payments WHERE id = ?', [$row['id']])->fetch());
    } elseif ($row['status'] === 'failed') {
        notify_event('payment_failed', 'user', (int)$row['user_id'], ['amount' => number_format((float)$row['amount'])], ['data' => ['type' => 'wallet']]);
    }
}

function hook_withdrawal(array $row, ?array $before): void
{
    if (!$before || $before['status'] === $row['status']) return;
    notify_event('astro_payout', 'astrologer', (int)$row['astrologer_id'], ['amount' => number_format((float)$row['amount']), 'status' => $row['status'], 'method' => $row['method']]);
}

function hook_ticket(array $row, ?array $before): void
{
    if ($before && $row['admin_reply'] && $row['admin_reply'] !== $before['admin_reply']) {
        notify_event($row['owner_type'] === 'astrologer' ? 'astro_support_reply' : 'support_reply', $row['owner_type'], (int)$row['owner_id'],
            ['subject' => $row['subject'], 'reply' => mb_substr($row['admin_reply'], 0, 1000)], ['data' => ['type' => 'support', 'ticket_id' => (string)$row['id']]]);
    }
}
