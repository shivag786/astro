<?php
declare(strict_types=1);

/*
 * Seva: donation categories, donor activity (with privacy), donations paid from the wallet or online,
 * numbered receipts (printable page), e-pooja packages, bookings with payment, cancellation, reminders and history.
 */

const DONOR_PRIVACY = ['public' => 'Show my name and amount', 'hide_amount' => 'Show my name only', 'anonymous' => 'Donate anonymously'];

const DONATION_SELECT = 'SELECT d.*, t.name AS temple_name, c.name AS category_name, c.icon AS category_icon
    FROM donations d LEFT JOIN temples t ON t.id = d.temple_id LEFT JOIN donation_categories c ON c.id = d.category_id';

function seva_secret(): string
{
    $s = app_setting('receipt_secret', '');
    if ($s === '') set_setting('receipt_secret', $s = bin2hex(random_bytes(16)));
    return $s;
}

function receipt_token(string $no): string
{
    return substr(hash_hmac('sha256', $no, seva_secret()), 0, 20);
}

/** Path of the printable receipt (the apps prefix the API address). */
function receipt_path(string $kind, ?string $no): ?string
{
    return $no ? "receipts/$kind/$no?t=" . receipt_token($no) : null;
}

function donation_privacy(array $d): string
{
    return !$d['show_name'] ? 'anonymous' : ((int)($d['hide_amount'] ?? 0) ? 'hide_amount' : 'public');
}

function donation_out(array $d): array
{
    $paid = $d['payment_status'] === 'paid';
    return [
        'id' => (int)$d['id'], 'purpose' => $d['purpose'], 'amount' => money($d['amount']),
        'category' => $d['category_id'] ? ['id' => (int)$d['category_id'], 'name' => $d['category_name'] ?? '', 'icon' => $d['category_icon'] ?? null] : null,
        'temple_name' => $d['temple_name'] ?? null, 'temple_id' => $d['temple_id'] ? (int)$d['temple_id'] : null,
        'donor_name' => $d['donor_name'], 'message' => $d['message'], 'privacy' => donation_privacy($d),
        'payment_status' => $d['payment_status'], 'method' => $d['method'] ?? null, 'payment_ref' => $d['payment_ref'],
        'receipt_no' => $paid ? $d['receipt_no'] : null, 'receipt_url' => $paid ? receipt_path('donation', $d['receipt_no']) : null,
        'created_at' => iso($d['created_at']), 'paid_at' => iso($d['paid_at'] ?? null),
        'upi_link' => $d['payment_status'] === 'unpaid' && ($d['method'] ?? null) === null ? upi_link((float)$d['amount'], 'Donation #' . $d['id']) : null,
    ];
}

function donation_category_out(array $c): array
{
    $goal = $c['goal_amount'] !== null ? (float)$c['goal_amount'] : null;
    $raised = (float)($c['raised'] ?? 0);
    return [
        'id' => (int)$c['id'], 'name' => $c['name'], 'description' => $c['description'], 'icon' => $c['icon'], 'image' => $c['image'],
        'temple_id' => $c['temple_id'] ? (int)$c['temple_id'] : null, 'is_featured' => (bool)$c['is_featured'],
        'amounts' => array_values(array_filter(array_map('intval', explode(',', (string)($c['suggested_amounts'] ?: app_setting('donation_amounts', '101,501,1001,5001')))))),
        'goal' => $goal, 'raised' => money($raised), 'donors' => (int)($c['donors'] ?? 0),
        'progress' => $goal ? min(1, round($raised / $goal, 3)) : null,
    ];
}

