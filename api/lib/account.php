<?php
declare(strict_types=1);

/* ================= email (send, codes, sign-up, verification, password reset), devices & account deletion ================= */

/**
 * Sends an email through the SMTP server set in admin, or PHP mail() when no SMTP host is set.
 * With $html the message is multipart (HTML + the plain text for simple mail apps).
 */
function send_mail(string $to, string $subject, string $text, ?string $html = null, array $extraHeaders = []): bool
{
    $s = all_settings();
    $fromEmail = ($s['mail_from_email'] ?? '') ?: ($s['contact_email'] ?? '') ?: 'no-reply@' . preg_replace('/^www\./', '', $_SERVER['HTTP_HOST'] ?? 'localhost');
    $fromName = ($s['mail_from_name'] ?? '') ?: (($s['dharm_app_name'] ?? '') ?: 'Astrovani');
    $headers = array_merge(['From: ' . mb_encode_mimeheader($fromName) . " <$fromEmail>", 'MIME-Version: 1.0'], $extraHeaders);
    if ($html !== null) {
        $boundary = 'b' . bin2hex(random_bytes(12));
        $headers[] = "Content-Type: multipart/alternative; boundary=\"$boundary\"";
        $text = "--$boundary\r\nContent-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n" . chunk_split(base64_encode($text))
            . "--$boundary\r\nContent-Type: text/html; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n" . chunk_split(base64_encode($html))
            . "--$boundary--";
    } else {
        $headers[] = 'Content-Type: text/plain; charset=UTF-8';
        $headers[] = 'Content-Transfer-Encoding: 8bit';
    }
    $host = trim($s['smtp_host'] ?? '');
    if ($host === '') return @mail($to, mb_encode_mimeheader($subject), $text, implode("\r\n", $headers));
    try {
        smtp_send($host, (int)(($s['smtp_port'] ?? '') ?: 465), ($s['smtp_secure'] ?? '') ?: 'ssl', $s['smtp_user'] ?? '', $s['smtp_pass'] ?? '',
            $fromEmail, $to, array_merge($headers, ['To: <' . $to . '>', 'Subject: ' . mb_encode_mimeheader($subject), 'Date: ' . date('r')]), $text);
        return true;
    } catch (Throwable $e) {
        error_log('SMTP failed: ' . $e->getMessage());
        return false;
    }
}

/** Minimal SMTP client (SSL or STARTTLS, AUTH LOGIN) so no mail library is needed. */
function smtp_send(string $host, int $port, string $secure, string $user, string $pass, string $from, string $to, array $headers, string $body): void
{
    $fp = @stream_socket_client(($secure === 'ssl' ? 'ssl://' : 'tcp://') . $host . ':' . $port, $errno, $err, 15);
    if (!$fp) throw new RuntimeException("Cannot connect to $host:$port ($err)");
    stream_set_timeout($fp, 15);
    $read = function () use ($fp): string {
        $out = '';
        while (($line = fgets($fp, 515)) !== false) {
            $out .= $line;
            if (strlen($line) < 4 || $line[3] === ' ') break;
        }
        return $out;
    };
    $cmd = function (?string $c, array $ok) use ($fp, $read): string {
        if ($c !== null) fwrite($fp, $c . "\r\n");
        $r = $read();
        if (!in_array((int)substr($r, 0, 3), $ok, true)) throw new RuntimeException('SMTP: ' . trim($r));
        return $r;
    };
    $ehlo = 'EHLO ' . ($_SERVER['SERVER_NAME'] ?? 'localhost');
    $cmd(null, [220]);
    $cmd($ehlo, [250]);
    if ($secure === 'tls') {
        $cmd('STARTTLS', [220]);
        if (!stream_socket_enable_crypto($fp, true, STREAM_CRYPTO_METHOD_TLS_CLIENT)) throw new RuntimeException('STARTTLS failed');
        $cmd($ehlo, [250]);
    }
    if ($user !== '') {
        $cmd('AUTH LOGIN', [334]);
        $cmd(base64_encode($user), [334]);
        $cmd(base64_encode($pass), [235]);
    }
    $cmd("MAIL FROM:<$from>", [250]);
    $cmd("RCPT TO:<$to>", [250, 251]);
    $cmd('DATA', [354]);
    $data = implode("\r\n", $headers) . "\r\n\r\n" . preg_replace('/^\./m', '..', str_replace(["\r\n", "\n"], ["\n", "\r\n"], $body));
    $cmd($data . "\r\n.", [250]);
    fwrite($fp, "QUIT\r\n");
    fclose($fp);
}

