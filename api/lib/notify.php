<?php
declare(strict_types=1);

/* =====================================================================================
   Notifications: email, WhatsApp, push (Firebase) and in-app.
   notify_event() → checks templates + preferences → queues rows in notification_log →
   notify_process() sends them right after the response (and from cron), recording the result.
   ===================================================================================== */

const NOTIFY_CHANNELS = ['email', 'whatsapp', 'push', 'inapp'];

/** Preference categories: [label, description, channels people can choose, always on (cannot be turned off)]. */
const NOTIFY_CATEGORIES = [
    'account' => ['Account & security', 'Welcome, password and email changes', ['email', 'whatsapp', 'push', 'inapp'], true],
    'bookings' => ['Bookings & reminders', 'Appointment and pooja confirmations, reminders, changes', ['email', 'whatsapp', 'push', 'inapp'], false],
    'payments' => ['Payments & receipts', 'Wallet recharges, receipts, refunds, donations, payouts', ['email', 'whatsapp', 'push', 'inapp'], false],
    'orders' => ['Store orders', 'Order confirmation, shipping and delivery updates', ['email', 'whatsapp', 'push', 'inapp'], false],
    'chat' => ['Chat messages', 'New messages in your chats', ['push'], false],
    'calls' => ['Calls', 'Incoming and missed calls', ['push'], false],
    'live' => ['Live streams', 'When astrologers you follow go live', ['push', 'inapp'], false],
    'horoscope' => ['Daily horoscope & greetings', 'Your daily horoscope and birthday wishes', ['email', 'push', 'inapp'], false],
    'support' => ['Support', 'Replies to your support tickets', ['email', 'push', 'inapp'], false],
    'rewards' => ['Rewards & streaks', 'Coins, badges, referral rewards and streak reminders', ['email', 'push', 'inapp'], false],
    'calendar' => ['Festivals & vrat reminders', 'Festival greetings and reminders for the vrats you follow', ['email', 'whatsapp', 'push', 'inapp'], false],
    'community' => ['Community', 'Comments on your posts', ['push', 'inapp'], false],
    'announcements' => ['Announcements', 'Important news from us', ['email', 'whatsapp', 'push', 'inapp'], false],
    'occasions' => ['Festivals & special occasions', 'Festival wishes and special pujas', ['email', 'whatsapp', 'push', 'inapp'], false],
    'promotions' => ['Offers & promotions', 'Discounts, recharge offers and new products', ['email', 'whatsapp', 'push', 'inapp'], false],
];

/** Marketing categories: frequency limits, quiet hours and unsubscribe apply. */
const NOTIFY_MARKETING = ['promotions', 'occasions', 'announcements'];

/** Categories that wait for the end of quiet hours (push / WhatsApp). */
const NOTIFY_QUIET = ['promotions', 'occasions', 'announcements', 'horoscope', 'live'];

const NOTIFY_SETTING_DEFAULTS = [
    'notify_quiet_start' => '22:00', 'notify_quiet_end' => '08:00', 'notify_promo_cap' => '3',
    'notify_reminder_24h' => '1', 'notify_reminder_1h' => '1',
    'notify_horoscope_on' => '1', 'notify_horoscope_time' => '07:00', 'notify_birthday_on' => '1',
    'fcm_project_id' => '', 'fcm_api_key' => '', 'fcm_sender_id' => '', 'fcm_app_id_user' => '', 'fcm_app_id_astrologer' => '',
    'fcm_service_account' => '',
];
const NOTIFY_SECRET_KEYS = ['fcm_service_account', 'fcm_access_token', 'cron_key', 'notify_secret', 'whatsapp_webhook_token'];

/**
 * Events: key => [label, audience, category, placeholders, defaults per channel].
 * Channel defaults: email [subject, body], push [title, body], inapp [title, body, kind], whatsapp [template, params, preview].
 * WhatsApp is off until the admin enters an approved template name.
 */
