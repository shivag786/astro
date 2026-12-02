<?php
declare(strict_types=1);

require __DIR__ . '/lib/bootstrap.php';
require __DIR__ . '/lib/admin.php';
require __DIR__ . '/lib/app.php';
require __DIR__ . '/lib/i18n.php';
require __DIR__ . '/lib/resources.php';
require __DIR__ . '/lib/dharm.php';
require __DIR__ . '/lib/astrovani.php';
require __DIR__ . '/lib/astrovani_admin.php';
require __DIR__ . '/lib/kundli.php';
require __DIR__ . '/lib/horoscope.php';
require __DIR__ . '/lib/login.php';
require __DIR__ . '/lib/account.php';
require __DIR__ . '/lib/admins.php';
require __DIR__ . '/lib/notify.php';
require __DIR__ . '/lib/profiles.php';
require __DIR__ . '/lib/analytics.php';
require __DIR__ . '/lib/engage.php';
require __DIR__ . '/lib/festivals.php';
require __DIR__ . '/lib/social.php';
require __DIR__ . '/lib/seva.php';
require __DIR__ . '/lib/premium.php';
require __DIR__ . '/lib/cms.php';

send_cors();
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// Resolve the path relative to this folder, so the API works at /api or /any/sub/folder/api.
$uri = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
$base = rtrim(str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'])), '/');
if ($base !== '' && strpos($uri, $base) === 0) $uri = substr($uri, strlen($base));
$uri = preg_replace('#^/index\.php#', '', $uri);
$path = '/' . trim(rawurldecode($uri), '/');

// Smaller responses on mobile data: gzip when the client accepts it (the apps do automatically).
if (PHP_SAPI !== 'cli' && extension_loaded('zlib') && !ini_get('zlib.output_compression') && str_contains($_SERVER['HTTP_ACCEPT_ENCODING'] ?? '', 'gzip')) ob_start('ob_gzhandler');
$method = $_SERVER['REQUEST_METHOD'];

$routes = [
    // admin panel
    ['GET',    '/settings',                  'h_settings'],
    ['POST',   '/admin/login',               'h_login'],
    ['POST',   '/admin/logout',              'h_logout'],
    ['GET',    '/admin/me',                  'h_me'],
    ['POST',   '/admin/account',             'h_account'],
    ['POST',   '/admin/settings',            'h_save_settings'],
    ['GET',    '/admin/admins',              'h_admin_admins'],
    ['POST',   '/admin/admins',              'h_admin_save_admin'],
    ['POST',   '/admin/admins/(\d+)',        'h_admin_update_admin'],
    ['DELETE', '/admin/admins/(\d+)',        'h_admin_delete_admin'],
    ['GET',    '/admin/chats',               'h_admin_chats'],
    ['GET',    '/admin/chats/(\d+)',         'h_admin_chat'],
    ['GET',    '/admin/notify/templates',    'h_admin_notify_templates'],
    ['POST',   '/admin/notify/templates',    'h_admin_notify_save_template'],
    ['POST',   '/admin/notify/test',         'h_admin_notify_test'],
    ['GET',    '/admin/notify/campaigns',    'h_admin_notify_campaigns'],
    ['POST',   '/admin/notify/campaigns',    'h_admin_notify_save_campaign'],
    ['POST',   '/admin/notify/campaigns/(\d+)', 'h_admin_notify_update_campaign'],
    ['POST',   '/admin/notify/campaigns/(\d+)/cancel', 'h_admin_notify_cancel_campaign'],
    ['DELETE', '/admin/notify/campaigns/(\d+)', 'h_admin_notify_delete_campaign'],
    ['POST',   '/admin/notify/audience',     'h_admin_notify_audience'],
    ['GET',    '/admin/notify/reports',      'h_admin_notify_reports'],
    ['GET',    '/admin/notify/settings',     'h_admin_notify_settings'],
    ['POST',   '/admin/notify/settings',     'h_admin_notify_save_settings'],
    ['POST',   '/admin/notify/run',          'h_admin_notify_run'],
    ['POST',   '/admin/notify/retry',        'h_admin_notify_retry'],
    ['GET',    '/cron/run',                  'h_cron_run'],
    ['GET',    '/n/o/(\d+)',                 'h_track_open'],
    ['GET',    '/n/c/(\d+)',                 'h_track_click'],
    ['GET',    '/webhooks/whatsapp',         'h_whatsapp_webhook'],
    ['POST',   '/webhooks/whatsapp',         'h_whatsapp_webhook'],
    ['GET',    '/admin/analytics/overview',  'h_admin_an_overview'],
    ['GET',    '/admin/analytics/engagement', 'h_admin_an_engagement'],
    ['GET',    '/admin/analytics/consultations', 'h_admin_an_consultations'],
    ['GET',    '/admin/analytics/revenue',   'h_admin_an_revenue'],
    ['GET',    '/admin/analytics/notifications', 'h_admin_an_notifications'],
    ['GET',    '/admin/analytics/funnels',   'h_admin_an_funnels'],
    ['GET',    '/admin/engage/overview',     'h_admin_engage_overview'],
    ['GET',    '/admin/engage/feedback',     'h_admin_feedback'],
    ['POST',   '/admin/engage/feedback/(\d+)', 'h_admin_feedback_update'],
    ['GET',    '/admin/engage/surveys',      'h_admin_survey_results'],
    ['GET',    '/admin/engage/settings',     'h_admin_engage_settings'],
    ['POST',   '/admin/engage/settings',     'h_admin_engage_save_settings'],
    ['POST',   '/admin/engage/festivals/generate', 'h_admin_generate_festivals'],
    ['GET',    '/unsubscribe',               'h_unsubscribe'],
    ['POST',   '/unsubscribe',               'h_unsubscribe'],

    // ---------- Astrology mobile app ----------
    ['GET',    '/app/config',                'h_app_config'],
    ['POST',   '/app/register',              'h_app_register'],
    ['POST',   '/app/login',                 'h_app_login'],
    ['POST',   '/app/logout',                'h_app_logout'],
    ['GET',    '/app/me',                    'h_app_me'],
    ['POST',   '/app/me',                    'h_app_update_me'],
    ['POST',   '/app/password',              'h_app_password'],
    ['POST',   '/app/google',                'h_google_login'],
    ['POST',   '/app/email/register',        'h_email_register'],
    ['POST',   '/app/email/send-code',       'h_email_send_code'],
    ['POST',   '/app/email/verify',          'h_email_verify'],
    ['POST',   '/app/password/reset',        'h_password_reset'],
    ['POST',   '/app/push/register',         'h_push_register'],
    ['POST',   '/app/push/unregister',       'h_push_unregister'],
    ['POST',   '/app/push/opened',           'h_push_opened'],
    ['GET',    '/app/notification-prefs',    'h_notify_prefs'],
    ['POST',   '/app/notification-prefs',    'h_notify_save_prefs'],
    ['GET',    '/app/sessions',              'h_sessions'],
    ['POST',   '/app/sessions/revoke-others', 'h_session_revoke_others'],
    ['POST',   '/app/sessions/(\d+)/revoke', 'h_session_revoke'],
    ['GET',    '/app/astrologers',           'h_app_astrologers'],
    ['GET',    '/app/astrologers/(\d+)',     'h_app_astrologer'],
    ['GET',    '/app/conversations',         'h_app_conversations'],
    ['POST',   '/app/conversations',         'h_app_open_conversation'],
    ['GET',    '/app/conversations/(\d+)/messages', 'h_app_messages'],
    ['POST',   '/app/conversations/(\d+)/messages', 'h_app_send_message'],
    ['POST',   '/app/conversations/(\d+)/image',    'h_app_send_image'],
    ['POST',   '/app/conversations/(\d+)/typing',   'h_app_typing'],
    ['POST',   '/app/conversations/(\d+)/end',      'h_app_end_chat'],
    ['POST',   '/app/conversations/(\d+)/gift',     'h_app_chat_gift'],
    ['POST',   '/app/conversations/(\d+)/video',    'h_app_send_video'],
    ['POST',   '/app/calls',                 'h_app_start_call'],
    ['GET',    '/app/calls/(\d+)',           'h_app_call'],
    ['POST',   '/app/calls/(\d+)/accept',    'h_app_accept_call'],
    ['POST',   '/app/calls/(\d+)/reject',    'h_app_reject_call'],
    ['POST',   '/app/calls/(\d+)/end',       'h_app_end_call'],
    ['GET',    '/app/astro/poll',            'h_app_astro_poll'],
    ['POST',   '/app/astro/status',          'h_app_astro_status'],
    ['GET',    '/app/user/poll',             'h_app_user_poll'],
    ['GET',    '/app/consultations',         'h_app_consultations'],
    ['POST',   '/app/consultations/(\d+)/review', 'h_app_review'],
    ['GET',    '/app/packages',              'h_app_packages'],

    // ---------- DharmSetu (user app) ----------
    ['GET',    '/app/dharm/config',          'h_dharm_config'],
    ['GET',    '/app/i18n',                  'h_app_i18n'],
    ['GET',    '/app/home',                  'h_dharm_home'],
    ['GET',    '/app/temples',               'h_dharm_temples'],
    ['GET',    '/app/temples/(\d+)',         'h_dharm_temple'],
    ['POST',   '/app/follow',                'h_dharm_follow'],
    ['GET',    '/app/astrologers/(\d+)/followers', 'h_dharm_astro_followers'],
    ['GET',    '/app/poojas',                'h_dharm_poojas'],
    ['GET',    '/app/bookings',              'h_dharm_bookings'],
    ['POST',   '/app/bookings',              'h_seva_book'],
    ['GET',    '/app/bookings/(\d+)',        'h_seva_booking'],
    ['POST',   '/app/bookings/(\d+)/pay',    'h_seva_booking_pay'],
    ['POST',   '/app/bookings/(\d+)/cancel', 'h_seva_booking_cancel'],
    ['POST',   '/app/bookings/(\d+)/payment', 'h_dharm_booking_payment'],
    ['GET',    '/app/donations',             'h_seva_donations'],
    ['POST',   '/app/donations',             'h_seva_donate'],
    ['GET',    '/app/donations/(\d+)',       'h_seva_donation'],
    ['POST',   '/app/donations/(\d+)/pay',   'h_seva_donation_pay'],
    ['GET',    '/app/seva',                  'h_app_seva'],
    ['GET',    '/app/seva/feed',             'h_app_seva_feed'],
    ['GET',    '/receipts/donation/([A-Z0-9-]+)', 'h_receipt_donation'],
    ['GET',    '/app/premium',               'h_app_premium'],
    ['POST',   '/app/consent',               'h_app_consent'],
    ['GET',    '/app/pages',                 'h_app_pages'],
    ['GET',    '/app/faqs',                  'h_app_faqs'],
    ['POST',   '/app/premium/subscribe',     'h_app_premium_subscribe'],
    ['POST',   '/app/premium/auto-renew',    'h_app_premium_auto_renew'],
    ['POST',   '/app/donations/(\d+)/payment', 'h_dharm_donation_payment'],
    ['GET',    '/app/media',                 'h_dharm_media'],
    ['POST',   '/app/media/(\d+)/play',      'h_dharm_media_play'],
    ['GET',    '/app/horoscope',             'h_dharm_horoscope'],
    ['GET',    '/app/communities',           'h_dharm_communities'],
    ['GET',    '/app/communities/(\d+)',     'h_dharm_community'],
    ['POST',   '/app/communities/(\d+)/join', 'h_dharm_join'],
    ['GET',    '/app/live',                  'h_dharm_live_list'],
    ['GET',    '/app/live/(\d+)',            'h_dharm_live'],
    ['GET',    '/app/live/(\d+)/comments',   'h_dharm_live_comments'],
    ['POST',   '/app/live/(\d+)/comments',   'h_dharm_live_comment'],
    ['POST',   '/app/live/(\d+)/react',      'h_app_live_react'],
    ['POST',   '/app/live/(\d+)/gift',       'h_app_live_gift'],
    ['POST',   '/app/live/(\d+)/moderate',   'h_app_live_moderate'],
    ['GET',    '/app/gifts',                 'h_app_gifts'],
    ['GET',    '/app/feed',                  'h_app_feed'],
    ['GET',    '/app/feed/communities',      'h_app_feed_communities'],
    ['POST',   '/app/posts',                 'h_app_create_post'],
    ['POST',   '/app/posts/(\d+)/like',      'h_app_like_post'],
    ['POST',   '/app/posts/(\d+)/share',     'h_app_share_post'],
    ['POST',   '/app/posts/(\d+)/delete',    'h_app_delete_post'],
    ['POST',   '/app/posts/(\d+)/pin',       'h_app_pin_post'],
    ['GET',    '/app/posts/(\d+)/comments',  'h_app_post_comments'],
    ['POST',   '/app/posts/(\d+)/comments',  'h_app_add_comment'],
    ['POST',   '/app/comments/(\d+)/delete', 'h_app_delete_comment'],
    ['GET',    '/app/blocks',                'h_app_blocks'],
    ['POST',   '/app/blocks',                'h_app_block'],
    ['POST',   '/app/blocks/remove',         'h_app_unblock'],

    // ---------- DharmSetu (pandit app) ----------
    ['GET',    '/app/pandit/summary',        'h_pandit_summary'],
    ['GET',    '/app/pandit/bookings',       'h_pandit_bookings'],
    ['POST',   '/app/pandit/bookings/(\d+)', 'h_pandit_update_booking'],
    ['GET',    '/app/pandit/followers',      'h_pandit_followers'],
    ['GET',    '/app/pandit/communities',    'h_pandit_communities'],
    ['POST',   '/app/pandit/posts',          'h_pandit_post'],
    ['POST',   '/app/pandit/live',           'h_pandit_live_start'],
    ['POST',   '/app/pandit/live/(\d+)/end', 'h_pandit_live_end'],

    // ---------- Astrovani (user app) ----------
    ['POST',   '/app/otp/send',              'h_otp_send'],
    ['POST',   '/app/otp/verify',            'h_otp_verify'],
    ['POST',   '/app/onboard',               'h_app_onboard'],
    ['POST',   '/app/avatar',                'h_app_avatar'],
    ['POST',   '/app/account/delete',        'h_delete_my_account'],
    ['GET',    '/app/astro-home',            'h_astro_home'],
    ['GET',    '/app/wallet',                'h_wallet'],
    ['GET',    '/app/wallet/transactions',   'h_wallet_transactions'],
    ['GET',    '/app/wallet/transactions/(\d+)', 'h_wallet_transaction'],
    ['GET',    '/app/recharge',              'h_recharge_options'],
    ['POST',   '/app/recharge',              'h_recharge'],
    ['GET',    '/app/payments/(\d+)',        'h_payment'],
    ['POST',   '/app/payments/(\d+)/utr',    'h_payment_utr'],
    ['GET',    '/app/offers',                'h_offers'],
    ['GET',    '/app/astrologers/(\d+)/slots', 'h_astro_slots'],
    ['GET',    '/app/appointments',          'h_appointments'],
    ['POST',   '/app/appointments',          'h_book_appointment'],
    ['GET',    '/app/appointments/(\d+)',    'h_appointment'],
    ['POST',   '/app/appointments/(\d+)/reschedule', 'h_reschedule_appointment'],
    ['POST',   '/app/appointments/(\d+)/cancel', 'h_cancel_appointment'],
    ['GET',    '/app/places',                'h_places'],
    ['GET',    '/app/horoscope/(\w+)',       'h_horoscope_detail'],
    ['GET',    '/app/kundli',                'h_kundlis'],
    ['POST',   '/app/kundli',                'h_kundli_create'],
    ['GET',    '/app/kundli/(\d+)',          'h_kundli'],
    ['POST',   '/app/kundli/(\d+)/delete',   'h_kundli_delete'],
    ['POST',   '/app/kundli/(\d+)',          'h_kundli_update'],
    ['GET',    '/app/recommendations',       'h_app_recommendations'],
    ['GET',    '/app/today',                 'h_app_today'],
    ['GET',    '/app/panchang',              'h_app_panchang'],
    ['GET',    '/app/calendar',              'h_app_calendar'],
    ['POST',   '/app/vrats',                 'h_app_vrats'],
    ['POST',   '/app/checkin',               'h_app_checkin'],
    ['GET',    '/app/rewards',               'h_app_rewards'],
    ['POST',   '/app/rewards/redeem',        'h_app_redeem_coins'],
    ['POST',   '/app/promo',                 'h_app_promo'],
    ['POST',   '/app/referral/apply',        'h_app_referral_apply'],
    ['GET',    '/app/interests',             'h_app_interests'],
    ['POST',   '/app/interests',             'h_app_interests'],
    ['POST',   '/app/feedback',              'h_app_feedback'],
    ['GET',    '/app/surveys',               'h_app_surveys'],
    ['POST',   '/app/surveys/(\d+)',         'h_app_survey_answer'],
    ['GET',    '/app/announcements',         'h_app_announcements'],
    ['POST',   '/app/announcements/(\d+)/dismiss', 'h_app_dismiss_announcement'],
    ['POST',   '/app/report',                'h_app_report'],
    ['GET',    '/app/report/reasons',        'h_app_report_reasons'],
    ['GET',    '/app/store',                 'h_store_home'],
    ['GET',    '/app/store/categories',      'h_store_categories'],
    ['GET',    '/app/store/filters',         'h_product_filters'],
    ['GET',    '/app/store/suggest',         'h_search_suggest'],
    ['GET',    '/app/products',              'h_products'],
    ['GET',    '/app/products/(\d+)',        'h_product'],
    ['GET',    '/app/cart',                  'h_cart'],
    ['POST',   '/app/cart',                  'h_cart_set'],
    ['POST',   '/app/cart/coupon',           'h_cart_coupon'],
    ['GET',    '/app/coupons',               'h_coupons'],
    ['GET',    '/app/wishlist',              'h_wishlist'],
    ['POST',   '/app/wishlist',              'h_wishlist_toggle'],
    ['POST',   '/app/wishlist/to-cart',      'h_wishlist_to_cart'],
    ['GET',    '/app/addresses',             'h_addresses'],
    ['POST',   '/app/addresses',             'h_address_save'],
    ['POST',   '/app/addresses/(\d+)/delete', 'h_address_delete'],
    ['GET',    '/app/orders',                'h_orders'],
    ['POST',   '/app/orders',                'h_create_order'],
    ['GET',    '/app/orders/(\d+)',          'h_order'],
    ['POST',   '/app/orders/(\d+)/cancel',   'h_cancel_order'],
    ['POST',   '/app/orders/(\d+)/reorder',  'h_reorder'],
    ['GET',    '/app/refunds',               'h_refunds'],
    ['GET',    '/app/refunds/(\d+)',         'h_refund'],
    ['GET',    '/app/notifications',         'h_notifications'],
    ['POST',   '/app/notifications/read',    'h_notifications_read'],
    ['GET',    '/app/support',               'h_support_list'],
    ['POST',   '/app/support',               'h_support_create'],
    ['GET',    '/app/pages/(\w+)',           'h_page'],

    // ---------- Astrovani (pandit app) ----------
    ['POST',   '/app/pandit/register',       'h_pandit_register'],
    ['POST',   '/app/pandit/documents',      'h_pandit_documents'],
    ['GET',    '/app/pandit/verification',   'h_pandit_verification'],
    ['GET',    '/app/pandit/earnings',       'h_pandit_earnings'],
    ['GET',    '/app/pandit/withdrawals',    'h_pandit_withdrawals'],
    ['POST',   '/app/pandit/withdrawals',    'h_pandit_withdraw'],
    ['POST',   '/app/pandit/bank',           'h_pandit_bank'],
    ['GET',    '/app/pandit/availability',   'h_pandit_availability'],
    ['POST',   '/app/pandit/availability',   'h_pandit_save_availability'],
    ['POST',   '/app/pandit/profile',        'h_pandit_profile'],
    ['GET',    '/app/pandit/reviews',        'h_pandit_reviews'],
    ['GET',    '/app/pandit/requests',       'h_pandit_requests'],
    ['GET',    '/app/pandit/appointments',   'h_pandit_appointments'],
    ['POST',   '/app/pandit/appointments/(\d+)', 'h_pandit_update_appointment'],

    // ---------- Astrology admin ----------
    ['GET',    '/admin/astrologers',         'h_admin_astrologers'],
    ['POST',   '/admin/astrologers',         'h_admin_save_astrologer'],
    ['POST',   '/admin/astrologers/(\d+)',   'h_admin_update_astrologer'],
    ['POST',   '/admin/astrologers/(\d+)/toggle', 'h_admin_toggle_astrologer'],
    ['DELETE', '/admin/astrologers/(\d+)',   'h_admin_delete_astrologer'],
    ['GET',    '/admin/app-users',           'h_admin_users_list'],
    ['GET',    '/admin/app-users/(\d+)',     'h_admin_user_detail'],
    ['GET',    '/admin/app-users/(\d+)/timeline', 'h_admin_user_timeline'],
    ['GET',    '/admin/app-users/(\d+)/bookings', 'h_admin_user_bookings'],
    ['GET',    '/admin/app-users/(\d+)/wallet', 'h_admin_user_wallet'],
    ['POST',   '/admin/app-users/(\d+)/block', 'h_admin_block_user'],
    ['POST',   '/admin/app-users/(\d+)/message', 'h_admin_message_user'],
    ['POST',   '/admin/astrologers/(\d+)/block', 'h_admin_block_astrologer'],
    ['GET',    '/admin/community/settings',  'h_admin_community_settings'],
    ['POST',   '/admin/community/settings',  'h_admin_community_save_settings'],
    ['POST',   '/admin/community/posts/(\d+)', 'h_admin_community_post_status'],
    ['GET',    '/admin/security',            'h_admin_security'],
    ['POST',   '/admin/security/settings',   'h_admin_security_save'],
    ['POST',   '/admin/security/sessions/(\d+)/revoke', 'h_admin_security_revoke'],
    ['POST',   '/admin/security/logout-others', 'h_admin_security_logout_others'],
    ['GET',    '/admin/audit',               'h_admin_audit'],
    ['GET',    '/admin/cms',                 'h_admin_cms'],
    ['POST',   '/admin/cms',                 'h_admin_cms_save'],
    ['GET',    '/admin/dashboard/attention', 'h_admin_attention'],
    ['GET',    '/admin/reports',             'h_admin_reports'],
    ['POST',   '/admin/reports/(\d+)',       'h_admin_update_report'],
    ['POST',   '/admin/app-users/(\d+)',     'h_admin_update_app_user'],
    ['DELETE', '/admin/app-users/(\d+)',     'h_admin_delete_app_user'],
    ['POST',   '/admin/app-users/(\d+)/package', 'h_admin_give_package'],
    ['GET',    '/admin/consultations',       'h_admin_consultations'],
    ['GET',    '/admin/conversations/(\d+)/messages', 'h_admin_conversation_messages'],
    ['GET',    '/admin/packages',            'h_admin_packages'],
    ['POST',   '/admin/packages',            'h_admin_save_package'],
    ['POST',   '/admin/packages/(\d+)',      'h_admin_update_package'],
    ['DELETE', '/admin/packages/(\d+)',      'h_admin_delete_package'],
    ['GET',    '/admin/app-settings',        'h_admin_app_settings'],
    ['POST',   '/admin/app-settings',        'h_admin_save_app_settings'],

    // ---------- DharmSetu admin (generic content engine) ----------
    ['GET',    '/admin/resources',           'h_admin_resources'],
    ['GET',    '/admin/res/(\w+)',           'h_admin_res_list'],
    ['POST',   '/admin/res/(\w+)',           'h_admin_res_save'],
    ['POST',   '/admin/res/(\w+)/(\d+)',     'h_admin_res_update'],
    ['POST',   '/admin/res/(\w+)/(\d+)/toggle', 'h_admin_res_toggle'],
    ['DELETE', '/admin/res/(\w+)/(\d+)',     'h_admin_res_delete'],
    ['GET',    '/admin/dharm-settings',      'h_admin_dharm_settings'],
    ['GET',    '/admin/dashboard',           'h_admin_dashboard'],
    ['POST',   '/admin/astrologers/(\d+)/approval', 'h_admin_astro_approval'],
    ['GET',    '/admin/astrologers/(\d+)/docs', 'h_admin_astro_docs'],
    ['GET',    '/admin/astrologers/(\d+)/docs/(\w+)', 'h_admin_astro_doc'],
    ['POST',   '/admin/app-users/(\d+)/wallet', 'h_admin_wallet_adjust'],
    ['POST',   '/admin/dharm-settings',      'h_admin_save_dharm_settings'],
];

try {
    track_feature_request($method, $path); // analytics: feature engagement
    audit_admin_request($method, $path);   // admin audit log
    $pathMatched = false;
    foreach ($routes as [$m, $pattern, $handler]) {
        if (!preg_match('#^' . $pattern . '$#', $path, $params)) continue;
        $pathMatched = true;
        if ($m !== $method) continue;
        // Sub admins only reach the modules the super admin gave them.
        if (str_starts_with($path, '/admin/') && ($module = admin_route_module($path)) !== null) require_admin_module($module);
        array_shift($params);
        $handler(...$params);
        exit;
    }
    fail($pathMatched ? 'Method not allowed' : 'Not found', $pathMatched ? 405 : 404);
} catch (HttpError $e) {
    json_out(['error' => $e->getMessage()], $e->status);
} catch (PDOException $e) {
    error_log((string)$e);
    json_out(['error' => cfg('debug') ? 'Database error: ' . $e->getMessage() : 'Database error, please try again later'], 500);
} catch (Throwable $e) {
    error_log((string)$e);
    json_out(['error' => cfg('debug') ? $e->getMessage() . ' @ ' . basename($e->getFile()) . ':' . $e->getLine() : 'Server error'], 500);
}
