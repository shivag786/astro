<?php
declare(strict_types=1);

const SETTING_KEYS = [
    'site_name', 'tagline', 'brand_color', 'currency_symbol', 'contact_phone', 'whatsapp', 'contact_email',
    'address', 'office_hours', 'hero_title', 'hero_subtitle', 'footer_about', 'facebook', 'instagram', 'youtube',
    'chatbot_name', 'chatbot_welcome',
];
const SETTING_IMAGES = ['logo', 'favicon', 'hero_image'];

/* ---------------- auth ---------------- */

function h_login(): void
{
    $b = body();
    $email = str_in($b, 'email', 150);
    $password = (string)($b['password'] ?? '');
    if (!$email || $password === '') fail('Email and password are required');
    admin_login_guard($email);

    $admin = q('SELECT * FROM admins WHERE email = ?', [$email])->fetch();
    if (!$admin || !password_verify($password, $admin['password_hash'])) {
        admin_login_failed($email);
        usleep(400000);
        fail('Invalid email or password', 401);
    }
    if (!(int)($admin['is_active'] ?? 1)) fail('Your admin account has been deactivated. Contact the super admin.', 403);
    q('UPDATE admins SET last_login_at = NOW() WHERE id = ?', [$admin['id']]);

    q('DELETE FROM admin_tokens WHERE expires_at < NOW()');
    $token = bin2hex(random_bytes(32));
    q('INSERT INTO admin_tokens (admin_id, token_hash, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL ? HOUR))',
        [$admin['id'], hash('sha256', $token), (int)cfg('token_ttl_hours')]);

    admin_login_ok($admin, $token);
    json_out(['token' => $token, 'admin' => admin_public($admin)]);
}

function h_logout(): void
{
    q('DELETE FROM admin_tokens WHERE token_hash = ?', [hash('sha256', auth_token())]);
    json_out(['ok' => true]);
}

function h_me(): void
{
    json_out(admin_public(require_admin()));
}

function h_account(): void
{
    $admin = require_admin();
    $b = body();
    $row = q('SELECT * FROM admins WHERE id = ?', [$admin['id']])->fetch();

    if (!password_verify((string)($b['current_password'] ?? ''), $row['password_hash'])) {
        fail('Current password is incorrect');
    }
    $name = str_in($b, 'name', 100) ?: $row['name'];
    $email = str_in($b, 'email', 150) ?: $row['email'];
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Invalid email address');

    $new = (string)($b['new_password'] ?? '');
    if ($new !== '' && strlen($new) < 8) fail('New password must be at least 8 characters');

    q('UPDATE admins SET name = ?, email = ?, password_hash = ? WHERE id = ?', [
        $name, $email, $new !== '' ? password_hash($new, PASSWORD_DEFAULT) : $row['password_hash'], $admin['id'],
    ]);
    json_out(['ok' => true, 'admin' => admin_public(q('SELECT * FROM admins WHERE id = ?', [$admin['id']])->fetch())]);
}

/* ---------------- settings ---------------- */

function h_settings(): void
{
    json_out(array_diff_key(all_settings(), array_flip(array_merge(LOGIN_SECRET_KEYS, NOTIFY_SECRET_KEYS))));
}

function h_save_settings(): void
{
    require_admin();
    $b = body();
    $current = all_settings();

    foreach (SETTING_KEYS as $key) {
        if (!array_key_exists($key, $b)) continue;
        $value = trim((string)$b[$key]);
        if ($key === 'brand_color' && !preg_match('/^#[0-9a-fA-F]{6}$/', $value)) fail('Brand colour must be a hex value like #4f46e5');
        if ($key === 'site_name' && $value === '') fail('Website name cannot be empty');
        set_setting($key, mb_substr($value, 0, 2000));
    }

    foreach (SETTING_IMAGES as $key) {
        $files = uploaded_files($key);
        if ($files) {
            $path = save_image($files[0], 'site');
            delete_upload($current[$key] ?? null);
            set_setting($key, $path);
        } elseif (!empty($b['remove_' . $key])) {
            delete_upload($current[$key] ?? null);
            set_setting($key, '');
        }
    }
    json_out(all_settings());
}