function notify_events(): array
{
    return [
        // ---------- users ----------
        'welcome' => ['Welcome (new user)', 'user', 'account', ['name'], [
            'email' => ['Welcome to {{app_name}}, {{first_name}}!', "Namaste {{first_name}},\n\nWelcome to {{app_name}}. Talk to verified astrologers on chat, audio or video call, get your daily horoscope and free kundli, and book poojas — all in one place.\n\nWe are happy to have you with us."],
            'push' => ['Welcome to {{app_name}} 🙏', 'Talk to verified astrologers and get your daily horoscope.'],
            'inapp' => ['Welcome to {{app_name}}!', 'Talk to verified astrologers on chat or call.', 'info'],
            'whatsapp' => ['welcome_user', 'first_name', 'Namaste {{first_name}}, welcome to {{app_name}}!'],
        ]],
        'account_updated' => ['Account updated', 'user', 'account', ['name', 'change'], [
            'email' => ['Your {{app_name}} account was updated', "Namaste {{first_name}},\n\n{{change}}\n\nIf this was not you, please reset your password and contact support right away."],
            'push' => ['Account updated', '{{change}}'],
            'inapp' => ['Account updated', '{{change}}', 'info'],
        ]],
        'appointment_booked' => ['Appointment booked', 'user', 'bookings', ['name', 'astrologer', 'type', 'when', 'amount', 'code'], [
            'email' => ['Appointment confirmed with {{astrologer}}', "Namaste {{first_name}},\n\nYour {{type}} consultation with {{astrologer}} is confirmed.\n\nWhen: {{when}}\nAmount: ₹{{amount}}\nBooking ID: {{code}}\n\nWe will remind you before it starts."],
            'push' => ['Appointment confirmed ✅', 'Your {{type}} consultation with {{astrologer}} is on {{when}}.'],
            'inapp' => ['Appointment confirmed', 'Your {{type}} consultation with {{astrologer}} is on {{when}}.', 'appointment'],
            'whatsapp' => ['appointment_confirmation', 'first_name,astrologer,when', 'Namaste {{first_name}}, your consultation with {{astrologer}} is confirmed for {{when}}.'],
        ]],
        'appointment_reminder' => ['Appointment reminder', 'user', 'bookings', ['name', 'astrologer', 'type', 'when', 'in'], [
            'email' => ['Reminder: consultation with {{astrologer}} {{in}}', "Namaste {{first_name}},\n\nYour {{type}} consultation with {{astrologer}} starts {{in}} ({{when}}).\n\nOpen the app a few minutes early and keep your birth details ready."],
            'push' => ['Starting {{in}} ⏰', 'Your {{type}} consultation with {{astrologer}} is at {{when}}.'],
            'inapp' => ['Appointment reminder', 'Your consultation with {{astrologer}} starts {{in}} ({{when}}).', 'appointment'],
            'whatsapp' => ['appointment_reminder', 'first_name,astrologer,when', 'Reminder: your consultation with {{astrologer}} is at {{when}}.'],
        ]],
        'appointment_changed' => ['Appointment rescheduled / cancelled', 'user', 'bookings', ['name', 'astrologer', 'when', 'change'], [
            'email' => ['Your appointment was {{change}}', "Namaste {{first_name}},\n\nYour consultation with {{astrologer}} on {{when}} was {{change}}."],
            'push' => ['Appointment {{change}}', 'Your consultation with {{astrologer}} on {{when}} was {{change}}.'],
            'inapp' => ['Appointment {{change}}', 'Your consultation with {{astrologer}} on {{when}} was {{change}}.', 'appointment'],
        ]],
        'pooja_booked' => ['Pooja booking received', 'user', 'bookings', ['name', 'pooja', 'date', 'amount'], [
            'email' => ['Your pooja booking: {{pooja}}', "Namaste {{first_name}},\n\nWe have received your booking for {{pooja}} on {{date}} (₹{{amount}}).\nWe will confirm it once the payment is verified."],
            'push' => ['Pooja booked 🙏', '{{pooja}} on {{date}}'],
            'inapp' => ['Pooja booked', '{{pooja}} on {{date}}', 'appointment'],
        ]],
        'pooja_confirmed' => ['Pooja booking confirmed', 'user', 'bookings', ['name', 'pooja', 'date', 'amount'], [
            'email' => ['Pooja confirmed: {{pooja}}', "Namaste {{first_name}},\n\nYour payment of ₹{{amount}} is verified and {{pooja}} on {{date}} is confirmed. 🙏"],
            'push' => ['Pooja confirmed 🙏', '{{pooja}} on {{date}} is confirmed.'],
            'inapp' => ['Pooja confirmed', '{{pooja}} on {{date}} is confirmed.', 'appointment'],
            'whatsapp' => ['pooja_confirmation', 'first_name,pooja,date', 'Your pooja {{pooja}} on {{date}} is confirmed.'],
        ]],
        'pooja_reminder' => ['Pooja reminder (day before)', 'user', 'bookings', ['name', 'pooja', 'date', 'devotee'], [
            'push' => ['Tomorrow: {{pooja}} 🪔', 'Your pooja for {{devotee}} is on {{date}}. Keep your sankalp ready.'],
            'inapp' => ['Pooja tomorrow', '{{pooja}} for {{devotee}} is on {{date}}.', 'appointment'],
            'whatsapp' => ['pooja_reminder', 'first_name,pooja,date', 'Reminder: your pooja {{pooja}} is on {{date}}.'],
        ]],
        'pooja_completed' => ['Pooja performed', 'user', 'bookings', ['name', 'pooja', 'video'], [
            'email' => ['Your {{pooja}} was performed 🙏', "Namaste {{first_name}},\n\n{{pooja}} has been performed with your sankalp.\n{{video}}"],
            'push' => ['{{pooja}} performed 🙏', '{{video}}'],
            'inapp' => ['{{pooja}} performed', '{{video}}', 'appointment'],
        ]],
        'premium_activated' => ['Premium membership started', 'user', 'payments', ['name', 'plan', 'until', 'amount'], [
            'email' => ['Welcome to {{plan}} 👑', "Namaste {{first_name}},\n\nYour {{plan}} membership is active till {{until}}. Enjoy your premium benefits!"],
            'push' => ['You are Premium 👑', '{{plan}} is active till {{until}}.'],
            'inapp' => ['Premium membership active', '{{plan}} is active till {{until}}.', 'info'],
        ]],
        'premium_renewed' => ['Premium renewed from wallet', 'user', 'payments', ['name', 'plan', 'until', 'amount'], [
            'email' => ['{{plan}} renewed', "Namaste {{first_name}},\n\nWe renewed your {{plan}} membership from your wallet (₹{{amount}}). It is now active till {{until}}."],
            'push' => ['Premium renewed 👑', '{{plan}} is active till {{until}} (₹{{amount}} from your wallet).'],
            'inapp' => ['Premium renewed', '{{plan}} is active till {{until}}.', 'info'],
        ]],
        'premium_expiring' => ['Premium ending soon', 'user', 'payments', ['name', 'plan', 'date', 'days', 'renew_note'], [
            'email' => ['Your {{plan}} ends on {{date}}', "Namaste {{first_name}},\n\nYour {{plan}} membership ends on {{date}} ({{days}} days left). {{renew_note}}"],
            'push' => ['Premium ends in {{days}} days ⏳', '{{renew_note}}'],
            'inapp' => ['Premium ends on {{date}}', '{{renew_note}}', 'info'],
        ]],
        'premium_expired' => ['Premium ended', 'user', 'payments', ['name', 'plan', 'renew_note'], [
            'push' => ['Your premium has ended', '{{renew_note}}'],
            'inapp' => ['{{plan}} has ended', '{{renew_note}}', 'info'],
        ]],
        'payment_received' => ['Payment receipt (wallet recharge)', 'user', 'payments', ['name', 'amount', 'bonus', 'balance', 'ref', 'date'], [
            'email' => ['Receipt: ₹{{amount}} added to your wallet', "Namaste {{first_name}},\n\nThank you for your payment.\n\nAmount: ₹{{amount}}\nBonus: ₹{{bonus}}\nWallet balance: ₹{{balance}}\nPayment ID: {{ref}}\nDate: {{date}}"],
            'push' => ['Wallet recharged 💰', '₹{{amount}} added to your wallet. Balance ₹{{balance}}.'],
            'inapp' => ['Wallet recharged', '₹{{amount}} added to your wallet (bonus ₹{{bonus}}).', 'wallet'],
            'whatsapp' => ['payment_receipt', 'first_name,amount,ref', 'Payment of ₹{{amount}} received. Ref {{ref}}.'],
        ]],
        'donation_received' => ['Donation receipt', 'user', 'payments', ['name', 'amount', 'purpose', 'ref', 'date'], [
            'email' => ['Thank you for your donation of ₹{{amount}}', "Namaste {{first_name}},\n\nThank you for your seva. 🙏\n\nAmount: ₹{{amount}}\nFor: {{purpose}}\nReference: {{ref}}\nDate: {{date}}\n\nPlease keep this email as your receipt."],
            'push' => ['Donation received 🙏', '₹{{amount}} for {{purpose}}. Thank you for your seva.'],
            'inapp' => ['Donation received', '₹{{amount}} for {{purpose}}. Thank you for your seva.', 'wallet'],
            'whatsapp' => ['donation_receipt', 'first_name,amount,purpose', 'Thank you for donating ₹{{amount}} for {{purpose}}.'],
        ]],
        'refund_update' => ['Refund update', 'user', 'payments', ['name', 'title', 'amount', 'status'], [
            'email' => ['Refund {{status}}: ₹{{amount}}', "Namaste {{first_name}},\n\nYour refund for {{title}} (₹{{amount}}) is now: {{status}}."],
            'push' => ['Refund {{status}}', '{{title}} - ₹{{amount}}'],
            'inapp' => ['Refund {{status}}', '{{title}} - ₹{{amount}}', 'wallet'],
        ]],
        'payment_failed' => ['Payment could not be verified', 'user', 'payments', ['name', 'amount'], [
            'email' => ['We could not verify your payment of ₹{{amount}}', "Namaste {{first_name}},\n\nYour payment of ₹{{amount}} was not received. If money was deducted, please contact support with the transaction details."],
            'push' => ['Payment not verified', 'Your payment of ₹{{amount}} was not received.'],
            'inapp' => ['Payment could not be verified', 'Your payment of ₹{{amount}} was not received. Contact support if money was deducted.', 'wallet'],
        ]],
        'order_placed' => ['Order placed', 'user', 'orders', ['name', 'code', 'amount', 'items'], [
            'email' => ['Order {{code}} confirmed', "Namaste {{first_name}},\n\nThank you for your order.\n\nOrder: {{code}}\nItems: {{items}}\nTotal: ₹{{amount}}\n\nWe will let you know when it ships."],
            'push' => ['Order placed 🛍️', 'Your order {{code}} has been placed.'],
            'inapp' => ['Order placed', 'Your order {{code}} has been placed successfully.', 'order'],
            'whatsapp' => ['order_confirmation', 'first_name,code,amount', 'Your order {{code}} of ₹{{amount}} is confirmed.'],
        ]],
        'order_status' => ['Order status update', 'user', 'orders', ['name', 'code', 'status', 'tracking'], [
            'email' => ['Order {{code}} is {{status}}', "Namaste {{first_name}},\n\nYour order {{code}} is {{status}}. {{tracking}}"],
            'push' => ['Order {{status}}', 'Your order {{code}} is {{status}}. {{tracking}}'],
            'inapp' => ['Order {{status}}', 'Your order {{code}} is {{status}}. {{tracking}}', 'order'],
            'whatsapp' => ['order_update', 'first_name,code,status', 'Your order {{code}} is {{status}}.'],
        ]],
        'chat_message' => ['New chat message', 'user', 'chat', ['name', 'from', 'message'], [
            'push' => ['{{from}}', '{{message}}'],
        ]],
        'missed_call' => ['Missed call', 'user', 'calls', ['name', 'from'], [
            'push' => ['Missed call', '{{from}} could not take your call. Try again in a few minutes.'],
        ]],
        'post_comment' => ['New comment on your post', 'user', 'community', ['name', 'from', 'comment', 'community'], [
            'push' => ['💬 {{from}} commented', '{{comment}}'],
            'inapp' => ['{{from}} commented on your post', '{{comment}}', 'info'],
        ]],
        'live_started' => ['Astrologer went live', 'user', 'live', ['name', 'astrologer', 'title'], [
            'push' => ['🔴 {{astrologer}} is live', '{{title}}'],
            'inapp' => ['{{astrologer}} is live now', '{{title}}', 'info'],
        ]],
        'daily_horoscope' => ['Daily horoscope', 'user', 'horoscope', ['name', 'sign', 'prediction'], [
            'push' => ['Your {{sign}} horoscope today ✨', '{{prediction}}'],
            'email' => ['Your {{sign}} horoscope for today', "Namaste {{first_name}},\n\n{{prediction}}\n\nOpen the app for love, career, health and your lucky number."],
        ]],
        'birthday' => ['Birthday wishes', 'user', 'horoscope', ['name'], [
            'push' => ['Happy Birthday, {{first_name}}! 🎂', 'Wishing you a blessed year ahead. See what the stars say for your new year.'],
            'email' => ['Happy Birthday, {{first_name}}! 🎂', "Namaste {{first_name}},\n\nThe whole {{app_name}} family wishes you a very happy birthday and a blessed year ahead. 🙏"],
            'inapp' => ['Happy Birthday! 🎂', 'Wishing you a blessed year ahead.', 'offer'],
        ]],
        'support_reply' => ['Support reply', 'user', 'support', ['name', 'subject', 'reply'], [
            'email' => ['Re: {{subject}}', "Namaste {{first_name}},\n\n{{reply}}\n\n— {{app_name}} support"],
            'push' => ['Support replied: {{subject}}', '{{reply}}'],
            'inapp' => ['Support replied: {{subject}}', '{{reply}}', 'info'],
        ]],
        'badge_earned' => ['Badge earned', 'user', 'rewards', ['name', 'badge', 'coins'], [
            'push' => ['New badge: {{badge}} 🏅', 'Well done, {{first_name}}! +{{coins}} coins added.'],
            'inapp' => ['You earned the {{badge}} badge 🏅', '+{{coins}} coins added to your rewards.', 'offer'],
        ]],
        'referral_reward' => ['Referral reward', 'user', 'rewards', ['name', 'friend', 'amount', 'coins'], [
            'push' => ['Referral reward 🎉', '{{friend}} joined with your code. ₹{{amount}} bonus + {{coins}} coins added.'],
            'inapp' => ['Referral reward 🎉', '{{friend}} joined with your code. ₹{{amount}} bonus + {{coins}} coins added.', 'wallet'],
            'email' => ['Your friend joined {{app_name}} 🎉', "Namaste {{first_name}},\n\n{{friend}} joined using your referral code. We have added ₹{{amount}} bonus and {{coins}} coins to your account.\n\nKeep inviting!"],
        ]],
        'streak_reminder' => ['Streak reminder (evening)', 'user', 'rewards', ['name', 'streak'], [
            'push' => ['Keep your {{streak}}-day streak 🔥', 'Check in today so you do not lose your streak.'],
        ]],
        'festival_greeting' => ['Festival greeting', 'user', 'calendar', ['name', 'festival', 'greeting'], [
            'push' => ['Happy {{festival}} 🪔', '{{greeting}}'],
            'inapp' => ['Happy {{festival}} 🪔', '{{greeting}}', 'offer'],
            'email' => ['Happy {{festival}} from {{app_name}}', "Namaste {{first_name}},\n\n{{greeting}}"],
            'whatsapp' => ['festival_greeting', 'first_name,festival', 'Happy {{festival}}, {{first_name}}!'],
        ]],
        'vrat_reminder' => ['Vrat reminder', 'user', 'calendar', ['name', 'vrat', 'note', 'when'], [
            'push' => ['{{vrat}} is {{when}} 🙏', '{{note}}'],
            'inapp' => ['{{vrat}} is {{when}}', '{{note}}', 'info'],
        ]],
        'anniversary' => ['Anniversary wishes', 'user', 'horoscope', ['name'], [
            'push' => ['Happy Anniversary, {{first_name}}! 💐', 'Wishing you love and blessings together. See what the stars say for your bond.'],
            'inapp' => ['Happy Anniversary! 💐', 'Wishing you love and blessings together.', 'offer'],
            'email' => ['Happy Anniversary, {{first_name}}! 💐', "Namaste {{first_name}},\n\nThe {{app_name}} family wishes you a very happy anniversary and a lifetime of blessings together. 🙏"],
        ]],
        'daily_inspiration' => ['Daily inspiration (quote + mantra)', 'user', 'horoscope', ['name', 'quote', 'author', 'mantra'], [
            'push' => ['Today\'s inspiration ✨', '"{{quote}}" — {{author}}'],
        ]],
        'reengage' => ['Re-engagement (inactive users)', 'user', 'promotions', ['name', 'title', 'message'], [
            'push' => ['{{title}}', '{{message}}'],
            'inapp' => ['{{title}}', '{{message}}', 'offer'],
            'email' => ['{{title}}', "Namaste {{first_name}},\n\n{{message}}"],
        ]],
        // ---------- astrologers ----------
        'astro_welcome' => ['Welcome (new astrologer)', 'astrologer', 'account', ['name'], [
            'email' => ['Welcome to {{app_name}}, {{first_name}}', "Namaste {{first_name}},\n\nThank you for registering as an astrologer. We will review your documents and let you know once your profile is approved."],
            'inapp' => ['Welcome to {{app_name}}', 'We will review your documents shortly.', 'info'],
        ]],
        'astro_approval' => ['Astrologer approval update', 'astrologer', 'account', ['name', 'status', 'reason'], [
            'email' => ['Your astrologer profile is {{status}}', "Namaste {{first_name}},\n\nYour profile is {{status}}. {{reason}}"],
            'push' => ['Profile {{status}}', '{{reason}}'],
            'inapp' => ['Profile {{status}}', '{{reason}}', 'info'],
            'whatsapp' => ['astrologer_approval', 'first_name,status', 'Your astrologer profile is {{status}}.'],
        ]],
        'astro_account_updated' => ['Account updated (astrologer)', 'astrologer', 'account', ['name', 'change'], [
            'email' => ['Your {{app_name}} account was updated', "Namaste {{first_name}},\n\n{{change}}\n\nIf this was not you, reset your password and contact support."],
            'inapp' => ['Account updated', '{{change}}', 'info'],
        ]],
        'astro_appointment' => ['New / changed appointment (astrologer)', 'astrologer', 'bookings', ['name', 'user', 'type', 'when', 'change'], [
            'email' => ['Appointment {{change}}: {{when}}', "Namaste {{first_name}},\n\n{{user}} — {{type}} consultation on {{when}} ({{change}})."],
            'push' => ['Appointment {{change}}', '{{user}} · {{type}} · {{when}}'],
            'inapp' => ['Appointment {{change}}', '{{user}} · {{type}} consultation on {{when}}.', 'appointment'],
            'whatsapp' => ['astrologer_appointment', 'first_name,user,when', 'New appointment with {{user}} on {{when}}.'],
        ]],
        'astro_appointment_reminder' => ['Appointment reminder (astrologer)', 'astrologer', 'bookings', ['name', 'user', 'type', 'when', 'in'], [
            'push' => ['Consultation {{in}} ⏰', '{{user}} · {{type}} at {{when}}. Please be online.'],
            'inapp' => ['Appointment reminder', '{{user}} · {{type}} at {{when}} ({{in}}).', 'appointment'],
            'whatsapp' => ['astrologer_reminder', 'first_name,user,when', 'Reminder: consultation with {{user}} at {{when}}.'],
        ]],
        'astro_post_comment' => ['New comment on your post (astrologer)', 'astrologer', 'community', ['name', 'from', 'comment', 'community'], [
            'push' => ['💬 {{from}} commented', '{{comment}}'],
            'inapp' => ['{{from}} commented on your post', '{{comment}}', 'info'],
        ]],
        'astro_gift_received' => ['Gift received (astrologer)', 'astrologer', 'payments', ['name', 'from', 'gift', 'amount'], [
            'push' => ['🎁 {{from}} sent you {{gift}}', 'A gift worth ₹{{amount}} was added to your earnings.'],
            'inapp' => ['{{from}} sent you {{gift}}', 'A gift worth ₹{{amount}} was added to your earnings.', 'info'],
        ]],
        'astro_chat_message' => ['New chat message (astrologer)', 'astrologer', 'chat', ['name', 'from', 'message'], [
            'push' => ['{{from}}', '{{message}}'],
        ]],
        'astro_incoming_call' => ['Incoming call (astrologer)', 'astrologer', 'calls', ['name', 'from', 'type'], [
            'push' => ['📞 Incoming {{type}} call', '{{from}} is calling you. Open the app to answer.'],
        ]],
        'astro_payout' => ['Withdrawal / payout update', 'astrologer', 'payments', ['name', 'amount', 'status', 'method'], [
            'email' => ['Withdrawal {{status}}: ₹{{amount}}', "Namaste {{first_name}},\n\nYour withdrawal of ₹{{amount}} ({{method}}) is {{status}}."],
            'push' => ['Withdrawal {{status}}', '₹{{amount}} - {{method}}'],
            'inapp' => ['Withdrawal {{status}}', '₹{{amount}} - {{method}}', 'wallet'],
        ]],
        'admin_message' => ['Message from the team (sent from the user page)', 'user', 'account', ['name', 'title', 'message'], [
            'email' => ['{{title}}', "Namaste {{first_name}},

{{message}}

— {{app_name}} team"],
            'push' => ['{{title}}', '{{message}}'],
            'inapp' => ['{{title}}', '{{message}}', 'info'],
        ]],
        'astro_support_reply' => ['Support reply (astrologer)', 'astrologer', 'support', ['name', 'subject', 'reply'], [
            'email' => ['Re: {{subject}}', "Namaste {{first_name}},\n\n{{reply}}\n\n— {{app_name}} support"],
            'push' => ['Support replied: {{subject}}', '{{reply}}'],
            'inapp' => ['Support replied: {{subject}}', '{{reply}}', 'info'],
        ]],
    ];
}

/* ---------------- templates ---------------- */

/** Template for an event + channel: the admin's saved version over the built-in default. Null = channel not used. */
function notify_template(string $event, string $channel): ?array
{
    static $rows = null;
    if ($rows === null) {
        $rows = [];
        foreach (q('SELECT * FROM notification_templates')->fetchAll() as $r) $rows[$r['event_key'] . '|' . $r['channel']] = $r;
    }
    $def = notify_events()[$event][4][$channel] ?? null;
    $row = $rows["$event|$channel"] ?? null;
    if (!$def && !$row) return null;
    $base = match ($channel) {
        'whatsapp' => ['is_active' => false, 'subject' => null, 'body' => $def[2] ?? '', 'wa_template' => $def[0] ?? '', 'wa_lang' => 'en', 'wa_params' => $def[1] ?? ''],
        'inapp' => ['is_active' => true, 'subject' => $def[0] ?? '', 'body' => $def[1] ?? '', 'kind' => $def[2] ?? 'info'],
        default => ['is_active' => true, 'subject' => $def[0] ?? '', 'body' => $def[1] ?? ''],
    };
    if ($row) {
        $base = array_merge($base, array_filter([
            'subject' => $row['subject'], 'body' => $row['body'], 'wa_template' => $row['wa_template'], 'wa_lang' => $row['wa_lang'], 'wa_params' => $row['wa_params'],
        ], fn($v) => $v !== null));
        $base['is_active'] = (bool)$row['is_active'];
        $base['customized'] = true;
    }
    return $base;
}

function notify_render(?string $text, array $vars): string
{
    return trim(preg_replace_callback('/\{\{\s*(\w+)\s*\}\}/', fn($m) => (string)($vars[$m[1]] ?? ''), (string)$text));
}

/* ---------------- recipients & preferences ---------------- */

function notify_recipient(string $type, int $id): ?array
{
    $r = $type === 'user'
        ? q('SELECT id, name, email, phone, city, language, birth_date, wallet_balance, bonus_balance, status FROM app_users WHERE id = ?', [$id])->fetch()
        : q('SELECT id, name, email, phone, city FROM astrologers WHERE id = ?', [$id])->fetch();
    if (!$r || ($r['status'] ?? 'active') === 'blocked') return null;
    return $r;
}

/** Saved choices merged over the defaults (everything on, except WhatsApp marketing which needs an opt-in). */
function notify_prefs(string $type, int $id): array
{
    $row = q('SELECT prefs FROM notification_prefs WHERE owner_type = ? AND owner_id = ?', [$type, $id])->fetch();
    $saved = $row ? (json_decode((string)$row['prefs'], true) ?: []) : [];
    $out = ['channels' => [], 'promo_frequency' => $saved['promo_frequency'] ?? 'weekly'];
    foreach (NOTIFY_CATEGORIES as $cat => [, , $chs]) {
        foreach ($chs as $ch) {
            $default = !($ch === 'whatsapp' && in_array($cat, NOTIFY_MARKETING, true));
            $out['channels'][$cat][$ch] = (bool)($saved['channels'][$cat][$ch] ?? $default);
        }
    }
    return $out;
}

function notify_unsubscribe_token(string $type, int $id): string
{
    $t = q('SELECT unsubscribe_token FROM notification_prefs WHERE owner_type = ? AND owner_id = ?', [$type, $id])->fetchColumn();
    if ($t) return $t;
    $t = bin2hex(random_bytes(16));
    q('INSERT INTO notification_prefs (owner_type, owner_id, prefs, unsubscribe_token) VALUES (?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE unsubscribe_token = unsubscribe_token', [$type, $id, '{}', $t]);
    return (string)q('SELECT unsubscribe_token FROM notification_prefs WHERE owner_type = ? AND owner_id = ?', [$type, $id])->fetchColumn();
}

function notify_save_prefs(string $type, int $id, array $prefs): void
{
    notify_unsubscribe_token($type, $id);
    q('UPDATE notification_prefs SET prefs = ? WHERE owner_type = ? AND owner_id = ?', [json_encode($prefs), $type, $id]);
}

/** Why a message on this channel must not be sent (null = allowed). */
function notify_blocked(array $prefs, string $category, string $channel): ?string
{
    $cat = NOTIFY_CATEGORIES[$category] ?? null;
    if (!$cat) return null;
    if ($cat[3]) return null; // always on
    if (!in_array($channel, $cat[2], true)) return null; // not a choice for this category
    if (in_array($category, NOTIFY_MARKETING, true) && ($prefs['promo_frequency'] ?? 'weekly') === 'off') return 'Unsubscribed from marketing';
    return ($prefs['channels'][$category][$channel] ?? true) ? null : 'Turned off by the person';
}

function notify_setting(string $key): string
{
    return app_setting($key, NOTIFY_SETTING_DEFAULTS[$key] ?? '');
}

/** End of quiet hours when "now" is inside them, else null. */
function notify_quiet_until(): ?string
{
    $start = notify_setting('notify_quiet_start');
    $end = notify_setting('notify_quiet_end');
    if (!preg_match('/^\d{2}:\d{2}$/', $start) || !preg_match('/^\d{2}:\d{2}$/', $end) || $start === $end) return null;
    $now = date('H:i');
    $inside = $start < $end ? ($now >= $start && $now < $end) : ($now >= $start || $now < $end);
    if (!$inside) return null;
    $day = ($start > $end && $now >= $start) ? 'tomorrow' : 'today';
    return date('Y-m-d H:i:s', strtotime("$day $end"));
}

/* ---------------- queue ---------------- */

/**
 * Sends an event to one person on every channel that has an active template, they allow, and can receive.
 * $opt: dedupe (string, stops duplicates), data (push data), only (list of channels).
 */
function notify_event(string $event, string $ownerType, int $ownerId, array $vars = [], array $opt = []): void
{
    try {
        $def = notify_events()[$event] ?? null;
        if (!$def || $ownerId <= 0) return;
        $who = notify_recipient($ownerType, $ownerId);
        if (!$who) return;
        $category = $def[2];
        $vars = notify_vars($who, $vars);
        $prefs = notify_prefs($ownerType, $ownerId);
        foreach (NOTIFY_CHANNELS as $ch) {
            if (!empty($opt['only']) && !in_array($ch, $opt['only'], true)) continue;
            $tpl = notify_template($event, $ch);
            if (!$tpl || !$tpl['is_active']) continue;
            notify_queue_one($event, null, $category, $ch, $ownerType, $who, $tpl, $vars, $prefs, $opt);
        }
    } catch (Throwable $e) {
        error_log("notify_event $event failed: " . $e->getMessage()); // never break the action that triggered it
    }
}

function notify_vars(array $who, array $vars): array
{
    $name = trim((string)($who['name'] ?? '')) ?: 'Devotee';
    return $vars + [
        'name' => $name, 'first_name' => explode(' ', $name)[0],
        'app_name' => app_setting('dharm_app_name', 'Astrovani') ?: 'Astrovani',
        'city' => $who['city'] ?? '', 'support_phone' => app_setting('app_support_phone', ''),
        'sign' => !empty($who['birth_date']) ? (SIGNS[sun_sign_of($who['birth_date'])] ?? '') : '',
        'wallet' => isset($who['wallet_balance']) ? number_format((float)$who['wallet_balance'] + (float)($who['bonus_balance'] ?? 0)) : '',
        'date' => date('d M Y'),
    ];
}

/** Renders and queues one message (or records why it was skipped). */
function notify_queue_one(string $event, ?int $campaignId, string $category, string $ch, string $ownerType, array $who, array $tpl, array $vars, array $prefs, array $opt = []): string
{
    $title = notify_render($tpl['subject'] ?? '', $vars);
    $body = notify_render($tpl['body'] ?? '', $vars);
    $payload = ['category' => $category, 'data' => $opt['data'] ?? [], 'image' => $opt['image'] ?? null, 'link' => $opt['link'] ?? null, 'link_label' => $opt['link_label'] ?? null];
    $status = 'queued';
    $error = null;
    $recipient = null;

    $why = notify_blocked($prefs, $category, $ch);
    if ($why) {
        [$status, $error] = ['skipped', $why];
    } elseif ($ch === 'email') {
        $recipient = $who['email'] ?? null;
        if (!$recipient || !filter_var($recipient, FILTER_VALIDATE_EMAIL)) [$status, $error] = ['skipped', 'No email address'];
        $payload['marketing'] = in_array($category, NOTIFY_MARKETING, true) || in_array($category, ['horoscope', 'live'], true);
    } elseif ($ch === 'whatsapp') {
        $recipient = $who['phone'] ?? null;
        if (!$recipient) [$status, $error] = ['skipped', 'No mobile number'];
        elseif (!notify_whatsapp_ready()) [$status, $error] = ['skipped', 'WhatsApp is not set up'];
        $payload['wa'] = [
            'template' => $tpl['wa_template'] ?? '', 'lang' => $tpl['wa_lang'] ?: 'en',
            'params' => array_map(fn($p) => (string)($vars[trim($p)] ?? ''), array_values(array_filter(explode(',', (string)($tpl['wa_params'] ?? '')), 'trim'))),
        ];
        if ($status === 'queued' && $payload['wa']['template'] === '') [$status, $error] = ['skipped', 'No WhatsApp template name'];
    } elseif ($ch === 'push') {
        $n = (int)q('SELECT COUNT(*) FROM push_tokens WHERE owner_type = ? AND owner_id = ?', [$ownerType, $who['id']])->fetchColumn();
        $recipient = $n . ' device' . ($n === 1 ? '' : 's');
        if (!$n) [$status, $error] = ['skipped', 'No app device registered for push'];
        elseif (!fcm_ready()) [$status, $error] = ['skipped', 'Push (Firebase) is not set up'];
    } elseif ($ch === 'inapp') {
        $recipient = 'bell';
        notify($ownerType, (int)$who['id'], $title, $body ?: null, $tpl['kind'] ?? ($campaignId ? 'offer' : 'info'));
        $status = 'sent';
    }

    $sendAfter = ($status === 'queued' && in_array($ch, ['push', 'whatsapp'], true) && in_array($category, NOTIFY_QUIET, true)) ? notify_quiet_until() : null;
    $ins = q('INSERT IGNORE INTO notification_log (event_key, campaign_id, channel, owner_type, owner_id, recipient, title, body, payload, status, error, dedupe_key, send_after, created_at, sent_at)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), ?)', [
        $event, $campaignId, $ch, $ownerType, $who['id'], $recipient ? mb_substr((string)$recipient, 0, 190) : null,
        mb_substr($title, 0, 200), $body, json_encode($payload, JSON_UNESCAPED_UNICODE), $status, $error,
        $opt['dedupe'] ?? null, $sendAfter, $status === 'sent' ? date('Y-m-d H:i:s') : null,
    ]);
    if ($ins->rowCount() && $status === 'queued') notify_process_after_response();
    return $status;
}

/** Sends queued messages after the response has been delivered (so the app never waits for email / WhatsApp). */
function notify_process_after_response(): void
{
    static $registered = false;
    if ($registered || PHP_SAPI === 'cli') return;
    $registered = true;
    register_shutdown_function(function () {
        ignore_user_abort(true);
        @set_time_limit(120);
        if (function_exists('fastcgi_finish_request')) fastcgi_finish_request();
        elseif (function_exists('litespeed_finish_request')) litespeed_finish_request();
        try {
            notify_process(50);
        } catch (Throwable $e) {
            error_log('notify_process failed: ' . $e->getMessage());
        }
    });
}

/** Sends up to $limit queued messages. Returns how many were attempted. */
function notify_process(int $limit = 100): int
{
    $rows = q("SELECT * FROM notification_log WHERE status = 'queued' AND (send_after IS NULL OR send_after <= NOW()) ORDER BY id LIMIT " . (int)$limit)->fetchAll();
    $done = 0;
    foreach ($rows as $r) {
        // claim it, so two runs never send the same message
        if (!q("UPDATE notification_log SET attempts = attempts + 1 WHERE id = ? AND status = 'queued' AND attempts = ?", [$r['id'], $r['attempts']])->rowCount()) continue;
        $done++;
        $payload = json_decode((string)$r['payload'], true) ?: [];
        try {
            $error = match ($r['channel']) {
                'email' => notify_send_email($r, $payload),
                'whatsapp' => notify_send_whatsapp($r, $payload),
                'push' => notify_send_push($r, $payload),
                default => null,
            };
        } catch (Throwable $e) {
            $error = $e->getMessage();
        }
        if ($error === null) {
            q("UPDATE notification_log SET status = 'sent', sent_at = NOW(), error = NULL WHERE id = ?", [$r['id']]);
        } elseif ((int)$r['attempts'] + 1 < 3 && !str_starts_with($error, '!')) {
            q("UPDATE notification_log SET error = ?, send_after = DATE_ADD(NOW(), INTERVAL 5 MINUTE) WHERE id = ?", [mb_substr($error, 0, 255), $r['id']]);
        } else {
            q("UPDATE notification_log SET status = 'failed', error = ? WHERE id = ?", [mb_substr(ltrim($error, '!'), 0, 255), $r['id']]);
        }
    }
    return $done;
}

/* ---------------- channel senders (return null on success, or an error; "!" = do not retry) ---------------- */

function notify_base_url(): string
{
    $saved = app_setting('site_base_url', '');
    if (!empty($_SERVER['HTTP_HOST'])) {
        $scheme = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https' ? 'https' : 'http';
        $base = $scheme . '://' . $_SERVER['HTTP_HOST'] . rtrim(str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/api/index.php')), '/');
        if ($base !== $saved) set_setting('site_base_url', $base); // remembered for cron, which has no web address
        return $base;
    }
    return $saved;
}

function notify_send_email(array $r, array $payload): ?string
{
    $unsub = null;
    if (!empty($payload['marketing'])) {
        $unsub = notify_base_url() . '/unsubscribe?t=' . notify_unsubscribe_token($r['owner_type'], (int)$r['owner_id']) . '&c=' . rawurlencode($payload['category'] ?? 'promotions');
    }
    $button = !empty($payload['link']) ? [$payload['link_label'] ?? 'Open', an_click_url((int)$r['id'])] : null;
    $html = notify_email_html((string)$r['title'], (string)$r['body'], $payload['image'] ?? null, $unsub, an_open_pixel_url((int)$r['id']), $button);
    $text = $r['body'] . ($unsub ? "\n\n—\nUnsubscribe: $unsub" : '');
    $headers = $unsub ? ['List-Unsubscribe: <' . $unsub . '>', 'List-Unsubscribe-Post: List-Unsubscribe=One-Click'] : [];
    return send_mail((string)$r['recipient'], (string)$r['title'], $text, $html, $headers) ? null : 'Email could not be sent (check SMTP settings)';
}

/** Branded HTML email: logo, title, message, optional image and unsubscribe footer. */
function notify_email_html(string $title, string $body, ?string $image, ?string $unsubscribe, ?string $pixel = null, ?array $button = null): string
{
    $s = all_settings();
    $app = htmlspecialchars(($s['dharm_app_name'] ?? '') ?: 'Astrovani');
    $brand = preg_match('/^#[0-9a-fA-F]{6}$/', $s['app_primary_color'] ?? '') ? $s['app_primary_color'] : '#F97316';
    $header = preg_match('/^#[0-9a-fA-F]{6}$/', $s['app_header_color'] ?? '') ? $s['app_header_color'] : '#0D1033';
    $base = notify_base_url();
    $logo = !empty($s['logo']) ? (preg_match('#^https?://#', $s['logo']) ? $s['logo'] : $base . '/' . ltrim($s['logo'], '/')) : '';
    $paras = implode('', array_map(fn($p) => '<p style="margin:0 0 14px;line-height:1.6">' . nl2br(htmlspecialchars($p)) . '</p>', preg_split("/\n\s*\n/", trim($body))));
    $img = $image ? '<img src="' . htmlspecialchars($image) . '" alt="" style="width:100%;border-radius:12px;margin:0 0 16px">' : '';
    $foot = $unsubscribe ? '<a href="' . htmlspecialchars($unsubscribe) . '" style="color:#8a8799">Unsubscribe</a> · ' : '';
    return '<!doctype html><html><body style="margin:0;background:#f6f3ee;font-family:Arial,Helvetica,sans-serif;color:#1b1a33">'
        . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:24px 12px">'
        . '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px;background:#fff;border-radius:16px;overflow:hidden">'
        . '<tr><td style="background:' . $header . ';padding:22px 26px;color:#fff;font-size:20px;font-weight:bold">'
        . ($logo ? '<img src="' . htmlspecialchars($logo) . '" alt="' . $app . '" height="36" style="vertical-align:middle;margin-right:10px">' : '') . $app . '</td></tr>'
        . '<tr><td style="height:4px;background:' . $brand . '"></td></tr>'
        . '<tr><td style="padding:26px">' . '<h1 style="font-size:20px;margin:0 0 16px">' . htmlspecialchars($title) . '</h1>' . $img . $paras
        . ($button ? '<p style="margin:20px 0 4px"><a href="' . htmlspecialchars($button[1]) . '" style="background:' . $brand . ';color:#fff;text-decoration:none;padding:12px 22px;border-radius:10px;font-weight:bold;display:inline-block">' . htmlspecialchars($button[0]) . '</a></p>' : '')
        . ($pixel ? '<img src="' . htmlspecialchars($pixel) . '" width="1" height="1" alt="" style="display:block">' : '') . '</td></tr>'
        . '<tr><td style="padding:16px 26px;background:#faf8f5;color:#8a8799;font-size:12px">' . $foot
        . 'You get this email because you have an account on ' . $app . '.</td></tr>'
        . '</table></td></tr></table></body></html>';
}

function notify_whatsapp_ready(): bool
{
    return login_setting('whatsapp_phone_number_id') !== '' && login_setting('whatsapp_token') !== '';
}

function notify_send_whatsapp(array $r, array $payload): ?string
{
    $wa = $payload['wa'] ?? [];
    $err = whatsapp_send_template((string)$r['recipient'], (string)($wa['template'] ?? ''), (string)($wa['lang'] ?? 'en'), $wa['params'] ?? [], $payload['image'] ?? null);
    if ($err === null && ($GLOBALS['__wa_last_id'] ?? '') !== '') q('UPDATE notification_log SET provider_id = ? WHERE id = ?', [$GLOBALS['__wa_last_id'], $r['id']]);
    return $err;
}

/** WhatsApp Cloud API template message with body parameters (and optional header image). Null = sent. */
function whatsapp_send_template(string $phone, string $template, string $lang, array $params, ?string $image = null): ?string
{
    $id = login_setting('whatsapp_phone_number_id');
    $token = login_setting('whatsapp_token');
    if ($id === '' || $token === '') return '!WhatsApp is not set up';
    $digits = preg_replace('/\D/', '', $phone);
    $to = strlen($digits) === 10 ? '91' . $digits : $digits;
    $components = [];
    if ($image) $components[] = ['type' => 'header', 'parameters' => [['type' => 'image', 'image' => ['link' => $image]]]];
    if ($params) $components[] = ['type' => 'body', 'parameters' => array_map(fn($p) => ['type' => 'text', 'text' => $p === '' ? '-' : $p], array_values($params))];
    $res = http_json('https://graph.facebook.com/v21.0/' . rawurlencode($id) . '/messages', [
        'messaging_product' => 'whatsapp', 'to' => $to, 'type' => 'template',
        'template' => array_filter(['name' => $template, 'language' => ['code' => $lang ?: 'en'], 'components' => $components ?: null]),
    ], ['Authorization: Bearer ' . $token]);
    $GLOBALS['__wa_last_id'] = $res['messages'][0]['id'] ?? '';
    if (!empty($res['messages'][0]['id'])) return null;
    $msg = $res['error']['message'] ?? 'No response from WhatsApp';
    $permanent = in_array((int)($res['error']['code'] ?? 0), [100, 131026, 132000, 132001, 132005, 132012], true);
    return ($permanent ? '!' : '') . 'WhatsApp: ' . $msg;
}

/* ---------------- push (Firebase Cloud Messaging HTTP v1) ---------------- */

function fcm_service_account(): ?array
{
    $sa = json_decode(notify_setting('fcm_service_account'), true);
    return is_array($sa) && !empty($sa['private_key']) && !empty($sa['client_email']) ? $sa : null;
}

function fcm_ready(): bool
{
    return fcm_service_account() !== null;
}

/** OAuth access token from the service account (signed JWT), cached for ~55 minutes. */
function fcm_access_token(): ?string
{
    $cached = json_decode(app_setting('fcm_access_token', ''), true);
    if (is_array($cached) && ($cached['exp'] ?? 0) > time() + 60) return $cached['token'];
    $sa = fcm_service_account();
    if (!$sa) return null;
    $b64 = fn(string $s) => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
    $now = time();
    $unsigned = $b64(json_encode(['alg' => 'RS256', 'typ' => 'JWT'])) . '.' . $b64(json_encode([
        'iss' => $sa['client_email'], 'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
        'aud' => $sa['token_uri'] ?? 'https://oauth2.googleapis.com/token', 'iat' => $now, 'exp' => $now + 3600,
    ]));
    if (!openssl_sign($unsigned, $sig, $sa['private_key'], 'sha256WithRSAEncryption')) return null;
    $ch = curl_init($sa['token_uri'] ?? 'https://oauth2.googleapis.com/token');
    curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 15, CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => http_build_query(['grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion' => $unsigned . '.' . $b64($sig)])]);
    $res = json_decode((string)curl_exec($ch), true) ?: [];
    curl_close($ch);
    if (empty($res['access_token'])) return null;
    set_setting('fcm_access_token', json_encode(['token' => $res['access_token'], 'exp' => $now + (int)($res['expires_in'] ?? 3600) - 300]));
    return $res['access_token'];
}

