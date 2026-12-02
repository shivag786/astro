<?php
declare(strict_types=1);

/*
 * Detailed horoscope (daily / weekly / monthly / yearly) for one sign.
 * Uses what the admin entered; anything missing is filled with a stable automatic
 * reading (same sign + period + date always gives the same text).
 */

const SIGN_DATES = [
    'aries' => 'March 21 – April 19', 'taurus' => 'April 20 – May 20', 'gemini' => 'May 21 – June 20', 'cancer' => 'June 21 – July 22',
    'leo' => 'July 23 – August 22', 'virgo' => 'August 23 – September 22', 'libra' => 'September 23 – October 22',
    'scorpio' => 'October 23 – November 21', 'sagittarius' => 'November 22 – December 21', 'capricorn' => 'December 22 – January 19',
    'aquarius' => 'January 20 – February 18', 'pisces' => 'February 19 – March 20',
];

const HORO_GENERAL = [
    'brings new opportunities and positive energy in your personal and professional life. Stay focused and trust your instincts.',
    'asks you to slow down and plan carefully. Small steps taken now will bring lasting results.',
    'is favourable for communication. Express your ideas clearly and people will support you.',
    'highlights family and emotional bonds. Spend quality time with loved ones and listen with an open heart.',
    'brings a boost of confidence. Take the lead on pending matters and avoid unnecessary arguments.',
    'is a good time to organise your routine, finish pending tasks and look after your health.',
    'favours balance and partnerships. Cooperation will open doors that seemed closed.',
    'brings deep insights. Let go of what no longer serves you and welcome positive change.',
    'encourages learning, travel and spiritual growth. Your optimism attracts good luck.',
    'rewards discipline and hard work. Recognition for past efforts is on the way.',
    'sparks fresh ideas. Connect with friends and like-minded people to turn plans into action.',
    'heightens your intuition and creativity. Prayer, meditation and kindness bring peace of mind.',
];
const HORO_AREAS = [
    'love' => ['Positive developments in relationships.', 'Spend quality time with your partner.', 'A heartfelt conversation clears doubts.', 'Singles may meet someone special.', 'Avoid ego clashes with loved ones.', 'Romance and understanding grow stronger.'],
    'career' => ['Good time for new opportunities.', 'Your efforts will be noticed by seniors.', 'Plan carefully before big decisions.', 'Teamwork brings success.', 'A pending task finally moves forward.', 'New responsibilities may come your way.'],
    'finance' => ['Stable financial position ahead.', 'Good time for financial planning and savings.', 'Avoid impulsive spending.', 'Unexpected gains are possible.', 'Review investments before committing.', 'Money owed to you may return.'],
    'health' => ['Focus on mental and physical well-being.', 'Regular exercise keeps you energetic.', 'Take enough rest and stay hydrated.', 'Yoga and meditation bring calm.', 'Avoid oily food and late nights.', 'Your energy levels stay high.'],
];
const HORO_COLORS = ['Red', 'Orange', 'Yellow', 'Green', 'Blue', 'White', 'Pink', 'Purple', 'Golden', 'Silver', 'Maroon', 'Sky Blue'];
const HORO_TIMES = ['06:00 AM – 08:00 AM', '08:00 AM – 10:00 AM', '10:00 AM – 12:00 PM', '12:00 PM – 02:00 PM', '02:00 PM – 04:00 PM', '04:00 PM – 06:00 PM', '06:00 PM – 08:00 PM'];
const HORO_DAY_TITLES = [
    ['Positive Start', 'A good day to start new tasks and plan ahead.'], ['Relationships', 'Spend quality time with family and loved ones.'],
    ['Career Growth', 'New opportunities may come your way.'], ['Financial Gains', 'Good time for financial planning and savings.'],
    ['Health & Wellness', 'Focus on fitness and mental well-being.'], ['Creative Energy', 'Use your creativity to solve pending tasks.'],
    ['Achievement', 'You may see positive results and recognition.'], ['Inner Peace', 'Meditation and prayer bring clarity.'],
];

function horo_seed(string ...$parts): int
{
    return (int)hexdec(substr(md5(implode('|', $parts)), 0, 7));
}

function horo_period_start(string $period, string $date): string
{
    $t = strtotime($date);
    return match ($period) {
        'weekly' => date('Y-m-d', strtotime('monday this week', $t)),
        'monthly' => date('Y-m-01', $t),
        'yearly' => date('Y-01-01', $t),
        default => date('Y-m-d', $t),
    };
}

function h_horoscope_detail(string $sign): void
{
    app_viewer();
    if (!isset(SIGNS[$sign])) fail('Unknown sign', 404);
    $period = in_array($_GET['period'] ?? '', ['daily', 'weekly', 'monthly', 'yearly'], true) ? $_GET['period'] : 'daily';
    $date = preg_match('/^\d{4}-\d{2}-\d{2}$/', (string)($_GET['date'] ?? '')) ? $_GET['date'] : date('Y-m-d');
    $start = horo_period_start($period, $date);
    $row = q('SELECT * FROM horoscopes WHERE sign = ? AND period = ? AND for_date = ?', [$sign, $period, $start])->fetch() ?: null;
    $seed = horo_seed($sign, $period, $start);
    $label = ['daily' => 'Today', 'weekly' => 'This week', 'monthly' => 'This month', 'yearly' => 'This year'][$period];

    $areas = [];
    foreach (HORO_AREAS as $key => $texts) {
        $s = horo_seed($sign, $period, $start, $key);
        $areas[] = [
            'key' => $key, 'label' => ucfirst($key),
            'text' => ($row[$key] ?? null) ?: $texts[$s % count($texts)],
            'score' => 3 + ($s % 5) / 2, // 3.0 - 5.0
        ];
    }

    $end = match ($period) {
        'weekly' => date('Y-m-d', strtotime("$start +6 day")),
        'monthly' => date('Y-m-t', strtotime($start)),
        'yearly' => date('Y-12-31', strtotime($start)),
        default => $start,
    };
    $days = [];
    if ($period === 'weekly') {
        for ($i = 0; $i < 7; $i++) {
            $d = date('Y-m-d', strtotime("$start +$i day"));
            [$title, $text] = HORO_DAY_TITLES[horo_seed($sign, $d) % count(HORO_DAY_TITLES)];
            $days[] = ['date' => $d, 'title' => $title, 'text' => $text];
        }
    }

    $out = [
        'sign' => $sign, 'label' => SIGNS[$sign], 'dates' => SIGN_DATES[$sign], 'period' => $period, 'start' => $start, 'end' => $end,
        'prediction' => ($row['prediction'] ?? null) ?: "$label " . HORO_GENERAL[$seed % count(HORO_GENERAL)],
        'areas' => $areas,
        'lucky' => [
            'number' => ($row['lucky_number'] ?? null) ?: (string)(1 + $seed % 9),
            'color' => ($row['lucky_color'] ?? null) ?: HORO_COLORS[$seed % count(HORO_COLORS)],
            'time' => ($row['lucky_time'] ?? null) ?: HORO_TIMES[$seed % count(HORO_TIMES)],
        ],
        'days' => $days,
        'is_auto' => $row === null,
    ];
    $out = tr_item($out, ['prediction']);
    $out['areas'] = tr_items($out['areas'], ['text']);
    $out['days'] = tr_items($out['days'], ['title', 'text']);
    json_out($out);
}