/** Recent paid donations for the public feed, respecting each donor's privacy choice. */
function donor_feed(array $f = [], int $limit = 20): array
{
    if (app_setting('donor_feed_enabled', '1') !== '1') return [];
    $where = ["d.payment_status = 'paid'"];
    $args = [];
    if (!empty($f['category_id'])) { $where[] = 'd.category_id = ?'; $args[] = (int)$f['category_id']; }
    if (!empty($f['temple_id'])) { $where[] = 'd.temple_id = ?'; $args[] = (int)$f['temple_id']; }
    if (!empty($f['before_id'])) { $where[] = 'd.id < ?'; $args[] = (int)$f['before_id']; }
    $showAmounts = app_setting('donor_feed_show_amounts', '1') === '1';
    $rows = q(DONATION_SELECT . ' WHERE ' . implode(' AND ', $where) . " ORDER BY d.id DESC LIMIT $limit", $args)->fetchAll();
    return array_map(fn($d) => [
        'id' => (int)$d['id'],
        'name' => $d['show_name'] ? ($d['donor_name'] ?: 'A devotee') : 'A devotee',
        'anonymous' => !$d['show_name'],
        'amount' => $showAmounts && $d['show_name'] && !(int)$d['hide_amount'] ? money($d['amount']) : null,
        'category' => $d['category_name'] ?? $d['purpose'], 'icon' => $d['category_icon'] ?? '🙏',
        'temple_name' => $d['temple_name'], 'at' => iso($d['paid_at'] ?: $d['created_at']),
    ], $rows);
}

