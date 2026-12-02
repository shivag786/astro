<?php
/**
 * API configuration.
 * On Hostinger: hPanel > Databases > MySQL Databases -> create a DB + user,
 * then put those values below.
 */
return [
    'db' => [
        'host'    => 'localhost',
        'name'    => 'building_db',
        'user'    => 'root',
        'pass'    => '',
        'charset' => 'utf8mb4',
    ],

    // Show real error messages in API responses. Set to false on the live server.
    'debug' => false,

    // Extra origins allowed to call the API (only needed when the frontend runs on a different domain/port).
    'cors_origins' => ['http://localhost:5173', 'http://127.0.0.1:5173'],

    // Admin login session length.
    'token_ttl_hours' => 72,

    // Max size of a single uploaded image (MB).
    'max_upload_mb' => 8,

    // Video calls for the astrology app (https://console.agora.io -> Project -> App ID / App Certificate).
    // Leave app_certificate empty if the project uses "App ID only" (testing) mode.
    // OPTIONAL: Google Cloud Translation API key (https://console.cloud.google.com -> Cloud Translation API).
    // When set, missing app texts and admin content (temples, poojas, horoscope...) are auto-translated
    // into the user's language and cached. Leave empty to use only the translations entered in admin.
    'google_translate_key' => '',

    // OTP SMS: an HTTP GET URL of your SMS provider with {phone} and {otp} placeholders
    // (e.g. MSG91 / 2Factor / Fast2SMS). Leave empty to show the OTP in the app (testing only).
    'sms' => ['url' => ''],

    // Razorpay keys - used when Admin > App Settings > Payment gateway is "razorpay".
    'razorpay' => ['key_id' => '', 'key_secret' => ''],

    'agora' => [
        'app_id'          => '9a105f2b988f4345b05162fe6667f1ce',
        'app_certificate' => '972e30c05d4f41f898d7a79c802f1803',
    ],
];