/** Sends to every device of the person; removes devices Firebase says are gone. */
function notify_send_push(array $r, array $payload): ?string
{
    $sa = fcm_service_account();
    if (!$sa) return '!Push (Firebase) is not set up';
    $token = fcm_access_token();
    if (!$token) return 'Could not get a Firebase access token (check the service account JSON)';
    $devices = q('SELECT id, token FROM push_tokens WHERE owner_type = ? AND owner_id = ?', [$r['owner_type'], $r['owner_id']])->fetchAll();
    if (!$devices) return '!No app device registered for push';
    $data = array_map('strval', ($payload['data'] ?? []) + ['event' => $r['event_key'], 'category' => $payload['category'] ?? '', 'log_id' => (string)$r['id']]);
    $urgent = in_array($payload['category'] ?? '', ['calls', 'chat', 'bookings'], true);
    $ok = 0;
    $lastError = null;
    foreach ($devices as $d) {
        $msg = ['message' => [
            'token' => $d['token'],
            'notification' => array_filter(['title' => $r['title'], 'body' => mb_substr((string)$r['body'], 0, 240), 'image' => $payload['image'] ?? null]),
            'data' => (object)$data,
            'android' => ['priority' => $urgent ? 'HIGH' : 'NORMAL', 'notification' => ['sound' => 'default']],
            'apns' => ['payload' => ['aps' => ['sound' => 'default']]],
        ]];
        $ch = curl_init('https://fcm.googleapis.com/v1/projects/' . rawurlencode($sa['project_id'] ?? notify_setting('fcm_project_id')) . '/messages:send');
        curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 15, CURLOPT_POST => true, CURLOPT_POSTFIELDS => json_encode($msg),
            CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . $token, 'Content-Type: application/json']]);
        $res = json_decode((string)curl_exec($ch), true) ?: [];
        $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);
        if ($code === 200) {
            $ok++;
        } elseif ($code === 404 || ($res['error']['status'] ?? '') === 'NOT_FOUND' || str_contains(json_encode($res), 'UNREGISTERED')) {
            q('DELETE FROM push_tokens WHERE id = ?', [$d['id']]); // app uninstalled / token expired
        } else {
            $lastError = 'Firebase: ' . ($res['error']['message'] ?? "HTTP $code");
        }
    }
    if ($ok) return null;
    return $lastError ? '!' . $lastError : '!No active devices';
}

