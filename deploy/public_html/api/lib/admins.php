<?php
declare(strict_types=1);

/* ================= admin roles: super admin + sub admins with module permissions ================= */

/** Fixed admin-panel modules (key => [label, group]). Content resources are added as "res:<name>". */
const ADMIN_MODULES = [
    'dashboard' => ['Dashboard', 'General'],
    'users' => ['User Management', 'User & Astrologer'],
    'astrologers' => ['Astrologer Management', 'User & Astrologer'],
    'consultations' => ['Consultations (calls & chat sessions)', 'User & Astrologer'],
    'chats' => ['All Chats (read every conversation)', 'User & Astrologer'],
    'plans' => ['Plans & Pricing', 'Settings & System'],
    'app_settings' => ['App Settings (payments, login, appearance)', 'Settings & System'],
    'branding' => ['Profile & Branding (website)', 'Settings & System'],
    'notifications' => ['Notifications (campaigns, templates, delivery reports)', 'Marketing & Support'],
    'reports' => ['Reports (users and astrologers reported in the apps)', 'User & Astrologer'],
    'analytics' => ['Analytics & reports (users, engagement, revenue, funnels)', 'General'],
    'cms' => ['App Content (home layout, legal pages, FAQs, categories)', 'Content'],
    'community' => ['Community & Safety (moderation, anti-spam, gifts settings)', 'Community'],
    'engagement' => ['Engagement (rewards, feedback, surveys, retention settings)', 'Engagement'],
];

/** Every module a sub admin can be given, for the permission picker. */
function admin_modules(): array
{
    $out = [];
    foreach (ADMIN_MODULES as $key => [$label, $group]) $out[] = ['key' => $key, 'label' => $label, 'group' => $group];
    foreach (resources() as $name => $r) {
        if ($name === 'temple_schedule') continue; // part of Temples
        $out[] = ['key' => "res:$name", 'label' => $r['label'], 'group' => $r['group']];
    }
    return $out;
}

/** Which module an /admin path belongs to; null = any logged-in admin (login, own profile, menu). */
function admin_route_module(string $path): ?string
{
    if (preg_match('#^/admin/res/(\w+)#', $path, $m)) return 'res:' . ($m[1] === 'temple_schedule' ? 'temples' : $m[1]);
    $map = [
        '#^/admin/admins#' => 'admins',
        '#^/admin/dashboard#' => 'dashboard',
        '#^/admin/app-users#' => 'users',
        '#^/admin/astrologers#' => 'astrologers',
        '#^/admin/consultations#' => 'consultations',
        '#^/admin/conversations/#' => 'consultations',
        '#^/admin/chats#' => 'chats',
        '#^/admin/notify#' => 'notifications',
        '#^/admin/reports#' => 'reports',
        '#^/admin/analytics#' => 'analytics',
        '#^/admin/engage#' => 'engagement',
        '#^/admin/community#' => 'community',
        '#^/admin/cms#' => 'cms',
        '#^/admin/(packages|app-settings)#' => 'plans',
        '#^/admin/dharm-settings#' => 'app_settings',
        '#^/admin/settings$#' => 'branding',
    ];
    foreach ($map as $re => $module) {
        if (preg_match($re, $path)) return $module;
    }
    return null;
}

function admin_permissions(array $admin): array
{
    return json_list($admin['permissions'] ?? null);
}

function admin_is_super(array $admin): bool
{
    return ($admin['role'] ?? 'super') === 'super';
}

function admin_can(array $admin, string $module): bool
{
    if (admin_is_super($admin)) return true;
    if ($module === 'admins') return false; // managing admins is for super admins only
    return in_array($module, admin_permissions($admin), true);
}

/** Router guard: the logged-in admin must have access to the module. */
function require_admin_module(string $module): array
{
    $admin = require_admin();
    if (!admin_can($admin, $module)) fail('You do not have access to this section. Ask the super admin for permission.', 403);
    return $admin;
}

/** What the admin panel needs to know about the logged-in admin. */
function admin_public(array $a): array
{
    return [
        'id' => (int)$a['id'], 'name' => $a['name'], 'email' => $a['email'],
        'role' => admin_is_super($a) ? 'super' : 'sub',
        'permissions' => admin_is_super($a) ? ['*'] : admin_permissions($a),
        'is_active' => (bool)($a['is_active'] ?? 1),
        'last_login_at' => iso($a['last_login_at'] ?? null),
        'created_at' => iso($a['created_at'] ?? null),
    ];
}

