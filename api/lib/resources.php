<?php
declare(strict_types=1);

/*
 * Generic, schema-driven admin CRUD.
 * Every DharmSetu content type is described once here; the admin panel builds
 * its list / filters / forms from this schema (GET /admin/resources).
 *
 * Field types: text, textarea, number, select, bool, date, image, audio, ref, readonly
 */

const SIGNS = [
    'aries' => 'Aries (Mesh)', 'taurus' => 'Taurus (Vrishabh)', 'gemini' => 'Gemini (Mithun)', 'cancer' => 'Cancer (Kark)',
    'leo' => 'Leo (Singh)', 'virgo' => 'Virgo (Kanya)', 'libra' => 'Libra (Tula)', 'scorpio' => 'Scorpio (Vrishchik)',
    'sagittarius' => 'Sagittarius (Dhanu)', 'capricorn' => 'Capricorn (Makar)', 'aquarius' => 'Aquarius (Kumbh)', 'pisces' => 'Pisces (Meen)',
];

function resources(): array
{
    return astrovani_resources() + social_resources() + seva_resources() + premium_resources() + cms_resources() + [
        'temples' => [
            'label' => 'Temples', 'singular' => 'Temple', 'icon' => 'landmark', 'group' => 'Content',
            'table' => 'temples', 'order' => 'sort_order ASC, id DESC', 'search' => ['name', 'city', 'deity'],
            'list' => ['image', 'name', 'city', 'followers_count', 'is_live', 'is_featured', 'is_active'],
            'toggles' => ['is_live', 'is_featured', 'is_active'], 'filters' => [],
            'children' => [['resource' => 'temple_schedule', 'label' => 'Aarti timings']],
            'fields' => [
                ['name' => 'name', 'label' => 'Temple name', 'type' => 'text', 'required' => true],
                ['name' => 'deity', 'label' => 'Main deity', 'type' => 'text'],
                ['name' => 'image', 'label' => 'Main photo', 'type' => 'image'],
                ['name' => 'image2', 'label' => 'Photo 2', 'type' => 'image'],
                ['name' => 'image3', 'label' => 'Photo 3', 'type' => 'image'],
                ['name' => 'image4', 'label' => 'Photo 4', 'type' => 'image'],
                ['name' => 'city', 'label' => 'City', 'type' => 'text'],
                ['name' => 'state', 'label' => 'State', 'type' => 'text'],
                ['name' => 'address', 'label' => 'Address', 'type' => 'text'],
                ['name' => 'open_time', 'label' => 'Opens at', 'type' => 'text', 'placeholder' => '05:00 AM'],
                ['name' => 'close_time', 'label' => 'Closes at', 'type' => 'text', 'placeholder' => '11:00 PM'],
                ['name' => 'timings_note', 'label' => 'Timings note', 'type' => 'text', 'placeholder' => 'Closed 1:00–4:00 PM for bhog'],
                ['name' => 'phone', 'label' => 'Temple phone', 'type' => 'text'],
                ['name' => 'facilities', 'label' => 'Facilities (comma separated)', 'type' => 'text', 'placeholder' => 'Parking, Prasad counter, Wheelchair access, Shoe stand, Drinking water'],
                ['name' => 'description', 'label' => 'About the temple', 'type' => 'textarea'],
                ['name' => 'live_url', 'label' => 'Live darshan YouTube link', 'type' => 'text', 'help' => 'Paste the YouTube live (or video) link. Turn "Live now" on to show it in the app.'],
                ['name' => 'is_live', 'label' => 'Live now', 'type' => 'bool'],
                ['name' => 'map_url', 'label' => 'Google Maps link', 'type' => 'text'],
                ['name' => 'lat', 'label' => 'Latitude (for directions)', 'type' => 'number'],
                ['name' => 'lon', 'label' => 'Longitude (for directions)', 'type' => 'number'],
                ['name' => 'accepts_donation', 'label' => 'Accept donations', 'type' => 'bool', 'default' => 1],
                ['name' => 'rating', 'label' => 'Rating (0-5)', 'type' => 'number'],
                ['name' => 'rating_count', 'label' => 'Rating count', 'type' => 'number'],
                ['name' => 'followers_count', 'label' => 'Followers', 'type' => 'readonly'],
                ['name' => 'is_featured', 'label' => 'Featured on home', 'type' => 'bool'],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Display order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'temple_schedule' => [
            'label' => 'Aarti Timings', 'singular' => 'Aarti / Pooja timing', 'icon' => 'clock', 'group' => 'Content',
            'table' => 'temple_schedule', 'order' => 'temple_id, sort_order, id', 'search' => ['name'],
            'list' => ['temple_id', 'name', 'time_label', 'sort_order'], 'toggles' => [], 'filters' => ['temple_id'],
            'fields' => [
                ['name' => 'temple_id', 'label' => 'Temple', 'type' => 'ref', 'ref' => 'temples', 'required' => true],
                ['name' => 'name', 'label' => 'Name', 'type' => 'text', 'required' => true, 'placeholder' => 'Mangala Aarti'],
                ['name' => 'time_label', 'label' => 'Time', 'type' => 'text', 'required' => true, 'placeholder' => '6:00 AM'],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'banners' => [
            'label' => 'Home Banners', 'singular' => 'Banner', 'icon' => 'image', 'group' => 'Content',
            'table' => 'banners', 'order' => 'sort_order, id DESC', 'search' => ['title'],
            'list' => ['image', 'title', 'link_type', 'is_active'], 'toggles' => ['is_active'], 'filters' => [],
            'fields' => [
                ['name' => 'title', 'label' => 'Title', 'type' => 'text', 'required' => true],
                ['name' => 'subtitle', 'label' => 'Subtitle', 'type' => 'text'],
                ['name' => 'image', 'label' => 'Image (landscape)', 'type' => 'image'],
                ['name' => 'button_text', 'label' => 'Button text', 'type' => 'text', 'placeholder' => 'View Now'],
                ['name' => 'link_type', 'label' => 'On tap open', 'type' => 'select', 'default' => 'none', 'options' => [
                    'none' => 'Nothing', 'temple' => 'A temple (ID below)', 'pooja' => 'E-pooja list', 'donation' => 'Donation page', 'live' => 'Live darshan list',
                    'astrologer' => 'An astrologer (ID below)', 'astrologers' => 'Astrologers list', 'store' => 'Astro store', 'product' => 'A product (ID below)',
                    'premium' => 'Premium membership', 'horoscope' => 'Horoscope', 'kundli' => 'Free kundli', 'community' => 'Community', 'mantra' => 'Mantra & bhajan',
                    'offers' => 'Wallet offers', 'url' => 'Website link']],
                ['name' => 'link_id', 'label' => 'ID of the temple / astrologer / product (if chosen above)', 'type' => 'number'],
                ['name' => 'link_url', 'label' => 'Website link (if selected above)', 'type' => 'text'],
                ['name' => 'is_active', 'label' => 'Active', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'astro_videos' => [
            'label' => 'Live Videos', 'singular' => 'Live video', 'icon' => 'radio', 'group' => 'Content',
            'table' => 'astro_videos', 'order' => 'sort_order, id DESC', 'search' => ['title'],
            'list' => ['photo', 'title', 'astrologer_id', 'is_active', 'sort_order'], 'toggles' => ['is_active'], 'filters' => ['astrologer_id'],
            'fields' => [
                ['name' => 'title', 'label' => 'Title', 'type' => 'text', 'required' => true, 'placeholder' => 'Love remedies for 2027'],
                ['name' => 'astrologer_id', 'label' => 'Astrologer', 'type' => 'ref', 'ref' => 'astrologers',
                    'help' => 'Shown on the card; users can chat or call this astrologer from the video.'],
                ['name' => 'photo', 'label' => 'Cover photo (portrait, face close-up)', 'type' => 'image',
                    'help' => 'Shown big on Home → Live Astrologers. Leave empty to use the astrologer\'s photo.'],
                ['name' => 'youtube_url', 'label' => 'YouTube video / Shorts link', 'type' => 'text', 'required' => true,
                    'placeholder' => 'https://youtube.com/shorts/…'],
                ['name' => 'is_active', 'label' => 'Show in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'poojas' => [
            'label' => 'E-Pooja', 'singular' => 'Pooja', 'icon' => 'flame', 'group' => 'Content',
            'table' => 'poojas', 'order' => 'sort_order, id DESC', 'search' => ['name'],
            'list' => ['image', 'name', 'category', 'temple_id', 'price', 'is_active'], 'toggles' => ['is_active'], 'filters' => ['category', 'temple_id'],
            'fields' => [
                ['name' => 'name', 'label' => 'Pooja name', 'type' => 'text', 'required' => true],
                ['name' => 'category', 'label' => 'Category', 'type' => 'select', 'default' => 'special', 'options' => ['special' => 'Special', 'festival' => 'Festival', 'daily' => 'Daily']],
                ['name' => 'image', 'label' => 'Image', 'type' => 'image'],
                ['name' => 'temple_id', 'label' => 'Temple', 'type' => 'ref', 'ref' => 'temples'],
                ['name' => 'astrologer_id', 'label' => 'Performed by (Pandit)', 'type' => 'ref', 'ref' => 'astrologers'],
                ['name' => 'price', 'label' => 'Price (₹)', 'type' => 'number', 'required' => true],
                ['name' => 'packages', 'label' => 'More packages (one per line: Name | price)', 'type' => 'textarea', 'placeholder' => "Family (up to 4 names) | 1100\nWith prasad by post | 1500"],
                ['name' => 'duration_minutes', 'label' => 'Duration (minutes)', 'type' => 'number', 'default' => 60],
                ['name' => 'description', 'label' => 'Description', 'type' => 'textarea'],
                ['name' => 'benefits', 'label' => 'Benefits (one per line)', 'type' => 'textarea'],
                ['name' => 'includes', 'label' => 'What you get (one per line)', 'type' => 'textarea', 'placeholder' => "Sankalp in your name and gotra\nVideo of the pooja\nPrasad by post"],
                ['name' => 'is_featured', 'label' => 'Featured', 'type' => 'bool', 'default' => 0],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'media_tracks' => [
            'label' => 'Mantra & Bhajan', 'singular' => 'Track', 'icon' => 'music', 'group' => 'Content',
            'table' => 'media_tracks', 'order' => 'sort_order, id DESC', 'search' => ['title', 'deity', 'artist'],
            'list' => ['image', 'title', 'category', 'deity', 'plays', 'is_active'], 'toggles' => ['is_active'], 'filters' => ['category'],
            'fields' => [
                ['name' => 'title', 'label' => 'Title', 'type' => 'text', 'required' => true],
                ['name' => 'category', 'label' => 'Category', 'type' => 'select', 'default' => 'mantra', 'options' => ['mantra' => 'Mantra', 'aarti' => 'Aarti', 'bhajan' => 'Bhajan', 'chalisa' => 'Chalisa']],
                ['name' => 'audio', 'label' => 'Audio (MP3 upload or https link)', 'type' => 'audio', 'required' => true],
                ['name' => 'image', 'label' => 'Cover image', 'type' => 'image'],
                ['name' => 'deity', 'label' => 'Deity', 'type' => 'text'],
                ['name' => 'artist', 'label' => 'Singer / artist', 'type' => 'text'],
                ['name' => 'duration', 'label' => 'Duration', 'type' => 'text', 'placeholder' => '5:24'],
                ['name' => 'lyrics', 'label' => 'Lyrics', 'type' => 'textarea'],
                ['name' => 'plays', 'label' => 'Plays', 'type' => 'readonly'],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'horoscopes' => [
            'label' => 'Horoscope', 'singular' => 'Horoscope', 'icon' => 'sun', 'group' => 'Content',
            'table' => 'horoscopes', 'order' => 'for_date DESC, FIELD(sign,' . "'" . implode("','", array_keys(SIGNS)) . "'" . ')', 'search' => ['prediction'],
            'list' => ['for_date', 'period', 'sign', 'prediction', 'lucky_color', 'lucky_number'], 'toggles' => [], 'filters' => ['sign', 'period'],
            'help' => 'Daily: the date it is for. Weekly: the Monday of the week. Monthly: the 1st of the month. Yearly: 1 January. If nothing is entered for a day, the app shows an automatic reading.',
            'fields' => [
                ['name' => 'for_date', 'label' => 'Date', 'type' => 'date', 'required' => true],
                ['name' => 'period', 'label' => 'Type', 'type' => 'select', 'default' => 'daily', 'options' => ['daily' => 'Daily', 'weekly' => 'Weekly', 'monthly' => 'Monthly', 'yearly' => 'Yearly']],
                ['name' => 'sign', 'label' => 'Rashi', 'type' => 'select', 'required' => true, 'options' => SIGNS],
                ['name' => 'prediction', 'label' => 'Prediction', 'type' => 'textarea', 'required' => true],
                ['name' => 'love', 'label' => 'Love', 'type' => 'text'],
                ['name' => 'career', 'label' => 'Career', 'type' => 'text'],
                ['name' => 'finance', 'label' => 'Finance', 'type' => 'text'],
                ['name' => 'health', 'label' => 'Health', 'type' => 'text'],
                ['name' => 'lucky_color', 'label' => 'Lucky colour', 'type' => 'text'],
                ['name' => 'lucky_number', 'label' => 'Lucky number', 'type' => 'text'],
                ['name' => 'lucky_time', 'label' => 'Lucky time', 'type' => 'text', 'placeholder' => '10:00 AM - 12:00 PM'],
            ],
        ],
        'communities' => [
            'label' => 'Communities', 'singular' => 'Community', 'icon' => 'users', 'group' => 'Community',
            'table' => 'communities', 'order' => 'sort_order, id DESC', 'search' => ['name'],
            'list' => ['image', 'name', 'astrologer_id', 'members_count', 'is_active'], 'toggles' => ['is_active'], 'filters' => [],
            'fields' => [
                ['name' => 'name', 'label' => 'Name', 'type' => 'text', 'required' => true],
                ['name' => 'image', 'label' => 'Image', 'type' => 'image'],
                ['name' => 'description', 'label' => 'Description', 'type' => 'textarea'],
                ['name' => 'temple_id', 'label' => 'Linked temple', 'type' => 'ref', 'ref' => 'temples'],
                ['name' => 'astrologer_id', 'label' => 'Run by pandit (can post & go live)', 'type' => 'ref', 'ref' => 'astrologers'],
                ['name' => 'members_count', 'label' => 'Members', 'type' => 'readonly'],
                ['name' => 'is_active', 'label' => 'Visible in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'community_posts' => [
            'label' => 'Community Posts', 'singular' => 'Post', 'icon' => 'message-square', 'group' => 'Community',
            'table' => 'community_posts', 'order' => 'id DESC', 'search' => ['body'],
            'list' => ['image', 'community_id', 'body', 'author_type', 'user_id', 'likes_count', 'comments_count', 'reports_count', 'status', 'is_pinned', 'created_at'],
            'toggles' => ['is_pinned'], 'filters' => ['community_id', 'status', 'author_type'],
            'help' => 'Posts by admin, astrologers and users. Approve posts waiting for review by setting Status to Visible; hide a post by setting it to Hidden. Posts you add here appear as the community\'s own posts.',
            'fields' => [
                ['name' => 'community_id', 'label' => 'Community', 'type' => 'ref', 'ref' => 'communities', 'required' => true],
                ['name' => 'body', 'label' => 'Post', 'type' => 'textarea', 'required' => true],
                ['name' => 'image', 'label' => 'Image', 'type' => 'image'],
                ['name' => 'status', 'label' => 'Status', 'type' => 'select', 'default' => 'visible', 'options' => ['visible' => 'Visible', 'pending' => 'Waiting for approval', 'hidden' => 'Hidden']],
                ['name' => 'is_pinned', 'label' => 'Pinned to the top', 'type' => 'bool', 'default' => 0],
                ['name' => 'author_type', 'label' => 'Posted by', 'type' => 'select', 'options' => ['admin' => 'Admin', 'astrologer' => 'Astrologer', 'user' => 'User'], 'readonly' => true],
                ['name' => 'astrologer_id', 'label' => 'Astrologer', 'type' => 'ref', 'ref' => 'astrologers', 'readonly' => true],
                ['name' => 'user_id', 'label' => 'User', 'type' => 'ref', 'ref' => 'app_users', 'readonly' => true],
                ['name' => 'likes_count', 'label' => 'Likes', 'type' => 'readonly'],
                ['name' => 'comments_count', 'label' => 'Comments', 'type' => 'readonly'],
                ['name' => 'shares_count', 'label' => 'Shares', 'type' => 'readonly'],
                ['name' => 'reports_count', 'label' => 'Reports', 'type' => 'readonly'],
                ['name' => 'is_active', 'label' => 'Not deleted', 'type' => 'bool', 'default' => 1],
                ['name' => 'created_at', 'label' => 'Posted at', 'type' => 'readonly'],
            ],
        ],
        'live_sessions' => [
            'label' => 'Live Darshan & Satsang', 'singular' => 'Live session', 'icon' => 'radio', 'group' => 'Community',
            'table' => 'live_sessions', 'order' => "FIELD(status,'live','scheduled','ended'), id DESC", 'search' => ['title'],
            'list' => ['thumbnail', 'title', 'source', 'astrologer_id', 'status', 'peak_viewers', 'started_at'], 'toggles' => [], 'filters' => ['status', 'source'],
            'help' => 'Add a YouTube live link here, or pandits can go live directly from the Pandit app.',
            'after_save' => 'hook_live_session',
            'fields' => [
                ['name' => 'title', 'label' => 'Title', 'type' => 'text', 'required' => true],
                ['name' => 'description', 'label' => 'Description', 'type' => 'text'],
                ['name' => 'source', 'label' => 'Source', 'type' => 'select', 'default' => 'youtube', 'options' => ['youtube' => 'YouTube link', 'agora' => 'Pandit app (in-app live)']],
                ['name' => 'youtube_url', 'label' => 'YouTube link', 'type' => 'text'],
                ['name' => 'thumbnail', 'label' => 'Thumbnail', 'type' => 'image'],
                ['name' => 'temple_id', 'label' => 'Temple', 'type' => 'ref', 'ref' => 'temples'],
                ['name' => 'astrologer_id', 'label' => 'Pandit', 'type' => 'ref', 'ref' => 'astrologers'],
                ['name' => 'community_id', 'label' => 'Community', 'type' => 'ref', 'ref' => 'communities'],
                ['name' => 'status', 'label' => 'Status', 'type' => 'select', 'default' => 'live', 'options' => ['scheduled' => 'Scheduled', 'live' => 'Live now', 'ended' => 'Ended']],
                ['name' => 'peak_viewers', 'label' => 'Peak viewers', 'type' => 'readonly'],
                ['name' => 'started_at', 'label' => 'Started', 'type' => 'readonly'],
            ],
        ],
        'app_languages' => [
            'label' => 'Languages', 'singular' => 'Language', 'icon' => 'languages', 'group' => 'Languages',
            'table' => 'app_languages', 'order' => 'sort_order, id', 'search' => ['code', 'name', 'native_name'],
            'list' => ['code', 'name', 'native_name', 'is_active', 'sort_order'], 'toggles' => ['is_active'], 'filters' => [],
            'help' => 'Active languages appear in the app language picker. Add translations for a language under Translations (or set a Google Translate key in config.php to auto-translate).',
            'fields' => [
                ['name' => 'code', 'label' => 'Code (e.g. mr)', 'type' => 'text', 'required' => true],
                ['name' => 'name', 'label' => 'Name in English', 'type' => 'text', 'required' => true],
                ['name' => 'native_name', 'label' => 'Name in that language', 'type' => 'text', 'required' => true],
                ['name' => 'is_active', 'label' => 'Show in app', 'type' => 'bool', 'default' => 1],
                ['name' => 'sort_order', 'label' => 'Order', 'type' => 'number', 'default' => 0],
            ],
        ],
        'app_translations' => [
            'label' => 'Translations', 'singular' => 'Translation', 'icon' => 'type', 'group' => 'Languages',
            'table' => 'app_translations', 'order' => 'lang, src', 'search' => ['src', 'text'],
            'list' => ['lang', 'src', 'text', 'is_auto'], 'toggles' => [], 'filters' => ['lang', 'is_auto'],
            'help' => 'English text (left) is what the app uses; edit the translation (right). "en" rows are the master list of app texts.',
            'fields' => [
                ['name' => 'lang', 'label' => 'Language', 'type' => 'select', 'required' => true, 'options' => language_options()],
                ['name' => 'src', 'label' => 'English text', 'type' => 'text', 'required' => true],
                ['name' => 'text', 'label' => 'Translation', 'type' => 'textarea', 'required' => true],
                ['name' => 'is_auto', 'label' => 'Machine translated (needs review)', 'type' => 'select', 'default' => '0', 'options' => ['0' => 'No', '1' => 'Yes']],
            ],
        ],
        'pooja_bookings' => [
            'label' => 'Pooja Bookings', 'singular' => 'Booking', 'icon' => 'calendar-check', 'group' => 'Seva',
            'table' => 'pooja_bookings', 'order' => 'id DESC', 'after_save' => 'hook_pooja_booking', 'search' => ['devotee_name', 'phone', 'pooja_name', 'payment_ref'],
            'list' => ['booking_code', 'pooja_name', 'package_name', 'devotee_name', 'booking_date', 'amount', 'method', 'status', 'payment_status'],
            'help' => 'Set Completed and add the video link after the pooja: the devotee gets a message with it. Bookings paid online or from the wallet are confirmed automatically.',
            'toggles' => [], 'filters' => ['status', 'payment_status'], 'can_create' => false,
            'fields' => [
                ['name' => 'booking_code', 'label' => 'Booking ID', 'type' => 'readonly'],
                ['name' => 'pooja_name', 'label' => 'Pooja', 'type' => 'readonly'],
                ['name' => 'package_name', 'label' => 'Package', 'type' => 'readonly'],
                ['name' => 'devotee_name', 'label' => 'Devotee', 'type' => 'readonly'],
                ['name' => 'gotra', 'label' => 'Gotra', 'type' => 'readonly'],
                ['name' => 'phone', 'label' => 'Phone', 'type' => 'readonly'],
                ['name' => 'booking_date', 'label' => 'Pooja date', 'type' => 'date'],
                ['name' => 'notes', 'label' => 'Sankalp / notes', 'type' => 'readonly'],
                ['name' => 'amount', 'label' => 'Amount (₹)', 'type' => 'readonly'],
                ['name' => 'payment_ref', 'label' => 'Payment ref / UTR', 'type' => 'readonly'],
                ['name' => 'astrologer_id', 'label' => 'Assigned pandit', 'type' => 'ref', 'ref' => 'astrologers'],
                ['name' => 'status', 'label' => 'Booking status', 'type' => 'select', 'options' => ['pending' => 'Pending', 'confirmed' => 'Confirmed', 'completed' => 'Completed', 'cancelled' => 'Cancelled']],
                ['name' => 'payment_status', 'label' => 'Payment', 'type' => 'select', 'options' => ['unpaid' => 'Unpaid', 'submitted' => 'Paid - to verify', 'paid' => 'Paid (verified)', 'refunded' => 'Refunded to wallet']],
                ['name' => 'method', 'label' => 'Paid with', 'type' => 'readonly'],
                ['name' => 'video_url', 'label' => 'Pooja video / live link (sent to the devotee)', 'type' => 'text'],
                ['name' => 'admin_note', 'label' => 'Note for the devotee', 'type' => 'text'],
                ['name' => 'created_at', 'label' => 'Booked at', 'type' => 'readonly'],
            ],
        ],
        'donations' => [
            'label' => 'Donations', 'singular' => 'Donation', 'icon' => 'heart-handshake', 'group' => 'Seva',
            'table' => 'donations', 'after_save' => 'hook_donation', 'order' => 'id DESC', 'search' => ['donor_name', 'purpose', 'payment_ref'],
            'list' => ['receipt_no', 'donor_name', 'category_id', 'temple_id', 'amount', 'method', 'payment_status', 'show_name', 'created_at'],
            'toggles' => [], 'filters' => ['payment_status', 'category_id', 'temple_id'], 'can_create' => false,
            'fields' => [
                ['name' => 'receipt_no', 'label' => 'Receipt no.', 'type' => 'readonly'],
                ['name' => 'donor_name', 'label' => 'Donor', 'type' => 'readonly'],
                ['name' => 'category_id', 'label' => 'Category', 'type' => 'ref', 'ref' => 'donation_categories', 'readonly' => true],
                ['name' => 'purpose', 'label' => 'Purpose', 'type' => 'readonly'],
                ['name' => 'method', 'label' => 'Paid with', 'type' => 'readonly'],
                ['name' => 'temple_id', 'label' => 'Temple', 'type' => 'ref', 'ref' => 'temples', 'readonly' => true],
                ['name' => 'amount', 'label' => 'Amount (₹)', 'type' => 'readonly'],
                ['name' => 'message', 'label' => 'Message', 'type' => 'readonly'],
                ['name' => 'payment_ref', 'label' => 'Payment ref / UTR', 'type' => 'readonly'],
                ['name' => 'payment_status', 'label' => 'Payment', 'type' => 'select', 'options' => ['unpaid' => 'Unpaid', 'submitted' => 'Paid - to verify', 'paid' => 'Paid (verified)', 'failed' => 'Failed']],
                ['name' => 'show_name', 'label' => 'Show name publicly', 'type' => 'bool'],
                ['name' => 'hide_amount', 'label' => 'Hide amount publicly', 'type' => 'bool'],
                ['name' => 'created_at', 'label' => 'Date', 'type' => 'readonly'],
            ],
        ],
    ];
}

/** Display label column for each table that can be referenced. */
const REF_LABELS = [
    'temples' => ['table' => 'temples', 'label' => 'name'],
    'astrologers' => ['table' => 'astrologers', 'label' => 'name'],
    'communities' => ['table' => 'communities', 'label' => 'name'],
    'subscription_plans' => ['table' => 'subscription_plans', 'label' => 'name'],
    'donation_categories' => ['table' => 'donation_categories', 'label' => 'name'],
    'live_sessions' => ['table' => 'live_sessions', 'label' => "CONCAT('#', id, ' ', title)"],
    'app_users' => ['table' => 'app_users', 'label' => "CONCAT(name, ' (', phone, ')')"],
    'product_categories' => ['table' => 'product_categories', 'label' => 'name'],
];

function resource_def(string $name): array
{
    $r = resources()[$name] ?? null;
    if (!$r) fail('Unknown section', 404);
    $r['name'] = $name;
    return $r;
}

function ref_options(string $ref): array
{
    $cfg = REF_LABELS[$ref] ?? null;
    if (!$cfg) return [];
    return array_map(fn($r) => ['value' => (int)$r['id'], 'label' => $r['l']],
        q("SELECT id, {$cfg['label']} AS l FROM {$cfg['table']} ORDER BY {$cfg['label']} LIMIT 1000")->fetchAll());
}

function h_admin_resources(): void
{
    $admin = require_admin();
    $out = [];
    foreach (resources() as $name => $r) {
        if (!admin_can($admin, 'res:' . ($name === 'temple_schedule' ? 'temples' : $name))) continue;
        $fields = array_map(function ($f) {
            if ($f['type'] === 'select') {
                $f['options'] = array_map(fn($k, $v) => ['value' => $k, 'label' => $v], array_keys($f['options']), $f['options']);
            }
            if ($f['type'] === 'ref') $f['options'] = ref_options($f['ref']);
            return $f;
        }, $r['fields']);
        $out[] = [
            'name' => $name, 'label' => $r['label'], 'singular' => $r['singular'], 'icon' => $r['icon'], 'group' => $r['group'],
            'list' => $r['list'], 'toggles' => $r['toggles'], 'filters' => $r['filters'], 'fields' => $fields,
            'can_create' => $r['can_create'] ?? true, 'help' => $r['help'] ?? null, 'children' => $r['children'] ?? [],
        ];
    }
    json_out(['items' => $out]);
}

function cast_row(array $r, array $row): array
{
    $row['id'] = (int)$row['id'];
    foreach ($r['fields'] as $f) {
        $k = $f['name'];
        if (!array_key_exists($k, $row)) continue;
        if ($f['type'] === 'bool') $row[$k] = (bool)$row[$k];
        elseif (($f['type'] === 'number' || $f['type'] === 'ref') && $row[$k] !== null) $row[$k] = $row[$k] + 0;
    }
    return $row;
}

function h_admin_res_list(string $name): void
{
    require_admin();
    $r = resource_def($name);
    $where = [];
    $args = [];
    if (!empty($_GET['q']) && $r['search']) {
        $where[] = '(' . implode(' OR ', array_map(fn($c) => "$c LIKE ?", $r['search'])) . ')';
        foreach ($r['search'] as $_) $args[] = '%' . $_GET['q'] . '%';
    }
    $fieldNames = array_column($r['fields'], 'name');
    foreach ($_GET as $k => $v) {
        if (strpos($k, 'f_') !== 0 || $v === '') continue;
        $col = substr($k, 2);
        if (!in_array($col, $fieldNames, true)) continue;
        $where[] = "$col = ?";
        $args[] = $v;
    }
    $limit = 25;
    $page = max(1, (int)($_GET['page'] ?? 1));
    $sqlWhere = $where ? 'WHERE ' . implode(' AND ', $where) : '';
    $total = (int)q("SELECT COUNT(*) FROM {$r['table']} $sqlWhere", $args)->fetchColumn();
    $rows = q("SELECT * FROM {$r['table']} $sqlWhere ORDER BY {$r['order']} LIMIT $limit OFFSET " . (($page - 1) * $limit), $args)->fetchAll();

    // ref labels
    $labels = [];
    foreach ($r['fields'] as $f) {
        if ($f['type'] !== 'ref') continue;
        $ids = array_values(array_unique(array_filter(array_column($rows, $f['name']))));
        if (!$ids) continue;
        $cfg = REF_LABELS[$f['ref']];
        $ph = implode(',', array_fill(0, count($ids), '?'));
        foreach (q("SELECT id, {$cfg['label']} AS l FROM {$cfg['table']} WHERE id IN ($ph)", $ids)->fetchAll() as $x) {
            $labels[$f['name']][(int)$x['id']] = $x['l'];
        }
    }
    json_out([
        'items' => array_map(fn($row) => cast_row($r, $row), $rows),
        'labels' => $labels,
        'total' => $total, 'page' => $page, 'pages' => (int)ceil($total / $limit),
    ]);
}

function save_audio(array $file): string
{
    if ($file['error'] !== UPLOAD_ERR_OK) fail('Audio upload failed (file may be too large for the server)');
    if ($file['size'] > 40 * 1024 * 1024) fail('Audio file must be under 40 MB');
    $ext = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
    if (!in_array($ext, ['mp3', 'm4a', 'aac', 'ogg', 'wav'], true)) fail('Audio must be MP3, M4A, AAC, OGG or WAV');
    $dir = __DIR__ . '/../uploads/audio';
    if (!is_dir($dir)) mkdir($dir, 0755, true);
    $name = date('Ymd') . '-' . bin2hex(random_bytes(8)) . '.' . $ext;
    if (!move_uploaded_file($file['tmp_name'], "$dir/$name")) fail('Could not save audio', 500);
    return "uploads/audio/$name";
}

function h_admin_res_save(string $name, ?string $id = null): void
{
    require_admin();
    $r = resource_def($name);
    $b = body();
    $existing = $id ? q("SELECT * FROM {$r['table']} WHERE id = ?", [(int)$id])->fetch() : null;
    if ($id && !$existing) fail('Record not found', 404);
    if (!$id && !($r['can_create'] ?? true)) fail('Records of this type are created from the app');

    $data = [];
    $oldFiles = [];
    foreach ($r['fields'] as $f) {
        $k = $f['name'];
        $type = $f['type'];
        if ($type === 'readonly' || !empty($f['readonly'])) continue;
        $label = $f['label'];

        if ($type === 'image' || $type === 'audio') {
            $files = uploaded_files($k);
            $url = trim((string)($b[$k . '_url'] ?? ''));
            if ($files) {
                $data[$k] = $type === 'image' ? save_image($files[0], $name) : save_audio($files[0]);
                if ($existing) $oldFiles[] = $existing[$k];
            } elseif ($url !== '') {
                if (!preg_match('#^https?://#', $url)) fail("$label: link must start with http:// or https://");
                $data[$k] = mb_substr($url, 0, 500);
                if ($existing && $existing[$k] !== $url) $oldFiles[] = $existing[$k];
            } elseif (!empty($b['remove_' . $k])) {
                if ($existing) $oldFiles[] = $existing[$k];
                $data[$k] = $type === 'audio' ? '' : null;
            }
            $final = $data[$k] ?? ($existing[$k] ?? null);
            if (!empty($f['required']) && !$final) fail("$label is required");
            continue;
        }

        if (!array_key_exists($k, $b)) {
            if (!$existing) {
                if (!empty($f['required'])) fail("$label is required");
                if (array_key_exists('default', $f)) $data[$k] = $f['default'];
                elseif ($type === 'bool') $data[$k] = 0;
            } elseif ($type === 'bool' && isset($b['__form'])) {
                $data[$k] = 0; // unchecked checkbox in a full form submit
            }
            continue;
        }
        $v = $b[$k];
        switch ($type) {
            case 'bool':
                $data[$k] = (!empty($v) && $v !== 'false' && $v !== '0') ? 1 : 0;
                break;
            case 'number':
                if ($v === '' || $v === null) {
                    if (!empty($f['required'])) fail("$label is required");
                    $data[$k] = $f['default'] ?? null;
                } else {
                    if (!is_numeric($v)) fail("$label must be a number");
                    $data[$k] = $v + 0;
                }
                break;
            case 'ref':
                $data[$k] = ($v === '' || $v === null) ? null : (int)$v;
                if (!empty($f['required']) && !$data[$k]) fail("$label is required");
                break;
            case 'date':
                $v = trim((string)$v);
                if ($v !== '' && !preg_match('/^\d{4}-\d{2}-\d{2}$/', $v)) fail("$label must be a valid date");
                if ($v === '' && !empty($f['required'])) fail("$label is required");
                $data[$k] = $v === '' ? null : $v;
                break;
            case 'select':
                $v = (string)$v;
                if ($v === '' && empty($f['required'])) { $data[$k] = $f['default'] ?? null; break; }
                if (!array_key_exists($v, $f['options'])) fail("Invalid $label");
                $data[$k] = $v;
                break;
            default: // text, textarea
                $v = trim((string)$v);
                if ($v === '' && !empty($f['required'])) fail("$label is required");
                $data[$k] = $v === '' ? null : mb_substr($v, 0, $type === 'textarea' ? 20000 : 500);
        }
    }

    try {
        if ($existing) {
            if ($data) {
                $sets = implode(', ', array_map(fn($c) => "$c = ?", array_keys($data)));
                q("UPDATE {$r['table']} SET $sets WHERE id = ?", [...array_values($data), (int)$id]);
            }
            $newId = (int)$id;
        } else {
            $cols = array_keys($data);
            q("INSERT INTO {$r['table']} (" . implode(',', $cols) . ') VALUES (' . implode(',', array_fill(0, count($cols), '?')) . ')', array_values($data));
            $newId = (int)db()->lastInsertId();
        }
    } catch (PDOException $e) {
        if ($e->getCode() === '23000') fail('An entry with the same values already exists');
        throw $e;
    }
    foreach ($oldFiles as $f) delete_upload($f);

    $row = q("SELECT * FROM {$r['table']} WHERE id = ?", [$newId])->fetch();
    if (!empty($r['after_save'])) ($r['after_save'])($row, $existing ?: null);
    json_out(cast_row($r, q("SELECT * FROM {$r['table']} WHERE id = ?", [$newId])->fetch()), $existing ? 200 : 201);
}

function h_admin_res_update(string $name, string $id): void { h_admin_res_save($name, $id); }

function h_admin_res_toggle(string $name, string $id): void
{
    require_admin();
    $r = resource_def($name);
    $b = body();
    if (!in_array($b['field'] ?? '', $r['toggles'], true)) fail('Invalid field');
    q("UPDATE {$r['table']} SET {$b['field']} = ? WHERE id = ?", [!empty($b['value']) ? 1 : 0, (int)$id]);
    json_out(['ok' => true]);
}

function h_admin_res_delete(string $name, string $id): void
{
    require_admin();
    $r = resource_def($name);
    $row = q("SELECT * FROM {$r['table']} WHERE id = ?", [(int)$id])->fetch();
    if (!$row) fail('Record not found', 404);
    q("DELETE FROM {$r['table']} WHERE id = ?", [(int)$id]);
    foreach ($r['fields'] as $f) {
        if (in_array($f['type'], ['image', 'audio'], true)) delete_upload($row[$f['name']] ?? null);
    }
    json_out(['ok' => true]);
}

/* ---------- hooks ---------- */

function hook_live_session(array $row, ?array $before): void
{
    if ($row['status'] === 'live' && !$row['started_at']) q('UPDATE live_sessions SET started_at = NOW() WHERE id = ?', [$row['id']]);
    if ($row['status'] === 'live' && ($before['status'] ?? '') !== 'live') notify_live_started((int)$row['id']);
    if ($row['status'] === 'ended' && !$row['ended_at']) q('UPDATE live_sessions SET ended_at = NOW() WHERE id = ?', [$row['id']]);
    if ($row['source'] === 'agora' && !$row['channel_name']) {
        q('UPDATE live_sessions SET channel_name = ? WHERE id = ?', ['live_' . $row['id'] . '_' . bin2hex(random_bytes(4)), $row['id']]);
    }
}