/* ---------------- campaigns ---------------- */

/** People a campaign goes to, as rows with id (+ birth_date for the sign filter). */
function campaign_audience(string $audience, array $f): array
{
    $where = [];
    $args = [];
    if ($audience === 'astrologers') {
        $sql = "SELECT id, name, email, phone, city FROM astrologers WHERE approval_status = 'approved'";
        if (!empty($f['city'])) { $where[] = 'city LIKE ?'; $args[] = '%' . $f['city'] . '%'; }
        if (!empty($f['language'])) { $where[] = 'languages LIKE ?'; $args[] = '%' . $f['language'] . '%'; }
    } else {
        $sql = "SELECT id, birth_date FROM app_users WHERE status = 'active'";
        if (!empty($f['city'])) { $where[] = 'city LIKE ?'; $args[] = '%' . $f['city'] . '%'; }
        if (!empty($f['language'])) { $where[] = 'language = ?'; $args[] = $f['language']; }
        if (!empty($f['inactive_days'])) { $where[] = '(last_seen_at IS NULL OR last_seen_at < DATE_SUB(NOW(), INTERVAL ? DAY))'; $args[] = (int)$f['inactive_days']; }
        if (!empty($f['active_days'])) { $where[] = 'last_seen_at >= DATE_SUB(NOW(), INTERVAL ? DAY)'; $args[] = (int)$f['active_days']; }
        if (!empty($f['joined_days'])) { $where[] = 'created_at >= DATE_SUB(NOW(), INTERVAL ? DAY)'; $args[] = (int)$f['joined_days']; }
        if (isset($f['min_wallet']) && $f['min_wallet'] !== '') { $where[] = '(wallet_balance + bonus_balance) >= ?'; $args[] = (float)$f['min_wallet']; }
        if (!empty($f['has_orders'])) $where[] = 'id IN (SELECT user_id FROM orders)';
        if (!empty($f['never_consulted'])) $where[] = 'id NOT IN (SELECT user_id FROM consultations)';
    }
    $rows = q($sql . ($where ? ' AND ' . implode(' AND ', $where) : '') . ' ORDER BY id', $args)->fetchAll();
    if ($audience === 'users' && !empty($f['sign'])) {
        $rows = array_values(array_filter($rows, fn($r) => !empty($r['birth_date']) && sun_sign_of($r['birth_date']) === $f['sign']));
    }
    return $rows;
}