/* ---------- super admin: manage admins ---------- */

function h_admin_admins(): void
{
    require_admin_module('admins');
    $rows = q('SELECT * FROM admins ORDER BY role = \'super\' DESC, name')->fetchAll();
    json_out(['items' => array_map('admin_public', $rows), 'modules' => admin_modules()]);
}

function h_admin_save_admin(?string $id = null): void
{
    $me = require_admin_module('admins');
    $b = body();
    $existing = $id ? q('SELECT * FROM admins WHERE id = ?', [(int)$id])->fetch() : null;
    if ($id && !$existing) fail('Admin not found', 404);

    $name = str_in($b, 'name', 100);
    $email = strtolower((string)str_in($b, 'email', 150));
    $password = (string)($b['password'] ?? '');
    $role = ($b['role'] ?? 'sub') === 'super' ? 'super' : 'sub';
    $active = !isset($b['is_active']) || !empty($b['is_active']) && $b['is_active'] !== '0' && $b['is_active'] !== 'false';
    $valid = array_column(admin_modules(), 'key');
    $perms = array_values(array_intersect(is_array($b['permissions'] ?? null) ? $b['permissions'] : json_list((string)($b['permissions'] ?? '')), $valid));

    if (!$name) fail('Please enter a name');
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Please enter a valid email');
    if (q('SELECT id FROM admins WHERE email = ? AND id <> ?', [$email, (int)($id ?? 0)])->fetch()) fail('Another admin already uses this email');
    if (!$existing && strlen($password) < 8) fail('Password must be at least 8 characters');
    if ($password !== '' && strlen($password) < 8) fail('Password must be at least 8 characters');
    if ($role === 'sub' && !$perms) fail('Give this sub admin access to at least one module');

    if ($existing && (int)$existing['id'] === (int)$me['id'] && ($role !== 'super' || !$active)) {
        fail('You cannot remove your own super admin access');
    }
    if ($existing && admin_is_super($existing) && ($role !== 'super' || !$active) && super_admin_count() <= 1) {
        fail('There must always be at least one active super admin');
    }

    $data = ['name' => $name, 'email' => $email, 'role' => $role, 'permissions' => json_encode($role === 'super' ? [] : $perms), 'is_active' => $active ? 1 : 0];
    if ($password !== '') $data['password_hash'] = password_hash($password, PASSWORD_DEFAULT);
    $cols = array_keys($data);
    if ($existing) {
        q('UPDATE admins SET ' . implode(', ', array_map(fn($c) => "$c = ?", $cols)) . ' WHERE id = ?', [...array_values($data), $existing['id']]);
        $aid = (int)$existing['id'];
        // Deactivated or new password: sign them out everywhere.
        if (!$active || $password !== '') q('DELETE FROM admin_tokens WHERE admin_id = ?' . ($aid === (int)$me['id'] ? ' AND token_hash <> ?' : ''),
            $aid === (int)$me['id'] ? [$aid, hash('sha256', auth_token())] : [$aid]);
    } else {
        q('INSERT INTO admins (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($data));
        $aid = (int)db()->lastInsertId();
    }
    json_out(admin_public(q('SELECT * FROM admins WHERE id = ?', [$aid])->fetch()), $existing ? 200 : 201);
}

function h_admin_update_admin(string $id): void
{
    h_admin_save_admin($id);
}

function h_admin_delete_admin(string $id): void
{
    $me = require_admin_module('admins');
    $a = q('SELECT * FROM admins WHERE id = ?', [(int)$id])->fetch();
    if (!$a) fail('Admin not found', 404);
    if ((int)$a['id'] === (int)$me['id']) fail('You cannot delete your own account');
    if (admin_is_super($a) && super_admin_count() <= 1) fail('There must always be at least one active super admin');
    q('DELETE FROM admin_tokens WHERE admin_id = ?', [$a['id']]);
    q('DELETE FROM admins WHERE id = ?', [$a['id']]);
    json_out(['ok' => true]);
}

function super_admin_count(): int
{
    return (int)q("SELECT COUNT(*) FROM admins WHERE role = 'super' AND is_active = 1")->fetchColumn();
}

/* ---------- all chats (every user ↔ astrologer conversation) ---------- */

/** GET /admin/chats?q=&astrologer_id=&page= */
function h_admin_chats(): void
{
    require_admin_module('chats');
    $where = ['c.last_message_id IS NOT NULL'];
    $args = [];
    if (($s = trim((string)($_GET['q'] ?? ''))) !== '') {
        $where[] = '(u.name LIKE ? OR u.phone LIKE ? OR u.email LIKE ? OR a.name LIKE ?)';
        array_push($args, "%$s%", "%$s%", "%$s%", "%$s%");
    }
    if (!empty($_GET['astrologer_id'])) {
        $where[] = 'c.astrologer_id = ?';
        $args[] = (int)$_GET['astrologer_id'];
    }
    $sqlWhere = 'WHERE ' . implode(' AND ', $where);
    $from = 'FROM conversations c JOIN app_users u ON u.id = c.user_id JOIN astrologers a ON a.id = c.astrologer_id';
    $limit = 30;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $total = (int)q("SELECT COUNT(*) $from $sqlWhere", $args)->fetchColumn();
    $rows = q("SELECT c.id, c.created_at, c.last_message_at, u.id AS user_id, u.name AS user_name, u.phone AS user_phone, u.email AS user_email,
                      a.id AS astrologer_id, a.name AS astrologer_name, a.photo AS astrologer_photo,
                      (SELECT body FROM messages WHERE id = c.last_message_id) AS last_body,
                      (SELECT sender_type FROM messages WHERE id = c.last_message_id) AS last_sender,
                      (SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.id) AS message_count
               $from $sqlWhere ORDER BY c.last_message_at DESC, c.id DESC LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();
    json_out([
        'items' => array_map(fn($r) => [
            'id' => (int)$r['id'],
            'user' => ['id' => (int)$r['user_id'], 'name' => $r['user_name'] ?: 'User #' . $r['user_id'], 'phone' => $r['user_phone'], 'email' => $r['user_email']],
            'astrologer' => ['id' => (int)$r['astrologer_id'], 'name' => $r['astrologer_name'], 'photo' => $r['astrologer_photo']],
            'last_message' => ['body' => mb_substr((string)$r['last_body'], 0, 140), 'sender' => $r['last_sender']],
            'message_count' => (int)$r['message_count'],
            'last_message_at' => iso($r['last_message_at']),
            'started_at' => iso($r['created_at']),
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => max(1, (int)ceil($total / $limit)),
        'astrologers' => q('SELECT id, name FROM astrologers ORDER BY name')->fetchAll(),
    ]);
}

/** GET /admin/chats/{id}?before=<message id>: 100 messages at a time, oldest first, with "load earlier". */
function h_admin_chat(string $id): void
{
    require_admin_module('chats');
    $conv = q('SELECT c.*, u.name AS user_name, u.phone AS user_phone, a.name AS astrologer_name FROM conversations c
               JOIN app_users u ON u.id = c.user_id JOIN astrologers a ON a.id = c.astrologer_id WHERE c.id = ?', [(int)$id])->fetch();
    if (!$conv) fail('Conversation not found', 404);
    $before = (int)($_GET['before'] ?? 0);
    $rows = q('SELECT id, sender_type, body, created_at FROM messages WHERE conversation_id = ?' . ($before ? ' AND id < ?' : '') . ' ORDER BY id DESC LIMIT 101',
        $before ? [(int)$id, $before] : [(int)$id])->fetchAll();
    $more = count($rows) > 100;
    $rows = array_slice($rows, 0, 100);
    $sessions = q("SELECT id, type, status, duration_seconds, amount, started_at, ended_at FROM consultations WHERE conversation_id = ? ORDER BY id", [(int)$id])->fetchAll();
    json_out([
        'id' => (int)$conv['id'],
        'user_name' => $conv['user_name'] ?: 'User #' . $conv['user_id'], 'user_phone' => $conv['user_phone'],
        'astrologer_name' => $conv['astrologer_name'],
        'has_more' => $more,
        'messages' => array_reverse(array_map(fn($m) => ['id' => (int)$m['id'], 'sender' => $m['sender_type'], 'body' => $m['body'], 'created_at' => iso($m['created_at'])], $rows)),
        'sessions' => array_map(fn($s) => [
            'id' => (int)$s['id'], 'type' => $s['type'], 'status' => $s['status'], 'duration_seconds' => (int)$s['duration_seconds'],
            'amount' => (float)$s['amount'], 'started_at' => iso($s['started_at']), 'ended_at' => iso($s['ended_at']),
        ], $sessions),
    ]);
}