/** GET /app/seva?temple_id= : donation categories, donor activity, totals. */
function h_app_seva(): void
{
    $me = app_viewer();
    $templeId = (int)($_GET['temple_id'] ?? 0);
    $rows = q("SELECT c.*, COALESCE(SUM(d.amount), 0) AS raised, COUNT(DISTINCT d.user_id) AS donors
               FROM donation_categories c LEFT JOIN donations d ON d.category_id = c.id AND d.payment_status = 'paid'
               WHERE c.is_active = 1 AND (c.temple_id IS NULL" . ($templeId ? ' OR c.temple_id = ' . $templeId : '') . ')
               GROUP BY c.id ORDER BY ' . ($templeId ? "(c.temple_id = $templeId) DESC, " : '') . 'c.is_featured DESC, c.sort_order, c.id')->fetchAll();
    $month = date('Y-m-01 00:00:00');
    $out = [
        'categories' => tr_items(array_map('donation_category_out', $rows), ['name', 'description']),
        'feed' => donor_feed(['temple_id' => $templeId ?: null], 15),
        'feed_enabled' => app_setting('donor_feed_enabled', '1') === '1',
        'month' => [
            'raised' => money(q("SELECT COALESCE(SUM(amount), 0) FROM donations WHERE payment_status = 'paid' AND paid_at >= ?", [$month])->fetchColumn()),
            'donors' => (int)q("SELECT COUNT(DISTINCT user_id) FROM donations WHERE payment_status = 'paid' AND paid_at >= ?", [$month])->fetchColumn(),
        ],
        'note' => app_setting('donation_note', ''),
        'privacy_options' => array_map(fn($k, $v) => ['key' => $k, 'label' => $v], array_keys(DONOR_PRIVACY), DONOR_PRIVACY),
        'wallet_balance' => $me['role'] === 'user' ? wallet_balance_of($me['id']) : 0,
        'mine' => null,
    ];
    if ($me['role'] === 'user') {
        $m = q("SELECT COUNT(*) n, COALESCE(SUM(amount), 0) s FROM donations WHERE user_id = ? AND payment_status = 'paid'", [$me['id']])->fetch();
        $out['mine'] = ['count' => (int)$m['n'], 'total' => money($m['s'])];
    }
    if ($templeId) $out['temple'] = ($t = q('SELECT id, name, image FROM temples WHERE id = ?', [$templeId])->fetch()) ? ['id' => (int)$t['id'], 'name' => $t['name'], 'image' => $t['image']] : null;
    json_out($out);
}

/** GET /app/seva/feed?category_id=&temple_id=&before_id= */
function h_app_seva_feed(): void
{
    app_viewer();
    json_out(['items' => donor_feed($_GET, 30)]);
}

/**
 * Pays [$amount] for a donation / pooja booking. [$method]: wallet (debited now) or online (gateway payment).
 * Returns the payment row for online, null when paid from the wallet.
 */
function seva_charge(array $me, string $purpose, int $refId, float $amount, string $method, string $title): ?array
{
    if ($method === 'wallet') {
        if (!wallet_debit($me['id'], $amount, $purpose, $title, null, $purpose, $refId, false)) {
            fail('Not enough balance in your wallet. Please add money or pay online.', 402);
        }
        return null;
    }
    return create_payment($me['id'], $purpose, $amount, 0, $refId, null, 'upi');
}

/** Marks a donation paid (once): receipt number, live-chat thank-you, receipt notification. */
function donation_mark_paid(int $id, string $method, ?string $ref = null): void
{
    $done = q("UPDATE donations SET payment_status = 'paid', paid_at = NOW(), method = COALESCE(method, ?), payment_ref = COALESCE(payment_ref, ?) WHERE id = ? AND payment_status <> 'paid'",
        [$method, $ref, $id])->rowCount();
    if ($done) donation_after_paid($id, true);
}

/** Receipt number + notification after a donation is paid (also called when admin marks it paid). */
function donation_after_paid(int $id, bool $announce): void
{
    $d = q('SELECT * FROM donations WHERE id = ?', [$id])->fetch();
    if (!$d || $d['payment_status'] !== 'paid') return;
    if (!$d['receipt_no']) {
        $no = 'DN' . date('Y', strtotime($d['paid_at'] ?: 'now')) . '-' . str_pad((string)$id, 6, '0', STR_PAD_LEFT);
        q('UPDATE donations SET receipt_no = ?, paid_at = COALESCE(paid_at, NOW()) WHERE id = ?', [$no, $id]);
        $d['receipt_no'] = $no;
    }
    if ($announce && $d['live_session_id']) {
        q("INSERT INTO live_comments (session_id, sender_type, sender_id, name, body, kind, amount, created_at) VALUES (?, 'user', ?, ?, ?, 'donation', ?, NOW())",
            [$d['live_session_id'], (int)$d['user_id'], $d['show_name'] ? $d['donor_name'] : 'A devotee', 'offered ' . ((int)$d['hide_amount'] ? 'seva' : '₹' . (int)$d['amount']) . ' 🙏', $d['amount']]);
    }
    if ($d['user_id']) {
        notify_event('donation_received', 'user', (int)$d['user_id'], [
            'amount' => number_format((float)$d['amount']), 'purpose' => $d['purpose'], 'ref' => $d['receipt_no'],
            'date' => date('d M Y', strtotime((string)($d['paid_at'] ?: $d['created_at']))),
        ], ['dedupe' => 'donation:' . $id, 'data' => ['type' => 'donation', 'donation_id' => (string)$id]]);
    }
}

/**
 * POST /app/donations {amount, category_id?, temple_id?, live_session_id?, privacy?, message?, payment_method?: wallet|online}
 * Without payment_method (older apps) the donation waits for a manual UPI payment as before.
 */
function h_seva_donate(): void
{
    $me = app_auth('user');
    $b = body();
    $amount = round((float)($b['amount'] ?? 0), 2);
    if ($amount < 1 || $amount > 1000000) fail('Please enter a valid amount');
    $cat = !empty($b['category_id']) ? q('SELECT * FROM donation_categories WHERE id = ? AND is_active = 1', [(int)$b['category_id']])->fetch() : null;
    if (!empty($b['category_id']) && !$cat) fail('This donation category is not available');
    $templeId = !empty($b['temple_id']) ? (int)$b['temple_id'] : ($cat['temple_id'] ?? null);
    if ($templeId && !q('SELECT id FROM temples WHERE id = ?', [$templeId])->fetch()) $templeId = null;
    $sessionId = !empty($b['live_session_id']) ? (int)$b['live_session_id'] : null;
    $session = $sessionId ? q('SELECT * FROM live_sessions WHERE id = ?', [$sessionId])->fetch() : null;

    $privacy = isset(DONOR_PRIVACY[$b['privacy'] ?? '']) ? $b['privacy'] : ((!isset($b['show_name']) || !empty($b['show_name'])) ? 'public' : 'anonymous');
    $name = str_in($b, 'donor_name', 120) ?: ($me['row']['name'] ?: 'Devotee');
    $purpose = str_in($b, 'purpose', 160) ?: ($cat['name'] ?? ($session ? 'Live: ' . $session['title'] : ($templeId ? 'Temple Seva' : 'General Seva')));
    $method = in_array($b['payment_method'] ?? '', ['wallet', 'online'], true) ? $b['payment_method'] : null;
    $message = str_in($b, 'message', 500);
    if ($message !== null && $message !== '') spam_guard($me, $message, 'post');

    q('INSERT INTO donations (user_id, temple_id, astrologer_id, live_session_id, category_id, purpose, amount, donor_name, show_name, hide_amount, message, method)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', [
        $me['id'], $templeId ?: ($session['temple_id'] ?? null), $session['astrologer_id'] ?? null, $session ? (int)$session['id'] : null, $cat['id'] ?? null,
        $purpose, $amount, $name, $privacy === 'anonymous' ? 0 : 1, $privacy === 'hide_amount' ? 1 : 0, $message, $method,
    ]);
    $id = (int)db()->lastInsertId();

    if ($method === null) {
        // Older app versions: manual UPI + UTR, live comment straight away (as before)
        if ($session) {
            q("INSERT INTO live_comments (session_id, sender_type, sender_id, name, body, kind, amount, created_at) VALUES (?, 'user', ?, ?, ?, 'donation', ?, NOW())",
                [$session['id'], $me['id'], $privacy === 'anonymous' ? 'A devotee' : $name, 'offered ₹' . (int)$amount . ' 🙏', $amount]);
        }
        json_out(donation_out(q(DONATION_SELECT . ' WHERE d.id = ?', [$id])->fetch()), 201);
    }
    json_out(donation_pay($me, $id, $method), 201);
}

/** Starts / finishes payment for one of my unpaid donations. */
function donation_pay(array $me, int $id, string $method): array
{
    $d = q('SELECT * FROM donations WHERE id = ? AND user_id = ?', [$id, $me['id']])->fetch();
    if (!$d) fail('Donation not found', 404);
    if ($d['payment_status'] === 'paid') return ['donation' => donation_out(q(DONATION_SELECT . ' WHERE d.id = ?', [$id])->fetch()), 'payment' => null];
    q('UPDATE donations SET method = ? WHERE id = ?', [$method, $id]);
    $p = seva_charge($me, 'donation', $id, (float)$d['amount'], $method, 'Donation · ' . $d['purpose']);
    if ($p === null) donation_mark_paid($id, 'wallet');
    else q('UPDATE donations SET payment_id = ? WHERE id = ?', [$p['id'], $id]);
    return ['donation' => donation_out(q(DONATION_SELECT . ' WHERE d.id = ?', [$id])->fetch()), 'payment' => $p ? payment_public(q('SELECT * FROM payments WHERE id = ?', [$p['id']])->fetch()) : null];
}

/** POST /app/donations/{id}/pay {payment_method} */
function h_seva_donation_pay(string $id): void
{
    $me = app_auth('user');
    $method = in_array(body()['payment_method'] ?? '', ['wallet', 'online'], true) ? body()['payment_method'] : 'online';
    json_out(donation_pay($me, (int)$id, $method));
}

/** GET /app/donations — my donation history with totals. */
function h_seva_donations(): void
{
    $me = app_auth('user');
    $rows = q(DONATION_SELECT . ' WHERE d.user_id = ? ORDER BY d.id DESC LIMIT 200', [$me['id']])->fetchAll();
    $paid = array_filter($rows, fn($d) => $d['payment_status'] === 'paid');
    json_out(['items' => array_map('donation_out', $rows), 'total' => money(array_sum(array_column($paid, 'amount'))), 'count' => count($paid)]);
}

/** GET /app/donations/{id} */
function h_seva_donation(string $id): void
{
    $me = app_auth('user');
    $d = q(DONATION_SELECT . ' WHERE d.id = ? AND d.user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$d) fail('Donation not found', 404);
    if ($d['payment_status'] !== 'paid' && $d['payment_id']) {
        refresh_payment(q('SELECT * FROM payments WHERE id = ?', [$d['payment_id']])->fetch());
        $d = q(DONATION_SELECT . ' WHERE d.id = ?', [(int)$id])->fetch();
    }
    json_out(donation_out($d) + ['receipt_note' => app_setting('donation_receipt_note', '')]);
}

/* ================= printable receipts ================= */

function rupees_in_words(float $amount): string
{
    $n = (int)floor($amount);
    $paise = (int)round(($amount - $n) * 100);
    $ones = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'];
    $tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
    $two = fn(int $x) => $x < 20 ? $ones[$x] : trim($tens[intdiv($x, 10)] . ' ' . $ones[$x % 10]);
    $three = fn(int $x) => trim(($x >= 100 ? $ones[intdiv($x, 100)] . ' Hundred ' : '') . $two($x % 100));
    if ($n === 0) $words = 'Zero';
    else {
        $parts = [];
        $crore = intdiv($n, 10000000);
        $n %= 10000000;
        if ($crore) $parts[] = $three($crore % 1000) . ' Crore';
        $lakh = intdiv($n, 100000);
        $n %= 100000;
        if ($lakh) $parts[] = $two($lakh) . ' Lakh';
        $thousand = intdiv($n, 1000);
        $n %= 1000;
        if ($thousand) $parts[] = $two($thousand) . ' Thousand';
        if ($n > 0) $parts[] = $three($n);
        $words = implode(' ', $parts);
    }
    return 'Rupees ' . trim($words) . ($paise ? ' and ' . $two($paise) . ' Paise' : '') . ' Only';
}

/** GET /receipts/donation/{no}?t=… — printable receipt page (save as PDF from the browser). */
function h_receipt_donation(string $no): void
{
    if (!hash_equals(receipt_token($no), (string)($_GET['t'] ?? ''))) fail('This receipt link is not valid', 403);
    $d = q(DONATION_SELECT . " WHERE d.receipt_no = ? AND d.payment_status = 'paid'", [$no])->fetch();
    if (!$d) fail('Receipt not found', 404);
    $s = all_settings();
    $org = htmlspecialchars($s['dharm_app_name'] ?? 'Astrovani');
    $e = fn($v) => htmlspecialchars((string)$v);
    $rows = [
        ['Receipt No.', $d['receipt_no']], ['Date', date('d M Y, h:i A', strtotime((string)($d['paid_at'] ?: $d['created_at'])))],
        ['Received from', $d['donor_name']], ['Towards', $d['category_name'] ?? $d['purpose']],
    ];
    if ($d['temple_name']) $rows[] = ['Temple', $d['temple_name']];
    $rows[] = ['Payment', ucfirst((string)($d['method'] ?: 'UPI')) . ($d['payment_ref'] ? ' · Ref ' . $d['payment_ref'] : '')];
    $logo = !empty($s['logo']) ? '<img src="../../' . $e($s['logo']) . '" alt="" style="height:54px">' : '';
    header('Content-Type: text/html; charset=utf-8');
    echo '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Donation receipt ' . $e($no) . '</title>
<style>
body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:#f4efe8;margin:0;padding:24px;color:#1b1a33}
.r{max-width:640px;margin:auto;background:#fff;border-radius:16px;box-shadow:0 8px 30px rgba(0,0,0,.08);overflow:hidden}
.h{background:linear-gradient(135deg,#231b63,#0b0d2c);color:#fff;padding:22px 26px;display:flex;align-items:center;gap:14px}
.h h1{margin:0;font-size:22px}.h small{color:#f2b544;letter-spacing:2px}
.b{padding:24px 26px}.amt{font-size:34px;font-weight:800;color:#e2580b;margin:6px 0 2px}.w{color:#6f6c82;font-size:14px;margin-bottom:18px}
table{width:100%;border-collapse:collapse}td{padding:10px 0;border-bottom:1px solid #efe7dc;font-size:15px}td:first-child{color:#6f6c82;width:40%}
.n{margin-top:18px;color:#6f6c82;font-size:13px;line-height:1.5}.f{text-align:center;padding:0 0 24px}
button{background:#f97316;color:#fff;border:0;border-radius:10px;padding:12px 22px;font-size:15px;font-weight:600;cursor:pointer}
@media print{body{background:#fff;padding:0}.r{box-shadow:none}.f{display:none}}
</style></head><body><div class="r"><div class="h">' . $logo . '<div><small>DONATION RECEIPT</small><h1>' . $org . '</h1></div></div><div class="b">
<div class="w">Thank you for your seva 🙏</div><div class="amt">₹' . number_format((float)$d['amount'], 2) . '</div><div class="w">' . $e(rupees_in_words((float)$d['amount'])) . '</div><table>';
    foreach ($rows as [$k, $v]) echo '<tr><td>' . $e($k) . '</td><td><b>' . $e($v) . '</b></td></tr>';
    echo '</table><div class="n">' . nl2br($e($s['donation_receipt_note'] ?? '')) . '</div></div><div class="f"><button onclick="window.print()">Print / Save as PDF</button></div></div></body></html>';
}

/* ================= e-pooja ================= */

/** "Family (up to 4 names) | 1100" lines → [{name, price}]. The base price is always the first option. */
function pooja_packages(array $p): array
{
    $out = [['name' => 'Standard', 'price' => money($p['price'])]];
    foreach (preg_split('/\R/', (string)($p['packages'] ?? '')) as $line) {
        $parts = array_map('trim', explode('|', $line));
        if (count($parts) === 2 && $parts[0] !== '' && is_numeric($parts[1]) && (float)$parts[1] > 0) $out[] = ['name' => $parts[0], 'price' => money($parts[1])];
    }
    if (count($out) > 1 && !preg_match('/^standard$/i', $out[1]['name'])) $out[0]['name'] = 'Individual';
    return $out;
}

function text_lines(?string $s): array
{
    return array_values(array_filter(array_map('trim', preg_split('/\R/', (string)$s))));
}

const BOOKING_STATUS_STEPS = ['pending' => 'Booked', 'confirmed' => 'Confirmed', 'completed' => 'Performed'];

/** POST /app/bookings {pooja_id, package?, devotee_name, gotra, phone, booking_date, notes, payment_method?: wallet|online} */
function h_seva_book(): void
{
    $me = app_auth('user');
    $b = body();
    $p = q('SELECT * FROM poojas WHERE id = ? AND is_active = 1', [(int)($b['pooja_id'] ?? 0)])->fetch();
    if (!$p) fail('Pooja not available', 404);
    $name = str_in($b, 'devotee_name', 120);
    $phone = str_in($b, 'phone', 30);
    $date = str_in($b, 'booking_date', 10);
    if (!$name) fail('Please enter the devotee name');
    if (!$phone || !preg_match('/^[0-9+\-\s()]{7,20}$/', $phone)) fail('Please enter a valid phone number');
    if (!$date || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $date) || $date < date('Y-m-d')) fail('Please choose a valid pooja date');
    $packages = pooja_packages($p);
    $pkg = $packages[0];
    foreach ($packages as $opt) if (($b['package'] ?? '') === $opt['name']) $pkg = $opt;
    $method = in_array($b['payment_method'] ?? '', ['wallet', 'online'], true) ? $b['payment_method'] : null;

    q('INSERT INTO pooja_bookings (user_id, pooja_id, pooja_name, package_name, temple_id, astrologer_id, devotee_name, gotra, phone, booking_date, notes, amount, method)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', [
        $me['id'], $p['id'], $p['name'], count($packages) > 1 ? $pkg['name'] : null, $p['temple_id'], $p['astrologer_id'], $name, str_in($b, 'gotra', 80), $phone, $date,
        str_in($b, 'notes', 1000), $pkg['price'], $method,
    ]);
    $id = (int)db()->lastInsertId();
    q('UPDATE pooja_bookings SET booking_code = ? WHERE id = ?', ['PJ' . date('ymd') . '-' . str_pad((string)$id, 5, '0', STR_PAD_LEFT), $id]);
    notify_event('pooja_booked', 'user', $me['id'], ['pooja' => $p['name'], 'date' => date('d M Y', strtotime($date)), 'amount' => number_format((float)$pkg['price'])],
        ['dedupe' => 'pooja_new:' . $id, 'data' => ['type' => 'pooja', 'booking_id' => (string)$id]]);
    if ($method === null) json_out(booking_public(q(BOOKING_SELECT . ' WHERE b.id = ?', [$id])->fetch()), 201);
    json_out(booking_pay($me, $id, $method), 201);
}

function booking_pay(array $me, int $id, string $method): array
{
    $bk = q('SELECT * FROM pooja_bookings WHERE id = ? AND user_id = ?', [$id, $me['id']])->fetch();
    if (!$bk) fail('Booking not found', 404);
    if ($bk['status'] === 'cancelled') fail('This booking was cancelled');
    $p = null;
    if ($bk['payment_status'] !== 'paid') {
        q('UPDATE pooja_bookings SET method = ? WHERE id = ?', [$method, $id]);
        $p = seva_charge($me, 'pooja', $id, (float)$bk['amount'], $method, 'E-Pooja · ' . $bk['pooja_name']);
        if ($p === null) booking_mark_paid($id, 'wallet');
        else q('UPDATE pooja_bookings SET payment_id = ? WHERE id = ?', [$p['id'], $id]);
    }
    return ['booking' => booking_detail($id), 'payment' => $p ? payment_public(q('SELECT * FROM payments WHERE id = ?', [$p['id']])->fetch()) : null];
}

/** Paid → confirmed + confirmation message (once). */
function booking_mark_paid(int $id, string $method): void
{
    $done = q("UPDATE pooja_bookings SET payment_status = 'paid', paid_at = NOW(), method = COALESCE(method, ?), status = IF(status = 'pending', 'confirmed', status)
               WHERE id = ? AND payment_status <> 'paid'", [$method, $id])->rowCount();
    if (!$done) return;
    $bk = q('SELECT * FROM pooja_bookings WHERE id = ?', [$id])->fetch();
    notify_event('pooja_confirmed', 'user', (int)$bk['user_id'], [
        'pooja' => $bk['pooja_name'], 'date' => date('d M Y', strtotime((string)$bk['booking_date'])), 'amount' => number_format((float)$bk['amount']),
    ], ['dedupe' => 'pooja:' . $id, 'data' => ['type' => 'pooja', 'booking_id' => (string)$id]]);
}

function booking_detail(int $id): array
{
    $bk = q(BOOKING_SELECT . ' WHERE b.id = ?', [$id])->fetch();
    $out = booking_public($bk);
    $order = ['pending' => 0, 'confirmed' => 1, 'completed' => 2];
    $at = $order[$bk['status']] ?? -1;
    $out['steps'] = array_map(fn($k, $label) => ['key' => $k, 'label' => $label, 'done' => $at >= $order[$k]], array_keys(BOOKING_STATUS_STEPS), BOOKING_STATUS_STEPS);
    $out['can_cancel'] = in_array($bk['status'], ['pending', 'confirmed'], true) && $bk['booking_date'] > date('Y-m-d');
    $out['image'] = $bk['pooja_id'] ? q('SELECT image FROM poojas WHERE id = ?', [$bk['pooja_id']])->fetchColumn() ?: null : null;
    return $out;
}

/** POST /app/bookings/{id}/pay {payment_method} */
function h_seva_booking_pay(string $id): void
{
    $me = app_auth('user');
    $method = in_array(body()['payment_method'] ?? '', ['wallet', 'online'], true) ? body()['payment_method'] : 'online';
    json_out(booking_pay($me, (int)$id, $method));
}

/** GET /app/bookings/{id} */
function h_seva_booking(string $id): void
{
    $me = app_auth('user');
    $bk = q('SELECT * FROM pooja_bookings WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$bk) fail('Booking not found', 404);
    if ($bk['payment_status'] !== 'paid' && $bk['payment_id']) refresh_payment(q('SELECT * FROM payments WHERE id = ?', [$bk['payment_id']])->fetch());
    json_out(booking_detail((int)$id));
}

/** POST /app/bookings/{id}/cancel — before the pooja day; a paid amount goes back to the wallet. */
function h_seva_booking_cancel(string $id): void
{
    $me = app_auth('user');
    $bk = q('SELECT * FROM pooja_bookings WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$bk) fail('Booking not found', 404);
    if (!booking_detail((int)$id)['can_cancel']) fail('This booking can no longer be cancelled. Please contact support.');
    q("UPDATE pooja_bookings SET status = 'cancelled' WHERE id = ?", [$bk['id']]);
    $refund = 0.0;
    if ($bk['payment_status'] === 'paid' && (float)$bk['amount'] > 0) {
        $refund = (float)$bk['amount'];
        wallet_credit($me['id'], $refund, 0, 'refund', 'Refund · ' . $bk['pooja_name'], 'E-Pooja cancelled', 'pooja', (int)$bk['id']);
        q("UPDATE pooja_bookings SET payment_status = 'refunded' WHERE id = ?", [$bk['id']]);
    }
    json_out(['booking' => booking_detail((int)$id), 'refund' => $refund, 'message' => $refund > 0 ? 'Booking cancelled. ₹' . number_format($refund) . ' was added to your wallet.' : 'Booking cancelled.']);
}

/** Cron: reminder the day before a confirmed pooja. */
function pooja_reminders(): int
{
    $n = 0;
    foreach (q("SELECT * FROM pooja_bookings WHERE status = 'confirmed' AND payment_status = 'paid' AND booking_date = ? AND reminder_sent_at IS NULL LIMIT 200",
        [date('Y-m-d', strtotime('+1 day'))])->fetchAll() as $bk) {
        q('UPDATE pooja_bookings SET reminder_sent_at = NOW() WHERE id = ?', [$bk['id']]);
        if (!$bk['user_id']) continue;
        notify_event('pooja_reminder', 'user', (int)$bk['user_id'], ['pooja' => $bk['pooja_name'], 'date' => date('d M Y', strtotime((string)$bk['booking_date'])), 'devotee' => $bk['devotee_name']],
            ['dedupe' => 'pooja_rem:' . $bk['id'], 'data' => ['type' => 'pooja', 'booking_id' => (string)$bk['id']]]);
        $n++;
    }
    return $n;
}

/** Admin resources for seva (merged into resources()). */
function seva_resources(): array
{
    return [
        'donation_categories' => [
            'label' => 'Donation Categories', 'singular' => 'Donation category', 'icon' => 'hand-heart', 'group' => 'Seva',
            'table' => 'donation_categories', 'order' => 'is_featured DESC, sort_order, id', 'search' => ['name'],
            'list' => ['image', 'icon', 'name', 'temple_id', 'goal_amount', 'is_featured', 'is_active', 'sort_order'], 'toggles' => ['is_featured', 'is_active'], 'filters' => ['temple_id'],
            'help' => 'Categories people donate to in the app (Anna Daan, Gau Seva…). Leave Temple empty to show a category everywhere. Add a goal to show a progress bar.',
            'fields' => [
                ['name' => 'name', 'label' => 'Name', 'type' => 'text', 'required' => true],
                ['name' => 'icon', 'label' => 'Emoji', 'type' => 'text', 'placeholder' => '🍛'],
                ['name' => 'image', 'label' => 'Picture (optional)', 'type' => 'image'],
                ['name' => 'description', 'label' => 'Short description', 'type' => 'textarea'],
                ['name' => 'temple_id', 'label' => 'Only for this temple', 'type' => 'ref', 'ref' => 'temples'],
                ['name' => 'suggested_amounts', 'label' => 'Suggested amounts (comma separated)', 'type' => 'text', 'placeholder' => '101,251,501,1100'],
                ['name' => 'goal_amount', 'label' => 'Goal (₹, optional)', 'type' => 'number'],
                ['name' => 'is_featured', 'label' => 'Featured (shown first)', 'type' => 'bool', 'default' => 0],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
    ];
}