function email_in(array $b): string
{
    $email = strtolower(trim((string)($b['email'] ?? '')));
    if (!filter_var($email, FILTER_VALIDATE_EMAIL) || strlen($email) > 150) fail('Please enter a valid email address');
    return $email;
}

function role_in(array $b): string
{
    return ($b['role'] ?? 'user') === 'astrologer' ? 'astrologer' : 'user';
}

function account_by_email(string $role, string $email): ?array
{
    $row = q('SELECT * FROM ' . ($role === 'user' ? 'app_users' : 'astrologers') . ' WHERE LOWER(email) = ? LIMIT 1', [$email])->fetch();
    return $row ?: null;
}

/** Creates a 6-digit code and emails it. Returns the code when it could not be sent or debug is on (for testing). */
function send_email_code(string $email, string $role, string $purpose, bool $reuseRecent = false): ?string
{
    $last = q('SELECT created_at FROM email_codes WHERE email = ? AND role = ? AND purpose = ? ORDER BY id DESC LIMIT 1', [$email, $role, $purpose])->fetchColumn();
    if ($last && strtotime($last) > time() - 25) {
        if ($reuseRecent) return null; // a code was just emailed; the user can enter that one
        fail('Please wait a few seconds before requesting a new code');
    }
    $code = (string)random_int(100000, 999999);
    q('DELETE FROM email_codes WHERE (email = ? AND role = ? AND purpose = ?) OR expires_at < NOW()', [$email, $role, $purpose]);
    q('INSERT INTO email_codes (email, role, purpose, code_hash, expires_at) VALUES (?, ?, ?, ?, DATE_ADD(NOW(), INTERVAL 15 MINUTE))',
        [$email, $role, $purpose, hash('sha256', $email . $code)]);
    $app = app_setting('dharm_app_name', 'Astrovani') ?: 'Astrovani';
    $subject = $purpose === 'reset' ? "$app password reset code" : "Verify your $app email";
    $text = ($purpose === 'reset' ? "Use this code to reset your $app password:" : "Use this code to verify your email on $app:")
        . "\n\n    $code\n\nThe code expires in 15 minutes. If you did not request it, you can ignore this email.";
    rate_limit('mailcode:' . strtolower($email), 6, 3600, 'Too many codes requested for this email. Please try again in an hour.');
    $sent = send_mail($email, $subject, $text);
    if (otp_test_mode()) return $code; // shown in the app only in test mode
    if (!$sent) fail('We could not send the email right now. Please try again in a few minutes.', 503);
    return null;
}

function check_email_code(string $email, string $role, string $purpose, string $code): void
{
    $code = preg_replace('/\D/', '', $code);
    $row = q('SELECT * FROM email_codes WHERE email = ? AND role = ? AND purpose = ? AND expires_at > NOW() ORDER BY id DESC LIMIT 1', [$email, $role, $purpose])->fetch();
    if (!$row) fail('Code expired. Please request a new one.');
    if ((int)$row['attempts'] >= 5) fail('Too many wrong attempts. Please request a new code.');
    if (!hash_equals($row['code_hash'], hash('sha256', $email . $code))) {
        q('UPDATE email_codes SET attempts = attempts + 1 WHERE id = ?', [$row['id']]);
        fail('Incorrect code, please try again');
    }
    q('DELETE FROM email_codes WHERE email = ? AND role = ? AND purpose = ?', [$email, $role, $purpose]);
}

