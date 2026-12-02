<?php
declare(strict_types=1);

/* ================= login methods (Admin → App Settings → Login methods) ================= */

const LOGIN_SETTING_KEYS = [
    'login_user_mobile', 'login_user_email', 'login_user_google',
    'login_astro_mobile', 'login_astro_email', 'login_astro_google',
    'otp_channel', 'google_client_id',
    'whatsapp_phone_number_id', 'whatsapp_template', 'whatsapp_template_lang',
    'whatsapp_token', 'sms_api_url',
    'email_verify_required', 'mail_from_email', 'mail_from_name', 'smtp_host', 'smtp_port', 'smtp_secure', 'smtp_user', 'smtp_pass',
];

/** Never sent to the apps or the public /settings endpoint; the admin only sees whether they are set. */
const LOGIN_SECRET_KEYS = ['whatsapp_token', 'sms_api_url', 'smtp_pass'];

const LOGIN_DEFAULTS = [
    'login_user_mobile' => '1', 'login_user_email' => '1', 'login_user_google' => '0',
    'login_astro_mobile' => '1', 'login_astro_email' => '1', 'login_astro_google' => '0',
    'otp_channel' => 'sms', 'whatsapp_template' => 'otp_login', 'whatsapp_template_lang' => 'en',
    'email_verify_required' => '1', 'smtp_port' => '465', 'smtp_secure' => 'ssl',
];

const LOGIN_METHOD_LABELS = ['mobile' => 'Mobile number login', 'email' => 'Email login', 'google' => 'Google login'];

function login_setting(string $key): string
{
    return app_setting($key, LOGIN_DEFAULTS[$key] ?? '');
}

function login_enabled(string $role, string $method): bool
{
    return login_setting('login_' . ($role === 'astrologer' ? 'astro' : 'user') . '_' . $method) === '1';
}

function require_login_method(string $role, string $method): void
{
    if (!login_enabled($role, $method)) fail(LOGIN_METHOD_LABELS[$method] . ' is turned off. Please use another way to log in.', 403);
}

/** Google OAuth client IDs (comma separated). The first one is the Web client ID the apps request ID tokens for. */
function google_client_ids(): array
{
    return array_values(array_filter(array_map('trim', explode(',', login_setting('google_client_id')))));
}

/** Part of the app config: which login options each app should show. */
function login_config(): array
{
    $google = google_client_ids();
    $methods = fn(string $role) => [
        'mobile' => login_enabled($role, 'mobile'),
        'email' => login_enabled($role, 'email'),
        'google' => login_enabled($role, 'google') && $google !== [],
    ];
    return ['login' => [
        'user' => $methods('user'),
        'astrologer' => $methods('astrologer'),
        'otp_channel' => login_setting('otp_channel'),
        'email_verify_required' => login_setting('email_verify_required') === '1',
        'google_client_id' => $google[0] ?? '',
    ]];
}

const APPEARANCE_DEFAULTS = [
    'app_primary_color' => '#F97316', 'app_accent_color' => '#F2B544', 'app_header_color' => '#0D1033',
    'app_font_body' => 'Poppins', 'app_font_heading' => 'Playfair Display', 'app_font_scale' => '1',
];

/** Part of the app config: colours, fonts and text size for both apps. */
function appearance_config(): array
{
    $v = fn(string $k) => app_setting($k, APPEARANCE_DEFAULTS[$k]) ?: APPEARANCE_DEFAULTS[$k];
    return ['theme' => [
        'primary' => $v('app_primary_color'), 'accent' => $v('app_accent_color'), 'header' => $v('app_header_color'),
        'font_body' => $v('app_font_body'), 'font_heading' => $v('app_font_heading'), 'font_scale' => (float)$v('app_font_scale'),
    ]];
}

function appearance_settings_admin(array $s): array
{
    $out = [];
    foreach (APPEARANCE_DEFAULTS as $k => $d) $out[$k] = ($s[$k] ?? '') !== '' ? $s[$k] : $d;
    return $out;
}

