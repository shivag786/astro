<?php
declare(strict_types=1);

/*
 * Premium membership: plans (Admin → Premium → Plans), buying from the wallet or online, auto-renew from the wallet,
 * renewal reminders, expiry, and the perks the rest of the app applies:
 *   store discount % · free delivery · cashback % on paid consultations · check-in coin multiplier.
 */

function plan_out(array $p): array
{
    $perks = [];
    if ((float)$p['store_discount_percent'] > 0) $perks[] = rtrim(rtrim(number_format((float)$p['store_discount_percent'], 2), '0'), '.') . '% off on the Astro Store';
    if ($p['free_shipping']) $perks[] = 'Free delivery on every store order';
    if ((float)$p['consult_cashback_percent'] > 0) $perks[] = rtrim(rtrim(number_format((float)$p['consult_cashback_percent'], 2), '0'), '.') . '% cashback on paid consultations';
    if ((float)$p['coin_multiplier'] > 1) $perks[] = rtrim(rtrim(number_format((float)$p['coin_multiplier'], 2), '0'), '.') . '× coins on daily check-in';
    $perks = array_merge($perks, text_lines($p['perks']));
    $days = max(1, (int)$p['duration_days']);
    return [
        'id' => (int)$p['id'], 'name' => $p['name'], 'subtitle' => $p['subtitle'], 'price' => money($p['price']), 'mrp' => $p['mrp'] !== null ? money($p['mrp']) : null,
        'duration_days' => $days, 'per_month' => money((float)$p['price'] / $days * 30), 'badge' => $p['badge'], 'perks' => $perks,
        'store_discount_percent' => (float)$p['store_discount_percent'], 'free_shipping' => (bool)$p['free_shipping'],
        'consult_cashback_percent' => (float)$p['consult_cashback_percent'], 'coin_multiplier' => (float)$p['coin_multiplier'],
    ];
}