/** Answers a login / sign-up that still needs the email confirmed: a code is sent and the app shows the code screen. */
function verification_pending(string $email, string $role): void
{
    $out = ['needs_verification' => true, 'email' => $email];
    if (($dev = send_email_code($email, $role, 'verify', true)) !== null) $out['dev_otp'] = $dev;
    json_out($out);
}

/** POST /app/email/register {name, email, password}: user app sign-up with email. */
function h_email_register(): void
{
    $b = body();
    require_login_method('user', 'email');
    $name = str_in($b, 'name', 120);
    $email = email_in($b);
    $password = (string)($b['password'] ?? '');
    if (!$name) fail('Please enter your name');
    if (strlen($password) < 6) fail('Password must be at least 6 characters');
    $hash = password_hash($password, PASSWORD_DEFAULT);
    $u = account_by_email('user', $email);
    if ($u && $u['email_verified_at']) fail('This email is already registered. Please log in.');
    if ($u) {
        // An unverified sign-up started earlier: whoever owns the inbox can finish it with new details.
        q('UPDATE app_users SET name = ?, password_hash = ? WHERE id = ?', [$name, $hash, $u['id']]);
    } else {
        q('INSERT INTO app_users (name, phone, email, password_hash, referral_code) VALUES (?, NULL, ?, ?, ?)', [$name, $email, $hash, new_referral_code()]);
        $u = q('SELECT * FROM app_users WHERE id = ?', [(int)db()->lastInsertId()])->fetch();
    }
    if (login_setting('email_verify_required') === '1') verification_pending($email, 'user');
    notify_event('welcome', 'user', (int)$u['id'], [], ['dedupe' => 'welcome:u:' . $u['id']]);
    json_out(['token' => issue_app_token('user', (int)$u['id']), 'is_new' => true] + account_payload('user', $u), 201);
}

/** POST /app/email/send-code {email, role, purpose: verify|reset}. Always answers ok (does not reveal which emails have accounts). */
function h_email_send_code(): void
{
    $b = body();
    $role = role_in($b);
    $email = email_in($b);
    $purpose = ($b['purpose'] ?? '') === 'reset' ? 'reset' : 'verify';
    $acc = account_by_email($role, $email);
    $out = ['ok' => true, 'resend_after' => 30];
    if ($acc && ($purpose === 'reset' || !$acc['email_verified_at'])) {
        if (($dev = send_email_code($email, $role, $purpose)) !== null) $out['dev_otp'] = $dev;
    }
    json_out($out);
}

/** POST /app/email/verify {email, role, code}: confirms the email and logs in. */
function h_email_verify(): void
{
    $b = body();
    $role = role_in($b);
    $email = email_in($b);
    check_email_code($email, $role, 'verify', (string)($b['code'] ?? ''));
    $acc = account_by_email($role, $email);
    if (!$acc) fail('Account not found', 404);
    q('UPDATE ' . ($role === 'user' ? 'app_users' : 'astrologers') . ' SET email_verified_at = NOW() WHERE id = ?', [$acc['id']]);
    if ($role === 'user') notify_event('welcome', 'user', (int)$acc['id'], [], ['dedupe' => 'welcome:u:' . $acc['id']]);
    if ($role === 'user' && $acc['status'] === 'blocked') fail('Your account has been blocked. Please contact support.', 403);
    json_out(['token' => issue_app_token($role, (int)$acc['id'])] + account_payload($role, $acc));
}