/** Validates the appearance fields and returns the settings to write (nothing is saved here). */
function appearance_writes(array $b): array
{
    $writes = [];
    foreach (APPEARANCE_DEFAULTS as $k => $d) {
        if (!array_key_exists($k, $b)) continue;
        $v = trim((string)$b[$k]);
        if (str_ends_with($k, '_color')) {
            if (!preg_match('/^#[0-9a-fA-F]{6}$/', $v)) fail('Colours must be hex values like #F97316');
            $v = strtoupper($v);
        } elseif ($k === 'app_font_scale') {
            $v = (string)max(.85, min(1.3, round((float)$v, 2)));
        } elseif (!preg_match('/^[A-Za-z0-9 ]{2,60}$/', $v)) {
            fail('Font names may only contain letters, numbers and spaces (as written on fonts.google.com)');
        }
        $writes[$k] = $v;
    }
    return $writes;
}

/** Admin view of the login settings: secrets are replaced by a "_set" flag. */
function login_settings_admin(array $s): array
{
    $out = [];
    foreach (LOGIN_SETTING_KEYS as $k) {
        if (in_array($k, LOGIN_SECRET_KEYS, true)) {
            $out[$k] = '';
            $out[$k . '_set'] = ($s[$k] ?? '') !== '';
        } else {
            $out[$k] = $s[$k] ?? (LOGIN_DEFAULTS[$k] ?? '');
        }
    }
    return $out;
}

/** Validates everything first, then saves, so a rejected save changes nothing. */
function save_login_settings(array $b): void
{
    $writes = [];
    foreach (LOGIN_SETTING_KEYS as $k) {
        if (!array_key_exists($k, $b)) continue;
        $v = trim((string)$b[$k]);
        if (str_starts_with($k, 'login_') || $k === 'email_verify_required') $v = in_array($v, ['1', 'true', 'on'], true) ? '1' : '0';
        if ($k === 'otp_channel' && !in_array($v, ['sms', 'whatsapp', 'whatsapp_sms'], true)) $v = 'sms';
        if ($k === 'smtp_secure' && !in_array($v, ['ssl', 'tls', 'none'], true)) $v = 'ssl';
        if ($k === 'mail_from_email' && $v !== '' && !filter_var($v, FILTER_VALIDATE_EMAIL)) fail('Enter a valid "From" email address');
        // Secrets: an empty box keeps the saved value; "clear_<key>" removes it.
        if (in_array($k, LOGIN_SECRET_KEYS, true) && $v === '') continue;
        $writes[$k] = mb_substr($v, 0, 1000);
    }
    foreach (LOGIN_SECRET_KEYS as $k) {
        if (!empty($b['clear_' . $k])) $writes[$k] = '';
    }
    foreach (['user', 'astro'] as $r) {
        $on = array_filter(['mobile', 'email', 'google'], fn($m) => ($writes["login_{$r}_$m"] ?? login_setting("login_{$r}_$m")) === '1');
        if (!$on) fail('Keep at least one login method on for the ' . ($r === 'user' ? 'user' : 'astrologer') . ' app.');
    }
    foreach ($writes as $k => $v) set_setting($k, $v);
}

/** True when the chosen OTP channel has its keys (otherwise codes are only shown in test mode). */
function login_otp_ready(): bool
{
    $wa = login_setting('whatsapp_phone_number_id') !== '' && login_setting('whatsapp_token') !== '';
    $sms = (app_setting('sms_api_url') ?: ((cfg('sms') ?: [])['url'] ?? '')) !== '';
    return match (login_setting('otp_channel')) { 'whatsapp' => $wa, 'whatsapp_sms' => $wa || $sms, default => $sms };
}

/** Sends the login OTP over the channel chosen in admin (WhatsApp, SMS, or WhatsApp with SMS fallback). */
function send_login_otp(string $phone, string $code): bool
{
    $channel = login_setting('otp_channel');
    if ($channel === 'whatsapp' || $channel === 'whatsapp_sms') {
        if (send_whatsapp_otp($phone, $code)) return true;
        if ($channel === 'whatsapp') return false;
    }
    return send_sms_otp($phone, $code);
}