/** The plan behind the user's membership right now (null when not premium). Cached per request. */
function premium_perks(int $userId): ?array
{
    static $cache = [];
    if (array_key_exists($userId, $cache)) return $cache[$userId];
    if (app_setting('premium_enabled', '1') !== '1') return $cache[$userId] = null;
    $p = q("SELECT p.* FROM user_subscriptions s JOIN subscription_plans p ON p.id = s.plan_id
            WHERE s.user_id = ? AND s.status = 'active' AND s.starts_at <= NOW() AND s.ends_at > NOW() ORDER BY s.ends_at DESC LIMIT 1", [$userId])->fetch();
    return $cache[$userId] = $p ?: null;
}

function sub_out(array $s): array
{
    $days = $s['ends_at'] ? (int)ceil((strtotime($s['ends_at']) - time()) / 86400) : null;
    return [
        'id' => (int)$s['id'], 'plan_id' => $s['plan_id'] ? (int)$s['plan_id'] : null, 'plan_name' => $s['plan_name'], 'price' => money($s['price']),
        'status' => $s['status'], 'auto_renew' => (bool)$s['auto_renew'], 'method' => $s['method'],
        'starts_at' => iso($s['starts_at']), 'ends_at' => iso($s['ends_at']), 'days_left' => $days !== null ? max(0, $days) : null,
        'created_at' => iso($s['created_at']),
    ];
}

/** Keeps app_users.is_premium / premium_until in step with the subscriptions. */
function premium_sync_user(int $userId): void
{
    $until = q("SELECT MAX(ends_at) FROM user_subscriptions WHERE user_id = ? AND status = 'active' AND ends_at > NOW()", [$userId])->fetchColumn();
    q('UPDATE app_users SET is_premium = ?, premium_until = ? WHERE id = ?', [$until ? 1 : 0, $until ?: null, $userId]);
}

/** GET /app/premium */
function h_app_premium(): void
{
    $me = app_viewer();
    $plans = array_map('plan_out', q('SELECT * FROM subscription_plans WHERE is_active = 1 ORDER BY sort_order, price')->fetchAll());
    $out = ['enabled' => app_setting('premium_enabled', '1') === '1', 'plans' => tr_items($plans, ['name', 'subtitle']), 'current' => null, 'history' => [], 'wallet_balance' => 0];
    if ($me['role'] === 'user') {
        $cur = q("SELECT * FROM user_subscriptions WHERE user_id = ? AND status = 'active' AND ends_at > NOW() ORDER BY ends_at DESC LIMIT 1", [$me['id']])->fetch();
        if ($cur) {
            $out['current'] = sub_out($cur);
            $plan = premium_perks($me['id']);
            $out['current']['perks'] = $plan ? plan_out($plan)['perks'] : [];
            // A queued renewal shows its own end date
            $out['current']['renews_till'] = iso($cur['ends_at']);
        }
        $out['history'] = array_map('sub_out', q("SELECT * FROM user_subscriptions WHERE user_id = ? AND status <> 'pending' ORDER BY id DESC LIMIT 20", [$me['id']])->fetchAll());
        $out['wallet_balance'] = wallet_balance_of($me['id']);
    }
    json_out($out);
}

/** POST /app/premium/subscribe {plan_id, payment_method: wallet|online, auto_renew} — a running membership is extended. */
function h_app_premium_subscribe(): void
{
    $me = app_auth('user');
    if (app_setting('premium_enabled', '1') !== '1') fail('Premium membership is not available right now');
    $b = body();
    $plan = q('SELECT * FROM subscription_plans WHERE id = ? AND is_active = 1', [(int)($b['plan_id'] ?? 0)])->fetch();
    if (!$plan) fail('Please choose a plan', 404);
    $method = ($b['payment_method'] ?? '') === 'wallet' ? 'wallet' : 'online';
    $auto = !empty($b['auto_renew']) ? 1 : 0;
    q("INSERT INTO user_subscriptions (user_id, plan_id, plan_name, price, status, auto_renew, method, created_at) VALUES (?, ?, ?, ?, 'pending', ?, ?, NOW())",
        [$me['id'], $plan['id'], $plan['name'], $plan['price'], $auto, $method]);
    $id = (int)db()->lastInsertId();
    $payment = null;
    if ((float)$plan['price'] <= 0) {
        premium_activate($id);
    } elseif ($method === 'wallet') {
        if (!wallet_debit($me['id'], (float)$plan['price'], 'premium', 'Premium · ' . $plan['name'], null, 'premium', $id, false)) {
            q("UPDATE user_subscriptions SET status = 'cancelled' WHERE id = ?", [$id]);
            fail('Not enough balance in your wallet. Please add money or pay online.', 402);
        }
        premium_activate($id);
    } else {
        $p = create_payment($me['id'], 'premium', (float)$plan['price'], 0, $id, null, 'upi');
        q('UPDATE user_subscriptions SET payment_id = ? WHERE id = ?', [$p['id'], $id]);
        $payment = payment_public(q('SELECT * FROM payments WHERE id = ?', [$p['id']])->fetch());
    }
    json_out(['subscription' => sub_out(q('SELECT * FROM user_subscriptions WHERE id = ?', [$id])->fetch()), 'payment' => $payment], 201);
}

/** Starts a paid subscription (after the current membership, if any) and tells the user. */
function premium_activate(int $subId, bool $renewal = false): void
{
    $s = q('SELECT * FROM user_subscriptions WHERE id = ?', [$subId])->fetch();
    if (!$s || $s['status'] === 'active') return;
    $days = (int)(q('SELECT duration_days FROM subscription_plans WHERE id = ?', [$s['plan_id']])->fetchColumn() ?: 30);
    $from = q("SELECT MAX(ends_at) FROM user_subscriptions WHERE user_id = ? AND status = 'active' AND ends_at > NOW()", [$s['user_id']])->fetchColumn() ?: date('Y-m-d H:i:s');
    $to = date('Y-m-d H:i:s', strtotime($from) + $days * 86400);
    q("UPDATE user_subscriptions SET status = 'active', starts_at = ?, ends_at = ? WHERE id = ?", [$from, $to, $subId]);
    // Only the newest membership carries auto-renew
    if ($s['auto_renew']) q("UPDATE user_subscriptions SET auto_renew = 0 WHERE user_id = ? AND id <> ? AND status = 'active'", [$s['user_id'], $subId]);
    premium_sync_user((int)$s['user_id']);
    notify_event($renewal ? 'premium_renewed' : 'premium_activated', 'user', (int)$s['user_id'],
        ['plan' => $s['plan_name'], 'until' => date('d M Y', strtotime($to)), 'amount' => number_format((float)$s['price'])],
        ['dedupe' => 'premium:' . $subId, 'data' => ['type' => 'premium']]);
}

/** POST /app/premium/auto-renew {on} */
function h_app_premium_auto_renew(): void
{
    $me = app_auth('user');
    $on = !empty(body()['on']) ? 1 : 0;
    $cur = q("SELECT id FROM user_subscriptions WHERE user_id = ? AND status = 'active' AND ends_at > NOW() ORDER BY ends_at DESC LIMIT 1", [$me['id']])->fetchColumn();
    if (!$cur) fail('You do not have an active membership');
    q('UPDATE user_subscriptions SET auto_renew = ? WHERE id = ?', [$on, $cur]);
    json_out(['auto_renew' => (bool)$on, 'message' => $on ? 'Your membership will renew from your wallet when it ends.' : 'Auto-renew is off. Your benefits continue till the end date.']);
}

/** Cron: reminders before the end, auto-renew from the wallet, expiry. */
function premium_cron(): array
{
    $out = ['reminders' => 0, 'renewed' => 0, 'expired' => 0];
    $days = array_values(array_filter(array_map('intval', explode(',', app_setting('premium_reminder_days', '3,1')))));
    // Reminders: the user's last membership ends within N days
    foreach (q("SELECT s.* FROM user_subscriptions s WHERE s.status = 'active' AND s.ends_at > NOW() AND s.ends_at <= DATE_ADD(NOW(), INTERVAL ? DAY)
                AND s.ends_at = (SELECT MAX(x.ends_at) FROM user_subscriptions x WHERE x.user_id = s.user_id AND x.status = 'active')", [max($days ?: [3])])->fetchAll() as $s) {
        $left = (int)ceil((strtotime($s['ends_at']) - time()) / 86400);
        $sent = array_filter(explode(',', (string)$s['reminded_days']));
        $due = null;
        foreach ($days as $d) if ($left <= $d && !in_array((string)$d, $sent, true)) $due = $d;
        if ($due === null) continue;
        q('UPDATE user_subscriptions SET reminded_days = ? WHERE id = ?', [implode(',', array_merge($sent, array_map('strval', array_filter($days, fn($d) => $d >= $due)))), $s['id']]);
        notify_event('premium_expiring', 'user', (int)$s['user_id'], [
            'plan' => $s['plan_name'], 'date' => date('d M Y', strtotime($s['ends_at'])), 'days' => (string)max(1, $left),
            'renew_note' => $s['auto_renew'] ? 'It will renew automatically from your wallet.' : 'Renew now to keep your benefits.',
        ], ['dedupe' => "premium_rem:{$s['id']}:$due", 'data' => ['type' => 'premium']]);
        $out['reminders']++;
    }
    // Ended memberships: renew from the wallet, or expire
    foreach (q("SELECT * FROM user_subscriptions WHERE status = 'active' AND ends_at <= NOW() LIMIT 200")->fetchAll() as $s) {
        q("UPDATE user_subscriptions SET status = 'expired' WHERE id = ?", [$s['id']]);
        $uid = (int)$s['user_id'];
        $hasNext = (bool)q("SELECT 1 FROM user_subscriptions WHERE user_id = ? AND status = 'active' AND ends_at > NOW()", [$uid])->fetch();
        $plan = $s['plan_id'] ? q('SELECT * FROM subscription_plans WHERE id = ? AND is_active = 1', [$s['plan_id']])->fetch() : null;
        if (!$hasNext && $s['auto_renew'] && $plan) {
            q("INSERT INTO user_subscriptions (user_id, plan_id, plan_name, price, status, auto_renew, method, created_at) VALUES (?, ?, ?, ?, 'pending', 1, 'wallet', NOW())",
                [$uid, $plan['id'], $plan['name'], $plan['price']]);
            $nid = (int)db()->lastInsertId();
            if ((float)$plan['price'] <= 0 || wallet_debit($uid, (float)$plan['price'], 'premium', 'Premium renewal · ' . $plan['name'], null, 'premium', $nid, false)) {
                premium_activate($nid, true);
                $out['renewed']++;
                continue;
            }
            q("UPDATE user_subscriptions SET status = 'cancelled' WHERE id = ?", [$nid]);
        }
        premium_sync_user($uid);
        if (!$hasNext) {
            notify_event('premium_expired', 'user', $uid, ['plan' => $s['plan_name'], 'renew_note' => $s['auto_renew'] ? 'We could not renew it because your wallet balance was low.' : 'Renew any time to get your benefits back.'],
                ['dedupe' => 'premium_exp:' . $s['id'], 'data' => ['type' => 'premium']]);
            $out['expired']++;
        }
    }
    return $out;
}

/** After a paid consultation: premium cashback as bonus balance. */
function premium_consult_cashback(int $userId, float $amount, int $consultationId): void
{
    $plan = premium_perks($userId);
    $pct = $plan ? (float)$plan['consult_cashback_percent'] : 0;
    $back = round($amount * $pct / 100, 2);
    if ($back <= 0) return;
    wallet_credit($userId, 0, $back, 'cashback', 'Premium cashback', "$pct% back on your consultation", 'consultation', $consultationId);
}

/** Admin resources: plans + members. */
function premium_resources(): array
{
    return [
        'subscription_plans' => [
            'label' => 'Premium Plans', 'singular' => 'Plan', 'icon' => 'crown', 'group' => 'Premium',
            'table' => 'subscription_plans', 'order' => 'sort_order, price', 'search' => ['name'],
            'list' => ['name', 'price', 'duration_days', 'store_discount_percent', 'consult_cashback_percent', 'free_shipping', 'badge', 'is_active'], 'toggles' => ['is_active'], 'filters' => [],
            'help' => 'Members get these perks automatically: store discount, free delivery, cashback on paid consultations (as bonus balance) and extra check-in coins. Extra lines in "More perks" are shown in the app as they are.',
            'fields' => [
                ['name' => 'name', 'label' => 'Plan name', 'type' => 'text', 'required' => true],
                ['name' => 'subtitle', 'label' => 'Subtitle', 'type' => 'text'],
                ['name' => 'price', 'label' => 'Price (₹)', 'type' => 'number', 'required' => true],
                ['name' => 'mrp', 'label' => 'Strike-through price (₹)', 'type' => 'number'],
                ['name' => 'duration_days', 'label' => 'Duration (days)', 'type' => 'number', 'required' => true, 'default' => 30],
                ['name' => 'store_discount_percent', 'label' => 'Store discount (%)', 'type' => 'number', 'default' => 0],
                ['name' => 'free_shipping', 'label' => 'Free delivery on store orders', 'type' => 'bool', 'default' => 0],
                ['name' => 'consult_cashback_percent', 'label' => 'Cashback on paid consultations (%)', 'type' => 'number', 'default' => 0],
                ['name' => 'coin_multiplier', 'label' => 'Check-in coins multiplier (1 = normal)', 'type' => 'number', 'default' => 1],
                ['name' => 'perks', 'label' => 'More perks (one per line)', 'type' => 'textarea'],
                ['name' => 'badge', 'label' => 'Badge', 'type' => 'text', 'placeholder' => 'Most popular'],
                ['name' => 'is_active', 'label' => 'Available', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'user_subscriptions' => [
            'label' => 'Premium Members', 'singular' => 'Membership', 'icon' => 'badge-check', 'group' => 'Premium',
            'table' => 'user_subscriptions', 'order' => "FIELD(status,'active','pending','expired','cancelled'), ends_at DESC", 'search' => ['plan_name'],
            'list' => ['user_id', 'plan_name', 'price', 'status', 'starts_at', 'ends_at', 'auto_renew', 'method'], 'toggles' => ['auto_renew'], 'filters' => ['status', 'plan_id', 'user_id'],
            'can_create' => false, 'after_save' => 'hook_user_subscription',
            'help' => 'Change the end date to extend a membership, or set Status to Cancelled to end it now.',
            'fields' => [
                ['name' => 'user_id', 'label' => 'User', 'type' => 'ref', 'ref' => 'app_users', 'readonly' => true],
                ['name' => 'plan_id', 'label' => 'Plan', 'type' => 'ref', 'ref' => 'subscription_plans', 'readonly' => true],
                ['name' => 'plan_name', 'label' => 'Plan name', 'type' => 'readonly'],
                ['name' => 'price', 'label' => 'Paid (₹)', 'type' => 'readonly'],
                ['name' => 'status', 'label' => 'Status', 'type' => 'select', 'options' => ['pending' => 'Waiting for payment', 'active' => 'Active', 'expired' => 'Expired', 'cancelled' => 'Cancelled']],
                ['name' => 'starts_at', 'label' => 'Starts', 'type' => 'readonly'],
                ['name' => 'ends_at', 'label' => 'Ends (YYYY-MM-DD HH:MM:SS)', 'type' => 'text'],
                ['name' => 'auto_renew', 'label' => 'Auto-renew from wallet', 'type' => 'bool'],
                ['name' => 'method', 'label' => 'Paid with', 'type' => 'readonly'],
                ['name' => 'created_at', 'label' => 'Bought at', 'type' => 'readonly'],
            ],
        ],
    ];
}

function hook_user_subscription(array $row, ?array $before): void
{
    // Admin activated a membership that was waiting for payment: start it properly
    if ($row['status'] === 'active' && ($before['status'] ?? '') === 'pending') {
        q("UPDATE user_subscriptions SET status = 'pending' WHERE id = ?", [$row['id']]);
        premium_activate((int)$row['id']);
        return;
    }
    premium_sync_user((int)$row['user_id']);
}
