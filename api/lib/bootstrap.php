<?php
declare(strict_types=1);

$GLOBALS['CONFIG'] = require __DIR__ . '/../config.php';

error_reporting(E_ALL);
ini_set('display_errors', '0');
date_default_timezone_set('Asia/Kolkata');

class HttpError extends Exception
{
    public int $status;
    public function __construct(string $message, int $status = 400)
    {
        parent::__construct($message);
        $this->status = $status;
    }
}

function cfg(string $key)
{
    return $GLOBALS['CONFIG'][$key] ?? null;
}

function send_cors(): void
{
    $origin = $_SERVER['HTTP_ORIGIN'] ?? '';
    if ($origin && in_array($origin, cfg('cors_origins') ?: [], true)) {
        header('Access-Control-Allow-Origin: ' . $origin);
        header('Vary: Origin');
        header('Access-Control-Allow-Headers: Content-Type, X-Auth-Token, X-Lang');
        header('Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS');
    }
}

function json_out($data, int $status = 200): void
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function fail(string $message, int $status = 400)
{
    throw new HttpError($message, $status);
}

function db(): PDO
{
    static $pdo = null;
    if ($pdo === null) {
        $c = cfg('db');
        $dsn = "mysql:host={$c['host']};dbname={$c['name']};charset={$c['charset']}";
        $pdo = new PDO($dsn, $c['user'], $c['pass'], [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]);
        // one collation for every string literal / parameter, whatever the server default is
        $pdo->exec("SET NAMES {$c['charset']} COLLATE {$c['charset']}_unicode_ci");
        // keep MySQL NOW() in the same timezone as PHP date()
        $pdo->exec("SET time_zone = '" . date('P') . "'");
    }
    return $pdo;
}

function q(string $sql, array $params = []): PDOStatement
{
    $st = db()->prepare($sql);
    $st->execute($params);
    return $st;
}

/** Request body: JSON or form-data. */
function body(): array
{
    static $data = null;
    if ($data !== null) return $data;
    $type = $_SERVER['CONTENT_TYPE'] ?? '';
    if (stripos($type, 'application/json') !== false) {
        $data = json_decode(file_get_contents('php://input') ?: '[]', true) ?: [];
    } else {
        $data = $_POST;
    }
    return $data;
}

function str_in(array $src, string $key, int $max = 255): ?string
{
    if (!isset($src[$key])) return null;
    $v = trim((string)$src[$key]);
    if ($v === '') return null;
    return mb_substr($v, 0, $max);
}

function num_in(array $src, string $key): ?float
{
    if (!isset($src[$key]) || $src[$key] === '' || $src[$key] === null) return null;
    if (!is_numeric($src[$key])) fail("Field '$key' must be a number");
    return (float)$src[$key];
}

function slugify(string $text): string
{
    $text = strtolower(trim($text));
    $text = preg_replace('/[^a-z0-9]+/', '-', $text);
    return trim($text, '-') ?: 'property';
}

function client_ip(): string
{
    return substr($_SERVER['REMOTE_ADDR'] ?? '', 0, 45);
}

/* ---------------- settings ---------------- */

function all_settings(): array
{
    $out = [];
    foreach (q('SELECT setting_key, setting_value FROM settings')->fetchAll() as $r) {
        $out[$r['setting_key']] = $r['setting_value'] ?? '';
    }
    return $out;
}

function set_setting(string $key, ?string $value): void
{
    q('INSERT INTO settings (setting_key, setting_value) VALUES (?, ?)
       ON DUPLICATE KEY UPDATE setting_value = VALUES(setting_value)', [$key, $value]);
    if (isset($GLOBALS['__settings_cache'])) $GLOBALS['__settings_cache'][$key] = $value ?? '';
}

/* ---------------- auth ---------------- */

function auth_token(): string
{
    $t = $_SERVER['HTTP_X_AUTH_TOKEN'] ?? '';
    if ($t === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $k => $v) {
            if (strtolower($k) === 'x-auth-token') $t = $v;
        }
    }
    return trim($t);
}

function require_admin(): array
{
    $token = auth_token();
    if ($token === '') fail('Please log in', 401);
    static $cache = [];
    if (isset($cache[$token])) return $cache[$token];
    $row = q('SELECT a.id, a.name, a.email, a.role, a.permissions, a.is_active, a.last_login_at, a.created_at FROM admin_tokens t JOIN admins a ON a.id = t.admin_id
              WHERE t.token_hash = ? AND t.expires_at > NOW()', [hash('sha256', $token)])->fetch();
    if (!$row) fail('Session expired, please log in again', 401);
    if (isset($row['is_active']) && !(int)$row['is_active']) fail('Your admin account has been deactivated', 401);
    if (function_exists('admin_session_touch')) admin_session_touch($token);
    return $cache[$token] = $row;
}

/* ---------------- uploads ---------------- */

/** Normalises $_FILES[name] (single or multiple) into a list of files. */
function uploaded_files(string $field): array
{
    if (empty($_FILES[$field])) return [];
    $f = $_FILES[$field];
    if (!is_array($f['name'])) return $f['error'] === UPLOAD_ERR_NO_FILE ? [] : [$f];
    $list = [];
    foreach ($f['name'] as $i => $name) {
        if ($f['error'][$i] === UPLOAD_ERR_NO_FILE) continue;
        $list[] = [
            'name' => $name, 'type' => $f['type'][$i], 'tmp_name' => $f['tmp_name'][$i],
            'error' => $f['error'][$i], 'size' => $f['size'][$i],
        ];
    }
    return $list;
}

/** Validates and stores an image, returns the path relative to /api (e.g. uploads/properties/abc.jpg). */
function save_image(array $file, string $folder): string
{
    if ($file['error'] !== UPLOAD_ERR_OK) {
        fail($file['error'] === UPLOAD_ERR_INI_SIZE || $file['error'] === UPLOAD_ERR_FORM_SIZE
            ? 'Image "' . $file['name'] . '" is too large for the server'
            : 'Upload failed for "' . $file['name'] . '"');
    }
    if ($file['size'] > cfg('max_upload_mb') * 1024 * 1024) {
        fail('Image "' . $file['name'] . '" is larger than ' . cfg('max_upload_mb') . ' MB');
    }
    $info = @getimagesize($file['tmp_name']);
    $types = [IMAGETYPE_JPEG => 'jpg', IMAGETYPE_PNG => 'png', IMAGETYPE_WEBP => 'webp', IMAGETYPE_GIF => 'gif', IMAGETYPE_ICO => 'ico'];
    if (!$info || !isset($types[$info[2]])) fail('"' . $file['name'] . '" is not a supported image (jpg, png, webp, gif)');

    $dir = __DIR__ . '/../uploads/' . $folder;
    if (!is_dir($dir)) mkdir($dir, 0755, true);
    $name = date('Ymd') . '-' . bin2hex(random_bytes(8)) . '.' . $types[$info[2]];
    if (!move_uploaded_file($file['tmp_name'], "$dir/$name")) fail('Could not save uploaded image', 500);
    return "uploads/$folder/$name";
}

function delete_upload(?string $path): void
{
    if (!$path || strpos($path, 'uploads/') !== 0 || strpos($path, '..') !== false) return;
    $full = __DIR__ . '/../' . $path;
    if (is_file($full)) @unlink($full);
}