/** Queues a campaign for everyone in its audience (personalised per person). */
function campaign_dispatch(array $c): int
{
    q("UPDATE notification_campaigns SET status = 'sending' WHERE id = ?", [$c['id']]);
    $type = $c['audience'] === 'astrologers' ? 'astrologer' : 'user';
    $channels = array_values(array_intersect(NOTIFY_CHANNELS, explode(',', (string)$c['channels'])));
    $cap = max(1, (int)notify_setting('notify_promo_cap'));
    $count = 0;
    foreach (campaign_audience($c['audience'], json_decode((string)$c['filters'], true) ?: []) as $row) {
        $who = notify_recipient($type, (int)$row['id']);
        if (!$who) continue;
        $count++;
        $prefs = notify_prefs($type, (int)$who['id']);
        $vars = notify_vars($who, []);
        $limit = null;
        if ($c['category'] === 'promotions') {
            $weekCap = ($prefs['promo_frequency'] ?? 'weekly') === 'weekly' ? 1 : $cap;
            $sentThisWeek = (int)q("SELECT COUNT(DISTINCT campaign_id) FROM notification_log WHERE owner_type = ? AND owner_id = ? AND event_key = 'campaign_promotions'
                                    AND status = 'sent' AND created_at >= DATE_SUB(NOW(), INTERVAL 7 DAY) AND campaign_id <> ?", [$type, $who['id'], $c['id']])->fetchColumn();
            if ($sentThisWeek >= $weekCap) $limit = 'Frequency limit reached';
        }
        foreach ($channels as $ch) {
            $tpl = ['subject' => $c['subject'] ?: $c['title'], 'body' => $c['body'], 'kind' => 'offer',
                'wa_template' => $c['wa_template'], 'wa_lang' => $c['wa_lang'], 'wa_params' => $c['wa_params']];
            $opt = ['dedupe' => "campaign:{$c['id']}:$type:{$who['id']}", 'image' => $c['image_url'] ?: null, 'link' => $c['link_url'] ?: null, 'link_label' => 'View offer',
                'data' => ['type' => 'campaign', 'campaign_id' => (string)$c['id']]];
            if ($limit) {
                q('INSERT IGNORE INTO notification_log (event_key, campaign_id, channel, owner_type, owner_id, title, status, error, dedupe_key, created_at)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())', ['campaign_' . $c['category'], $c['id'], $ch, $type, $who['id'], $c['title'], 'skipped', $limit, $opt['dedupe']]);
                continue;
            }
            notify_queue_one('campaign_' . $c['category'], (int)$c['id'], $c['category'], $ch, $type, $who, $tpl, $vars, $prefs, $opt);
        }
    }
    q("UPDATE notification_campaigns SET status = 'sent', sent_at = NOW(), targeted = ? WHERE id = ?", [$count, $c['id']]);
    return $count;
}

/* ---------------- scheduled jobs (cron) ---------------- */

/** Everything time-based: due campaigns, appointment reminders, daily horoscope, birthdays, then the send queue. */
function notify_cron(): array
{
    $out = ['campaigns' => 0, 'reminders' => 0, 'horoscopes' => 0, 'birthdays' => 0, 'sent' => 0];
    foreach (q("SELECT * FROM notification_campaigns WHERE status = 'scheduled' AND schedule_at <= NOW() ORDER BY schedule_at LIMIT 5")->fetchAll() as $c) {
        campaign_dispatch($c);
        $out['campaigns']++;
    }
    $out['reminders'] = notify_appointment_reminders();
    if (notify_setting('notify_horoscope_on') === '1' || notify_setting('notify_birthday_on') === '1') {
        $time = notify_setting('notify_horoscope_time');
        $today = date('Y-m-d');
        if (date('H:i') >= $time && app_setting('notify_daily_done', '') !== $today) {
            set_setting('notify_daily_done', $today);
            [$out['horoscopes'], $out['birthdays']] = notify_daily_messages();
        }
    }
    $today = date('Y-m-d');
    if (date('H:i') >= notify_setting('notify_horoscope_time') && app_setting('engage_daily_done', '') !== $today) {
        set_setting('engage_daily_done', $today);
        $out['engagement'] = engage_daily();
    }
    if (date('H:i') >= eng('streak_reminder_time') && app_setting('streak_reminder_done', '') !== $today) {
        set_setting('streak_reminder_done', $today);
        $out['streak_reminders'] = engage_streak_reminders();
    }
    $out['pooja_reminders'] = pooja_reminders();
    $out['premium'] = premium_cron();
    $out['sent'] = notify_process(300);
    set_setting('notify_cron_last_run', date('Y-m-d H:i:s'));
    return $out;
}

function notify_appointment_reminders(): int
{
    $n = 0;
    $windows = [];
    if (notify_setting('notify_reminder_24h') === '1') $windows['24h'] = [23 * 60, 25 * 60, 'tomorrow'];
    if (notify_setting('notify_reminder_1h') === '1') $windows['1h'] = [0, 65, 'in about an hour'];
    foreach ($windows as $key => [$from, $to, $in]) {
        $rows = q("SELECT a.*, s.name AS astro_name, u.name AS user_name FROM appointments a JOIN astrologers s ON s.id = a.astrologer_id JOIN app_users u ON u.id = a.user_id
                   WHERE a.status IN ('pending','confirmed') AND TIMESTAMP(a.slot_date, a.slot_time) BETWEEN DATE_ADD(NOW(), INTERVAL ? MINUTE) AND DATE_ADD(NOW(), INTERVAL ? MINUTE)",
            [$from, $to])->fetchAll();
        foreach ($rows as $a) {
            $when = date('d M, h:i A', strtotime($a['slot_date'] . ' ' . $a['slot_time']));
            $data = ['type' => 'appointment', 'appointment_id' => (string)$a['id']];
            notify_event('appointment_reminder', 'user', (int)$a['user_id'], ['astrologer' => $a['astro_name'], 'type' => $a['type'], 'when' => $when, 'in' => $in],
                ['dedupe' => "appt:{$a['id']}:$key:u", 'data' => $data]);
            notify_event('astro_appointment_reminder', 'astrologer', (int)$a['astrologer_id'], ['user' => $a['user_name'] ?: 'A user', 'type' => $a['type'], 'when' => $when, 'in' => $in],
                ['dedupe' => "appt:{$a['id']}:$key:a", 'data' => $data]);
            $n++;
        }
    }
    return $n;
}

/** Daily horoscope for everyone with a birth date, and birthday wishes. */
function notify_daily_messages(): array
{
    $today = date('Y-m-d');
    $horo = 0;
    $bday = 0;
    $texts = [];
    foreach (q("SELECT id, birth_date FROM app_users WHERE status = 'active' AND birth_date IS NOT NULL")->fetchAll() as $u) {
        if (notify_setting('notify_horoscope_on') === '1') {
            $sign = sun_sign_of($u['birth_date']);
            $texts[$sign] ??= notify_horoscope_text($sign, $today);
            notify_event('daily_horoscope', 'user', (int)$u['id'], ['sign' => SIGNS[$sign] ?? ucfirst($sign), 'prediction' => $texts[$sign]],
                ['dedupe' => "horo:$today:{$u['id']}", 'data' => ['type' => 'horoscope', 'sign' => $sign]]);
            $horo++;
        }
        if (notify_setting('notify_birthday_on') === '1' && substr($u['birth_date'], 5) === substr($today, 5)) {
            notify_event('birthday', 'user', (int)$u['id'], [], ['dedupe' => 'bday:' . date('Y') . ":{$u['id']}", 'data' => ['type' => 'horoscope']]);
            $bday++;
        }
    }
    return [$horo, $bday];
}

function notify_horoscope_text(string $sign, string $date): string
{
    $row = q("SELECT prediction FROM horoscopes WHERE sign = ? AND period = 'daily' AND for_date = ?", [$sign, $date])->fetchColumn();
    $text = $row ?: HORO_GENERAL[horo_seed($sign, 'daily', $date) % count(HORO_GENERAL)];
    return mb_strimwidth(trim($text), 0, 180, '…');
}

/** GET /cron/run?key=…  (or `php api/cron.php` from the server's cron). */
function h_cron_run(): void
{
    $key = app_setting('cron_key', '');
    if (PHP_SAPI !== 'cli' && ($key === '' || !hash_equals($key, (string)($_GET['key'] ?? '')))) fail('Invalid cron key', 403);
    @set_time_limit(300);
    json_out(['ok' => true, 'time' => date('Y-m-d H:i:s')] + notify_cron());
}

/* ---------------- unsubscribe (link in marketing emails) ---------------- */

function h_unsubscribe(): void
{
    $token = preg_replace('/[^a-f0-9]/', '', (string)($_GET['t'] ?? ''));
    $cat = (string)($_GET['c'] ?? 'promotions');
    $row = $token ? q('SELECT * FROM notification_prefs WHERE unsubscribe_token = ?', [$token])->fetch() : null;
    $app = htmlspecialchars(app_setting('dharm_app_name', 'Astrovani') ?: 'Astrovani');
    $msg = 'This unsubscribe link is not valid.';
    $done = false;
    if ($row) {
        $label = NOTIFY_CATEGORIES[$cat][0] ?? 'these';
        if ($_SERVER['REQUEST_METHOD'] === 'POST') {
            $prefs = json_decode((string)$row['prefs'], true) ?: [];
            $all = !empty($_POST['all']);
            foreach ($all ? array_keys(NOTIFY_CATEGORIES) : [$cat] as $c) {
                if (isset(NOTIFY_CATEGORIES[$c]) && !NOTIFY_CATEGORIES[$c][3]) $prefs['channels'][$c]['email'] = false;
            }
            if ($all) $prefs['promo_frequency'] = 'off';
            q('UPDATE notification_prefs SET prefs = ? WHERE unsubscribe_token = ?', [json_encode($prefs), $token]);
            $msg = $all ? 'You will no longer get marketing emails from us. Account, booking and payment emails will still arrive.' : "You will no longer get “{$label}” emails.";
            $done = true;
        } else {
            $msg = "Stop getting “{$label}” emails from $app?";
        }
    }
    header('Content-Type: text/html; charset=utf-8');
    $form = $row && !$done ? '<form method="post"><button name="one" value="1" style="background:#f97316;color:#fff;border:0;border-radius:10px;padding:12px 20px;font-size:15px;cursor:pointer">Unsubscribe</button>'
        . '<p><button name="all" value="1" style="background:none;border:0;color:#6f6c82;text-decoration:underline;cursor:pointer">Unsubscribe from all marketing emails</button></p></form>' : '';
    echo '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>' . $app . ' – email preferences</title></head>'
        . '<body style="font-family:Arial,sans-serif;background:#f6f3ee;margin:0;padding:40px 16px;color:#1b1a33"><div style="max-width:440px;margin:auto;background:#fff;border-radius:16px;padding:28px;text-align:center">'
        . '<h2 style="margin-top:0">' . $app . '</h2><p style="line-height:1.6">' . htmlspecialchars($msg) . '</p>' . $form
        . '<p style="color:#8a8799;font-size:12px">You can change all notification choices in the app under Profile → Notification Preferences.</p></div></body></html>';
    exit;
}

/* ---------------- app endpoints ---------------- */

/** POST /app/push/register {token, platform} */
function h_push_register(): void
{
    $me = app_auth();
    $token = trim((string)(body()['token'] ?? ''));
    if ($token === '' || strlen($token) > 255) fail('Invalid push token');
    q('INSERT INTO push_tokens (owner_type, owner_id, token, platform, last_seen_at) VALUES (?, ?, ?, ?, NOW())
       ON DUPLICATE KEY UPDATE owner_type = VALUES(owner_type), owner_id = VALUES(owner_id), platform = VALUES(platform), last_seen_at = NOW()',
        [$me['role'], $me['id'], $token, mb_substr((string)(body()['platform'] ?? ''), 0, 20)]);
    json_out(['ok' => true]);
}

/** POST /app/push/unregister {token} (logout) */
function h_push_unregister(): void
{
    $token = trim((string)(body()['token'] ?? ''));
    if ($token !== '') q('DELETE FROM push_tokens WHERE token = ?', [$token]);
    json_out(['ok' => true]);
}

/** GET /app/notification-prefs */
function h_notify_prefs(): void
{
    $me = app_auth();
    json_out(notify_prefs_payload($me['role'], (int)$me['id']));
}

function notify_prefs_payload(string $role, int $id): array
{
    $p = notify_prefs($role, $id);
    $shown = $role === 'astrologer' ? ['account', 'bookings', 'payments', 'chat', 'calls', 'support', 'announcements'] : array_keys(NOTIFY_CATEGORIES);
    $cats = [];
    foreach ($shown as $key) {
        [$label, $desc, $chs, $locked] = NOTIFY_CATEGORIES[$key];
        $cats[] = ['key' => $key, 'label' => $label, 'description' => $desc, 'locked' => $locked, 'marketing' => in_array($key, NOTIFY_MARKETING, true),
            'channels' => array_map(fn($ch) => ['key' => $ch, 'on' => $locked || $p['channels'][$key][$ch]], $chs)];
    }
    return ['categories' => $cats, 'promo_frequency' => $p['promo_frequency'],
        'frequency_options' => [['key' => 'all', 'label' => 'All offers'], ['key' => 'weekly', 'label' => 'At most one a week'], ['key' => 'off', 'label' => 'None (unsubscribe)']]];
}

/** POST /app/notification-prefs {channels: {category: {channel: bool}}, promo_frequency} */
function h_notify_save_prefs(): void
{
    $me = app_auth();
    $b = body();
    $cur = notify_prefs($me['role'], (int)$me['id']);
    foreach ((array)($b['channels'] ?? []) as $cat => $chs) {
        if (!isset(NOTIFY_CATEGORIES[$cat]) || NOTIFY_CATEGORIES[$cat][3]) continue;
        foreach ((array)$chs as $ch => $on) {
            if (in_array($ch, NOTIFY_CATEGORIES[$cat][2], true)) $cur['channels'][$cat][$ch] = (bool)$on;
        }
    }
    if (in_array($b['promo_frequency'] ?? '', ['all', 'weekly', 'off'], true)) $cur['promo_frequency'] = $b['promo_frequency'];
    notify_save_prefs($me['role'], (int)$me['id'], $cur);
    json_out(notify_prefs_payload($me['role'], (int)$me['id']));
}

/** Part of the app config: Firebase client settings so the apps can register for push (not secret). */
function push_config(): array
{
    $c = fn(string $k) => notify_setting($k);
    $on = $c('fcm_project_id') !== '' && $c('fcm_api_key') !== '' && $c('fcm_sender_id') !== '';
    return ['push' => ['enabled' => $on, 'project_id' => $c('fcm_project_id'), 'api_key' => $c('fcm_api_key'), 'sender_id' => $c('fcm_sender_id'),
        'app_id_user' => $c('fcm_app_id_user'), 'app_id_astrologer' => $c('fcm_app_id_astrologer')]];
}

/* ---------------- admin endpoints (module: notifications) ---------------- */

function h_admin_notify_templates(): void
{
    require_admin();
    $events = [];
    foreach (notify_events() as $key => [$label, $aud, $cat, $vars, $defaults]) {
        $chs = [];
        foreach (NOTIFY_CHANNELS as $ch) {
            $t = notify_template($key, $ch);
            if ($t) $chs[$ch] = $t + ['customized' => false];
        }
        $events[] = ['key' => $key, 'label' => $label, 'audience' => $aud, 'category' => $cat, 'category_label' => NOTIFY_CATEGORIES[$cat][0],
            'placeholders' => array_values(array_unique(array_merge($vars, ['first_name', 'app_name']))), 'channels' => $chs];
    }
    json_out(['events' => $events, 'whatsapp_ready' => notify_whatsapp_ready(), 'push_ready' => fcm_ready(), 'email_smtp' => app_setting('smtp_host', '') !== '']);
}

function h_admin_notify_save_template(): void
{
    require_admin();
    $b = body();
    $event = (string)($b['event_key'] ?? '');
    $ch = (string)($b['channel'] ?? '');
    if (!isset(notify_events()[$event]) || !in_array($ch, NOTIFY_CHANNELS, true)) fail('Unknown template');
    if (!empty($b['reset'])) {
        q('DELETE FROM notification_templates WHERE event_key = ? AND channel = ?', [$event, $ch]);
        json_out(['ok' => true]);
    }
    $active = !empty($b['is_active']) && $b['is_active'] !== '0' && $b['is_active'] !== 'false';
    if ($ch === 'whatsapp' && $active && trim((string)($b['wa_template'] ?? '')) === '') fail('Enter the approved WhatsApp template name');
    if ($ch !== 'whatsapp' && $active && trim((string)($b['body'] ?? '')) === '') fail('The message cannot be empty');
    q('INSERT INTO notification_templates (event_key, channel, is_active, subject, body, wa_template, wa_lang, wa_params) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE is_active = VALUES(is_active), subject = VALUES(subject), body = VALUES(body), wa_template = VALUES(wa_template), wa_lang = VALUES(wa_lang), wa_params = VALUES(wa_params)', [
        $event, $ch, $active ? 1 : 0, str_in($b, 'subject', 200), mb_substr((string)($b['body'] ?? ''), 0, 5000) ?: null,
        str_in($b, 'wa_template', 120), str_in($b, 'wa_lang', 12), str_in($b, 'wa_params', 500),
    ]);
    json_out(['ok' => true]);
}

/** POST /admin/notify/test {event_key, channel, to}: sends one sample (email to the admin, or WhatsApp to a number). */
function h_admin_notify_test(): void
{
    $admin = require_admin();
    $b = body();
    $event = (string)($b['event_key'] ?? '');
    $ch = (string)($b['channel'] ?? '');
    $def = notify_events()[$event] ?? null;
    $tpl = $def ? notify_template($event, $ch) : null;
    if (!$tpl) fail('Unknown template');
    $vars = notify_vars(['name' => $admin['name'], 'city' => 'Jaipur'], array_fill_keys($def[3], 'Sample'))
        + ['astrologer' => 'Acharya Raghav', 'when' => date('d M, h:i A', strtotime('+1 day 18:00')), 'amount' => '501'];
    if ($ch === 'email') {
        $to = trim((string)($b['to'] ?? '')) ?: $admin['email'];
        $ok = send_mail($to, '[Test] ' . notify_render($tpl['subject'], $vars), notify_render($tpl['body'], $vars), notify_email_html(notify_render($tpl['subject'], $vars), notify_render($tpl['body'], $vars), null, null));
        if (!$ok) fail('The email could not be sent. Check the SMTP settings in App Settings → Login methods.', 502);
        json_out(['ok' => true, 'message' => "Test email sent to $to"]);
    }
    if ($ch === 'whatsapp') {
        $to = trim((string)($b['to'] ?? ''));
        if ($to === '') fail('Enter a WhatsApp number for the test');
        $params = array_map(fn($p) => (string)($vars[trim($p)] ?? 'Sample'), array_values(array_filter(explode(',', (string)$tpl['wa_params']), 'trim')));
        $err = whatsapp_send_template($to, (string)$tpl['wa_template'], (string)($tpl['wa_lang'] ?: 'en'), $params);
        if ($err) fail(ltrim($err, '!'), 502);
        json_out(['ok' => true, 'message' => "Test WhatsApp sent to $to"]);
    }
    fail('Test sending is available for email and WhatsApp. Push is tested from the app on a phone.');
}

function campaign_public(array $c): array
{
    $stats = [];
    foreach (q('SELECT channel, status, COUNT(*) n FROM notification_log WHERE campaign_id = ? GROUP BY channel, status', [$c['id']])->fetchAll() as $r) {
        $stats[$r['channel']][$r['status']] = (int)$r['n'];
    }
    return [
        'id' => (int)$c['id'], 'title' => $c['title'], 'category' => $c['category'], 'audience' => $c['audience'],
        'filters' => json_decode((string)$c['filters'], true) ?: (object)[], 'channels' => array_values(array_filter(explode(',', (string)$c['channels']))),
        'subject' => $c['subject'], 'body' => $c['body'], 'image_url' => $c['image_url'], 'link_url' => $c['link_url'] ?? null,
        'wa_template' => $c['wa_template'], 'wa_lang' => $c['wa_lang'], 'wa_params' => $c['wa_params'],
        'schedule_at' => $c['schedule_at'] ? date('Y-m-d\TH:i', strtotime($c['schedule_at'])) : null,
        'status' => $c['status'], 'targeted' => (int)$c['targeted'], 'stats' => (object)$stats,
        'created_at' => iso($c['created_at']), 'sent_at' => iso($c['sent_at']),
    ];
}

function h_admin_notify_campaigns(): void
{
    require_admin();
    $rows = q('SELECT * FROM notification_campaigns ORDER BY id DESC LIMIT 200')->fetchAll();
    json_out(['items' => array_map('campaign_public', $rows), 'signs' => array_map(fn($k, $v) => ['value' => $k, 'label' => $v], array_keys(SIGNS), SIGNS)]);
}

function campaign_input(array $b): array
{
    $title = str_in($b, 'title', 160);
    if (!$title) fail('Give the campaign a name');
    $channels = array_values(array_intersect(NOTIFY_CHANNELS, (array)($b['channels'] ?? [])));
    if (!$channels) fail('Choose at least one channel');
    $body = trim((string)($b['body'] ?? ''));
    if ($body === '' && $channels !== ['whatsapp']) fail('Write the message');
    if (in_array('whatsapp', $channels, true) && !str_in($b, 'wa_template', 120)) fail('Enter the approved WhatsApp template name (WhatsApp only allows approved templates for campaigns)');
    $f = (array)($b['filters'] ?? []);
    $filters = array_filter([
        'city' => str_in($f, 'city', 80), 'language' => str_in($f, 'language', 10), 'sign' => isset(SIGNS[$f['sign'] ?? '']) ? $f['sign'] : null,
        'inactive_days' => (int)($f['inactive_days'] ?? 0) ?: null, 'active_days' => (int)($f['active_days'] ?? 0) ?: null,
        'joined_days' => (int)($f['joined_days'] ?? 0) ?: null, 'min_wallet' => ($f['min_wallet'] ?? '') !== '' ? (float)$f['min_wallet'] : null,
        'has_orders' => !empty($f['has_orders']) ?: null, 'never_consulted' => !empty($f['never_consulted']) ?: null,
    ], fn($v) => $v !== null);
    $schedule = trim((string)($b['schedule_at'] ?? ''));
    return [
        'title' => $title,
        'category' => in_array($b['category'] ?? '', ['promotions', 'announcements', 'occasions'], true) ? $b['category'] : 'promotions',
        'audience' => ($b['audience'] ?? '') === 'astrologers' ? 'astrologers' : 'users',
        'filters' => json_encode($filters), 'channels' => implode(',', $channels),
        'subject' => str_in($b, 'subject', 200), 'body' => mb_substr($body, 0, 5000),
        'image_url' => ($u = str_in($b, 'image_url', 500)) && preg_match('#^https://#', $u) ? $u : null,
        'link_url' => ($l = str_in($b, 'link_url', 500)) && preg_match('#^https?://#', $l) ? $l : null,
        'wa_template' => str_in($b, 'wa_template', 120), 'wa_lang' => str_in($b, 'wa_lang', 12) ?: 'en', 'wa_params' => str_in($b, 'wa_params', 500),
        'schedule_at' => $schedule !== '' && strtotime($schedule) ? date('Y-m-d H:i:00', strtotime($schedule)) : null,
    ];
}

/** POST /admin/notify/campaigns[/id] {…, action: draft|schedule|send} */
function h_admin_notify_save_campaign(?string $id = null): void
{
    $admin = require_admin();
    $b = body();
    $data = campaign_input($b);
    $action = in_array($b['action'] ?? '', ['draft', 'schedule', 'send'], true) ? $b['action'] : 'draft';
    if ($id) {
        $c = q('SELECT * FROM notification_campaigns WHERE id = ?', [(int)$id])->fetch();
        if (!$c) fail('Campaign not found', 404);
        if (!in_array($c['status'], ['draft', 'scheduled'], true)) fail('This campaign was already sent. Duplicate it to send again.');
    }
    if ($action === 'schedule') {
        if (!$data['schedule_at']) fail('Choose the date and time to send');
        if (strtotime($data['schedule_at']) < time() - 60) fail('The scheduled time is in the past');
    }
    $data['status'] = $action === 'schedule' ? 'scheduled' : 'draft';
    $cols = array_keys($data);
    if ($id) {
        q('UPDATE notification_campaigns SET ' . implode(', ', array_map(fn($k) => "$k = ?", $cols)) . ' WHERE id = ?', [...array_values($data), (int)$id]);
        $cid = (int)$id;
    } else {
        $data['created_by'] = $admin['id'];
        $cols = array_keys($data);
        q('INSERT INTO notification_campaigns (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($data));
        $cid = (int)db()->lastInsertId();
    }
    $c = q('SELECT * FROM notification_campaigns WHERE id = ?', [$cid])->fetch();
    if ($action === 'send') {
        campaign_dispatch($c);
        notify_process_after_response();
        $c = q('SELECT * FROM notification_campaigns WHERE id = ?', [$cid])->fetch();
    }
    json_out(campaign_public($c), $id ? 200 : 201);
}

function h_admin_notify_update_campaign(string $id): void
{
    h_admin_notify_save_campaign($id);
}

function h_admin_notify_cancel_campaign(string $id): void
{
    require_admin();
    q("UPDATE notification_campaigns SET status = 'cancelled' WHERE id = ? AND status IN ('draft','scheduled')", [(int)$id]);
    q("UPDATE notification_log SET status = 'skipped', error = 'Campaign cancelled' WHERE campaign_id = ? AND status = 'queued'", [(int)$id]);
    json_out(['ok' => true]);
}

function h_admin_notify_delete_campaign(string $id): void
{
    require_admin();
    q("DELETE FROM notification_campaigns WHERE id = ? AND status IN ('draft','cancelled')", [(int)$id]);
    json_out(['ok' => true]);
}

/** POST /admin/notify/audience {audience, filters, channels}: how many people a campaign would reach, per channel. */
function h_admin_notify_audience(): void
{
    require_admin();
    $b = body();
    $aud = ($b['audience'] ?? '') === 'astrologers' ? 'astrologers' : 'users';
    $input = campaign_input(['title' => 'x', 'channels' => ['inapp'], 'body' => 'x', 'filters' => $b['filters'] ?? []]);
    $rows = campaign_audience($aud, json_decode($input['filters'], true) ?: []);
    $ids = array_map(fn($r) => (int)$r['id'], $rows);
    $type = $aud === 'astrologers' ? 'astrologer' : 'user';
    $reach = ['total' => count($ids), 'email' => 0, 'whatsapp' => 0, 'push' => 0];
    if ($ids) {
        $in = implode(',', $ids);
        $table = $aud === 'astrologers' ? 'astrologers' : 'app_users';
        $reach['email'] = (int)q("SELECT COUNT(*) FROM $table WHERE id IN ($in) AND email LIKE '%@%'")->fetchColumn();
        $reach['whatsapp'] = (int)q("SELECT COUNT(*) FROM $table WHERE id IN ($in) AND phone IS NOT NULL AND phone <> ''")->fetchColumn();
        $reach['push'] = (int)q("SELECT COUNT(DISTINCT owner_id) FROM push_tokens WHERE owner_type = ? AND owner_id IN ($in)", [$type])->fetchColumn();
    }
    json_out($reach);
}

/** GET /admin/notify/reports?days=&channel=&status=&event=&campaign_id=&q=&page= */
function h_admin_notify_reports(): void
{
    require_admin();
    $days = max(1, min(365, (int)($_GET['days'] ?? 7)));
    $where = ['created_at >= DATE_SUB(NOW(), INTERVAL ? DAY)'];
    $args = [$days];
    foreach (['channel', 'status', 'event_key' => 'event'] as $col => $param) {
        if (is_int($col)) $col = $param;
        if (!empty($_GET[$param])) { $where[] = "$col = ?"; $args[] = $_GET[$param]; }
    }
    if (!empty($_GET['campaign_id'])) { $where[] = 'campaign_id = ?'; $args[] = (int)$_GET['campaign_id']; }
    if (($s = trim((string)($_GET['q'] ?? ''))) !== '') { $where[] = '(recipient LIKE ? OR title LIKE ?)'; array_push($args, "%$s%", "%$s%"); }
    $sqlWhere = 'WHERE ' . implode(' AND ', $where);
    $summary = [];
    foreach (q("SELECT channel, status, COUNT(*) n FROM notification_log $sqlWhere GROUP BY channel, status", $args)->fetchAll() as $r) {
        $summary[$r['channel']][$r['status']] = (int)$r['n'];
    }
    $daily = q("SELECT DATE(created_at) d, SUM(status = 'sent') sent, SUM(status = 'failed') failed FROM notification_log $sqlWhere GROUP BY DATE(created_at) ORDER BY d", $args)->fetchAll();
    $errors = q("SELECT error, COUNT(*) n FROM notification_log $sqlWhere AND status IN ('failed','skipped') AND error IS NOT NULL GROUP BY error ORDER BY n DESC LIMIT 8", $args)->fetchAll();
    $limit = 50;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $total = (int)q("SELECT COUNT(*) FROM notification_log $sqlWhere", $args)->fetchColumn();
    $rows = q("SELECT l.*, COALESCE(u.name, a.name) AS person FROM notification_log l
               LEFT JOIN app_users u ON l.owner_type = 'user' AND u.id = l.owner_id LEFT JOIN astrologers a ON l.owner_type = 'astrologer' AND a.id = l.owner_id
               " . str_replace(['created_at', 'channel', 'status', 'event_key', 'campaign_id', 'recipient', 'title'],
                   ['l.created_at', 'l.channel', 'l.status', 'l.event_key', 'l.campaign_id', 'l.recipient', 'l.title'], $sqlWhere)
        . " ORDER BY l.id DESC LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();
    $labels = array_map(fn($e) => $e[0], notify_events());
    json_out([
        'summary' => (object)$summary, 'daily' => $daily, 'errors' => $errors,
        'items' => array_map(fn($r) => [
            'id' => (int)$r['id'], 'event' => $r['event_key'],
            'event_label' => $labels[$r['event_key']] ?? (str_starts_with($r['event_key'], 'campaign_') ? 'Campaign' : $r['event_key']),
            'campaign_id' => $r['campaign_id'] ? (int)$r['campaign_id'] : null, 'channel' => $r['channel'], 'owner_type' => $r['owner_type'],
            'owner_id' => (int)$r['owner_id'], 'person' => $r['person'], 'recipient' => $r['recipient'], 'title' => $r['title'],
            'status' => $r['status'], 'error' => $r['error'], 'attempts' => (int)$r['attempts'],
            'created_at' => iso($r['created_at']), 'sent_at' => iso($r['sent_at']), 'send_after' => iso($r['send_after']),
        ], $rows),
        'total' => $total, 'page' => $page, 'pages' => max(1, (int)ceil($total / $limit)),
        'events' => array_map(fn($k, $e) => ['value' => $k, 'label' => $e[0]], array_keys(notify_events()), notify_events()),
        'queued' => (int)q("SELECT COUNT(*) FROM notification_log WHERE status = 'queued'")->fetchColumn(),
        'cron_last_run' => app_setting('notify_cron_last_run', '') ?: null,
    ]);
}

function h_admin_notify_settings(): void
{
    require_admin();
    $s = all_settings();
    $cronKey = $s['cron_key'] ?? '';
    if ($cronKey === '') set_setting('cron_key', $cronKey = bin2hex(random_bytes(16)));
    $out = [];
    foreach (NOTIFY_SETTING_DEFAULTS as $k => $d) {
        if (in_array($k, NOTIFY_SECRET_KEYS, true)) {
            $out[$k] = '';
            $out[$k . '_set'] = ($s[$k] ?? '') !== '';
        } else {
            $out[$k] = ($s[$k] ?? '') !== '' ? $s[$k] : $d;
        }
    }
    $sa = fcm_service_account();
    $base = notify_base_url();
    json_out($out + [
        'fcm_service_email' => $sa['client_email'] ?? null,
        'cron_url' => $base . '/cron/run?key=' . $cronKey,
        'cron_cli' => 'php ' . realpath(__DIR__ . '/../cron.php'),
        'cron_last_run' => app_setting('notify_cron_last_run', '') ?: null,
        'whatsapp_ready' => notify_whatsapp_ready(), 'email_smtp' => app_setting('smtp_host', '') !== '',
        'whatsapp_webhook_url' => $base . '/webhooks/whatsapp',
        'whatsapp_webhook_token' => ($s['whatsapp_webhook_token'] ?? '') ?: (function () { $t = bin2hex(random_bytes(12)); set_setting('whatsapp_webhook_token', $t); return $t; })(),
    ]);
}

function h_admin_notify_save_settings(): void
{
    require_admin();
    $b = body();
    $writes = [];
    foreach (NOTIFY_SETTING_DEFAULTS as $k => $d) {
        if (!array_key_exists($k, $b)) continue;
        $v = trim((string)$b[$k]);
        if (in_array($k, NOTIFY_SECRET_KEYS, true) && $v === '') continue;
        if (in_array($k, ['notify_quiet_start', 'notify_quiet_end', 'notify_horoscope_time'], true) && $v !== '' && !preg_match('/^\d{2}:\d{2}$/', $v)) fail('Times must look like 07:00');
        if (in_array($k, ['notify_reminder_24h', 'notify_reminder_1h', 'notify_horoscope_on', 'notify_birthday_on'], true)) $v = in_array($v, ['1', 'true', 'on'], true) ? '1' : '0';
        if ($k === 'notify_promo_cap') $v = (string)max(1, min(14, (int)$v));
        if ($k === 'fcm_service_account') {
            $sa = json_decode($v, true);
            if (!is_array($sa) || empty($sa['private_key']) || empty($sa['client_email']) || empty($sa['project_id'])) fail('Paste the whole service account JSON file from Firebase (Project settings → Service accounts → Generate new private key)');
            $writes['fcm_access_token'] = '';
            if (empty($b['fcm_project_id']) && notify_setting('fcm_project_id') === '') $writes['fcm_project_id'] = $sa['project_id'];
        }
        $writes[$k] = mb_substr($v, 0, $k === 'fcm_service_account' ? 10000 : 300);
    }
    if (!empty($b['clear_fcm_service_account'])) $writes += ['fcm_service_account' => '', 'fcm_access_token' => ''];
    foreach ($writes as $k => $v) set_setting($k, $v);
    h_admin_notify_settings();
}

/** POST /admin/notify/run: process the queue and scheduled jobs now (same as cron). */
function h_admin_notify_run(): void
{
    require_admin();
    @set_time_limit(300);
    json_out(['ok' => true] + notify_cron());
}

/** POST /admin/notify/retry {id?}: send failed messages again. */
function h_admin_notify_retry(): void
{
    require_admin();
    $id = (int)(body()['id'] ?? 0);
    $n = q("UPDATE notification_log SET status = 'queued', attempts = 0, send_after = NULL, error = NULL WHERE status = 'failed'" . ($id ? ' AND id = ?' : ' AND created_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)'),
        $id ? [$id] : [])->rowCount();
    notify_process_after_response();
    json_out(['ok' => true, 'requeued' => $n]);
}

/* ---------------- event helpers used by the rest of the API ---------------- */

function notify_order_placed(int $orderId): void
{
    $o = q('SELECT id, user_id, code, total FROM orders WHERE id = ?', [$orderId])->fetch();
    if (!$o) return;
    $items = array_column(q('SELECT name, qty FROM order_items WHERE order_id = ? ORDER BY id', [$orderId])->fetchAll(), null);
    $list = implode(', ', array_map(fn($i) => $i['name'] . ($i['qty'] > 1 ? ' × ' . $i['qty'] : ''), $items));
    notify_event('order_placed', 'user', (int)$o['user_id'], ['code' => $o['code'], 'amount' => number_format((float)$o['total']), 'items' => mb_strimwidth($list, 0, 300, '…')],
        ['dedupe' => 'order:' . $o['id'], 'data' => ['type' => 'order', 'order_id' => (string)$o['id']]]);
    engage_after_order((int)$o['user_id'], (int)$o['id'], (string)$o['code']);
}

/** Push to the other side of a chat; at most one push per conversation every 30 seconds. */
function notify_chat_message(array $me, array $conv, string $text): void
{
    $preview = str_starts_with($text, '[image]') ? '📷 Photo' : (str_starts_with($text, '[video]') ? '🎬 Video' : (str_starts_with($text, '[gift]') ? '🎁 Gift' : mb_strimwidth($text, 0, 120, '…')));
    $slot = intdiv(time(), 30);
    $data = ['data' => ['type' => 'chat', 'conversation_id' => (string)$conv['id']]];
    if ($me['role'] === 'user') {
        notify_event('astro_chat_message', 'astrologer', (int)$conv['astrologer_id'], ['from' => $me['row']['name'] ?: 'A user', 'message' => $preview],
            $data + ['dedupe' => "chat:{$conv['id']}:a:$slot"]);
    } else {
        notify_event('chat_message', 'user', (int)$conv['user_id'], ['from' => $me['row']['name'], 'message' => $preview], $data + ['dedupe' => "chat:{$conv['id']}:u:$slot"]);
    }
}

/** Followers of the astrologer / temple and members of the session's community hear that it went live. */
function notify_live_started(int $sessionId): void
{
    $s = q('SELECT s.*, a.name AS astro_name, t.name AS temple_name FROM live_sessions s LEFT JOIN astrologers a ON a.id = s.astrologer_id
            LEFT JOIN temples t ON t.id = s.temple_id WHERE s.id = ?', [$sessionId])->fetch();
    if (!$s) return;
    $ids = q("SELECT user_id FROM follows WHERE (target_type = 'astrologer' AND target_id = ?) OR (target_type = 'temple' AND target_id = ?)
              UNION SELECT user_id FROM community_members WHERE community_id = ?",
        [(int)$s['astrologer_id'], (int)$s['temple_id'], (int)$s['community_id']])->fetchAll(PDO::FETCH_COLUMN);
    $host = $s['astro_name'] ?: ($s['temple_name'] ?: 'Live darshan');
    foreach (array_unique($ids) as $uid) {
        notify_event('live_started', 'user', (int)$uid, ['astrologer' => $host, 'title' => $s['title']],
            ['dedupe' => "live:$sessionId:$uid", 'data' => ['type' => 'live', 'live_id' => (string)$sessionId]]);
    }
}

/** Admin → Seva → Donations: receipt when the payment is marked verified. */
function hook_donation(array $row, ?array $before): void
{
    if ($row['payment_status'] !== 'paid' || ($before['payment_status'] ?? '') === 'paid') return;
    donation_after_paid((int)$row['id'], false); // receipt number + receipt message
}

/** Admin → Seva → Pooja Bookings: confirmation when the payment is marked verified. */
function hook_pooja_booking(array $row, ?array $before): void
{
    if (!empty($row['user_id']) && $row['status'] === 'completed' && ($before['status'] ?? '') !== 'completed') {
        notify_event('pooja_completed', 'user', (int)$row['user_id'], [
            'pooja' => $row['pooja_name'], 'video' => $row['video_url'] ? 'Watch the recording: ' . $row['video_url'] : 'Prasad and blessings are on their way.',
        ], ['dedupe' => 'pooja_done:' . $row['id'], 'data' => ['type' => 'pooja', 'booking_id' => (string)$row['id']]]);
    }
    if ($row['payment_status'] !== 'paid' || ($before['payment_status'] ?? '') === 'paid' || empty($row['user_id'])) return;
    if ($row['status'] === 'pending') q("UPDATE pooja_bookings SET status = 'confirmed', paid_at = COALESCE(paid_at, NOW()) WHERE id = ?", [$row['id']]);
    notify_event('pooja_confirmed', 'user', (int)$row['user_id'], [
        'pooja' => $row['pooja_name'], 'date' => $row['booking_date'] ? date('d M Y', strtotime($row['booking_date'])) : 'the chosen date', 'amount' => number_format((float)$row['amount']),
    ], ['dedupe' => 'pooja:' . $row['id'], 'data' => ['type' => 'pooja']]);
}