/** POST /app/password/reset {email, role, code, password}: sets a new password, signs out every device and logs in here. */
function h_password_reset(): void
{
    $b = body();
    $role = role_in($b);
    $email = email_in($b);
    $password = (string)($b['password'] ?? '');
    if (strlen($password) < 6) fail('Password must be at least 6 characters');
    check_email_code($email, $role, 'reset', (string)($b['code'] ?? ''));
    $acc = account_by_email($role, $email);
    if (!$acc) fail('Account not found', 404);
    q('UPDATE ' . ($role === 'user' ? 'app_users' : 'astrologers') . ' SET password_hash = ?, email_verified_at = COALESCE(email_verified_at, NOW()) WHERE id = ?',
        [password_hash($password, PASSWORD_DEFAULT), $acc['id']]);
    q('DELETE FROM app_tokens WHERE owner_type = ? AND owner_id = ?', [$role, $acc['id']]);
    notify_event($role === 'user' ? 'account_updated' : 'astro_account_updated', $role, (int)$acc['id'], ['change' => 'Your password was reset using a code sent to your email.']);
    log_activity($role, (int)$acc['id'], 'password_changed', 'Reset with an email code');
    if ($role === 'user' && $acc['status'] === 'blocked') fail('Your account has been blocked. Please contact support.', 403);
    json_out(['token' => issue_app_token($role, (int)$acc['id'])] + account_payload($role, $acc));
}

/* ---------------- devices & sessions ---------------- */

/** GET /app/sessions: devices currently logged in to this account. */
function h_sessions(): void
{
    $me = app_auth();
    $rows = q('SELECT id, device, ip, created_at, last_used_at FROM app_tokens WHERE owner_type = ? AND owner_id = ? AND expires_at > NOW()
               ORDER BY COALESCE(last_used_at, created_at) DESC', [$me['role'], $me['id']])->fetchAll();
    json_out(['items' => array_map(fn($r) => [
        'id' => (int)$r['id'],
        'device' => ($r['device'] ?? '') !== '' ? (str_starts_with($r['device'], 'Dart/') ? 'Mobile app' : $r['device']) : 'Unknown device',
        'ip' => $r['ip'],
        'created_at' => iso($r['created_at']),
        'last_used_at' => iso($r['last_used_at'] ?: $r['created_at']),
        'current' => (int)$r['id'] === $me['token_id'],
    ], $rows)]);
}

/** POST /app/sessions/{id}/revoke: logs out one device. */
function h_session_revoke(string $id): void
{
    $me = app_auth();
    q('DELETE FROM app_tokens WHERE id = ? AND owner_type = ? AND owner_id = ?', [(int)$id, $me['role'], $me['id']]);
    json_out(['ok' => true, 'current' => (int)$id === $me['token_id']]);
}

/** POST /app/sessions/revoke-others: logs out every other device. */
function h_session_revoke_others(): void
{
    $me = app_auth();
    q('DELETE FROM app_tokens WHERE owner_type = ? AND owner_id = ? AND id <> ?', [$me['role'], $me['id'], $me['token_id']]);
    json_out(['ok' => true]);
}

/* ---------------- account deletion ---------------- */

/** POST /app/account/delete {confirm: "DELETE"}: permanently deletes the user or astrologer account. */
function h_delete_my_account(): void
{
    $me = app_auth();
    if (strtoupper(trim((string)(body()['confirm'] ?? ''))) !== 'DELETE') fail('Type DELETE to confirm');
    q('DELETE FROM app_tokens WHERE owner_type = ? AND owner_id = ?', [$me['role'], $me['id']]);
    if (!empty($me['row']['email'])) q('DELETE FROM email_codes WHERE email = ? AND role = ?', [strtolower($me['row']['email']), $me['role']]);
    // stop all notifications to the deleted account
    q('DELETE FROM push_tokens WHERE owner_type = ? AND owner_id = ?', [$me['role'], $me['id']]);
    q('DELETE FROM notification_prefs WHERE owner_type = ? AND owner_id = ?', [$me['role'], $me['id']]);
    q("DELETE FROM notification_log WHERE owner_type = ? AND owner_id = ? AND status = 'queued'", [$me['role'], $me['id']]);
    if ($me['role'] === 'user') {
        q('DELETE FROM app_users WHERE id = ?', [$me['id']]);
    } else {
        q('DELETE FROM astrologers WHERE id = ?', [$me['id']]);
        delete_upload($me['row']['photo'] ?? null);
    }
    json_out(['ok' => true]);
}
