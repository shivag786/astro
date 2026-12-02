<?php
/**
 * Scheduled notifications: run every 5 minutes from the server's cron, e.g. on Hostinger
 * (hPanel → Advanced → Cron Jobs):   php /home/<user>/public_html/api/cron.php
 * Sends due campaigns, appointment reminders, the daily horoscope, birthday wishes and anything still queued.
 */
if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    exit('Run from the command line, or use /api/cron/run?key=… (see Admin → Notifications → Settings).');
}
$_SERVER['REQUEST_METHOD'] = 'GET';
$_SERVER['REQUEST_URI'] = '/api/cron/run';
$_SERVER['SCRIPT_NAME'] = '/api/index.php';
require __DIR__ . '/index.php';