/** WhatsApp Cloud API (Meta) authentication template with the code in the body and the copy-code button. */
function send_whatsapp_otp(string $phone, string $code): bool
{
    $id = login_setting('whatsapp_phone_number_id');
    $token = login_setting('whatsapp_token');
    if ($id === '' || $token === '') return false;
    $to = strlen($phone) === 10 ? '91' . $phone : $phone;
    $payload = [
        'messaging_product' => 'whatsapp',
        'to' => $to,
        'type' => 'template',
        'template' => [
            'name' => login_setting('whatsapp_template'),
            'language' => ['code' => login_setting('whatsapp_template_lang')],
            'components' => [
                ['type' => 'body', 'parameters' => [['type' => 'text', 'text' => $code]]],
                ['type' => 'button', 'sub_type' => 'url', 'index' => '0', 'parameters' => [['type' => 'text', 'text' => $code]]],
            ],
        ],
    ];
    $res = http_json('https://graph.facebook.com/v21.0/' . rawurlencode($id) . '/messages', $payload, ['Authorization: Bearer ' . $token]);
    if (empty($res['messages'][0]['id'])) {
        error_log('WhatsApp OTP failed: ' . json_encode($res));
        return false;
    }
    return true;
}

/** Small JSON HTTP helper (POST when $body is given). Returns the decoded response, or null. */
function http_json(string $url, ?array $body = null, array $headers = []): ?array
{
    $opts = ['http' => ['timeout' => 10, 'ignore_errors' => true, 'method' => $body === null ? 'GET' : 'POST', 'header' => implode("\r\n", $headers)]];
    if ($body !== null) {
        $opts['http']['header'] = implode("\r\n", array_merge($headers, ['Content-Type: application/json']));
        $opts['http']['content'] = json_encode($body);
    }
    $raw = @file_get_contents($url, false, stream_context_create($opts));
    $data = $raw === false ? null : json_decode($raw, true);
    return is_array($data) ? $data : null;
}

function new_referral_code(): string
{
    return 'AV' . strtoupper(substr(bin2hex(random_bytes(3)), 0, 6));
}

/** POST /app/google {id_token, role}: logs in with a Google account (matched by its verified email). */
function h_google_login(): void
{
    $b = body();
    $role = ($b['role'] ?? 'user') === 'astrologer' ? 'astrologer' : 'user';
    require_login_method($role, 'google');
    $ids = google_client_ids();
    if (!$ids) fail('Google login is not set up yet.', 503);
    $idToken = (string)($b['id_token'] ?? '');
    if ($idToken === '') fail('Google sign-in failed. Please try again.');

    $info = http_json('https://oauth2.googleapis.com/tokeninfo?id_token=' . rawurlencode($idToken));
    $valid = $info && !empty($info['email'])
        && in_array($info['aud'] ?? '', $ids, true)
        && in_array($info['iss'] ?? '', ['accounts.google.com', 'https://accounts.google.com'], true)
        && in_array($info['email_verified'] ?? '', ['true', true], true)
        && (int)($info['exp'] ?? 0) > time();
    if (!$valid) fail('Google sign-in could not be verified. Please try again.', 401);
    $email = strtolower((string)$info['email']);

    $isNew = false;
    if ($role === 'astrologer') {
        $acc = q('SELECT * FROM astrologers WHERE LOWER(email) = ? LIMIT 1', [$email])->fetch();
        if (!$acc) json_out(['registered' => false, 'email' => $email, 'name' => $info['name'] ?? '']);
    } else {
        $acc = q('SELECT * FROM app_users WHERE LOWER(email) = ? LIMIT 1', [$email])->fetch();
        if (!$acc) {
            q('INSERT INTO app_users (name, phone, email, photo, password_hash, referral_code) VALUES (?, NULL, ?, ?, ?, ?)', [
                mb_substr((string)($info['name'] ?? ''), 0, 120), $email, $info['picture'] ?? null,
                password_hash(bin2hex(random_bytes(16)), PASSWORD_DEFAULT), new_referral_code(),
            ]);
            $acc = q('SELECT * FROM app_users WHERE id = ?', [(int)db()->lastInsertId()])->fetch();
            $isNew = true;
            notify_event('welcome', 'user', (int)$acc['id'], [], ['dedupe' => 'welcome:u:' . $acc['id']]);
        }
        if ($acc['status'] === 'blocked') fail('Your account has been blocked. Please contact support.', 403);
    }
    json_out(['registered' => true, 'is_new' => $isNew, 'token' => issue_app_token($role, (int)$acc['id'])] + account_payload($role, $acc));
}
