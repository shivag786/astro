<?php
declare(strict_types=1);

/* =====================================================================================
   Standard Hindu festival dates, calculated from the Panchang (no hand-typed dates):
   amanta lunar months are found from new moons (named by the Sun's sidereal sign at the
   new moon; a month without a sankranti is adhik and skipped), then each festival is the
   first day of its month whose tithi at the deciding time (sunrise, midday, evening or
   midnight) is the festival's tithi. Sankrantis use the Sun's entry into a sidereal sign.
   ===================================================================================== */

const LUNAR_MONTHS = ['Chaitra', 'Vaishakha', 'Jyeshtha', 'Ashadha', 'Shravana', 'Bhadrapada', 'Ashwin', 'Kartika', 'Margashirsha', 'Pausha', 'Magha', 'Phalguna'];

/**
 * [name, amanta month, tithi 1–30, deciding time, description, greeting, day offset]
 * Deciding time: sunrise | midday | pradosh (evening) | midnight.
 */
const FESTIVAL_RULES = [
    ['Vasant Panchami', 'Magha', 5, 'midday', 'Worship of Goddess Saraswati; start of spring.', 'May Maa Saraswati bless you with wisdom and knowledge. Happy Vasant Panchami!'],
    ['Maha Shivratri', 'Magha', 29, 'midnight', 'The great night of Lord Shiva — fasting and night-long worship.', 'Har Har Mahadev! May Lord Shiva bless you this Maha Shivratri.'],
    ['Holika Dahan', 'Phalguna', 15, 'holika', 'Bonfire marking the victory of good over evil, on Phalguna Purnima evening.', null],
    ['Holi', 'Phalguna', 15, 'holika', 'Festival of colours.', 'Wishing you and your family a joyful and colourful Holi!', 1],
    ['Chaitra Navratri begins / Gudi Padwa / Ugadi', 'Chaitra', 1, 'sunrise', 'Hindu New Year (Vikram Samvat) and the first day of Chaitra Navratri.', 'Happy Hindu New Year! May this Navratri bring health, happiness and prosperity.'],
    ['Ram Navami', 'Chaitra', 9, 'midday', 'Birth of Lord Rama at midday (Vaishnava calendars may observe the next day when Navami is present at sunrise).', 'Jai Shri Ram! Wishing you a blessed Ram Navami.'],
    ['Hanuman Jayanti', 'Chaitra', 15, 'sunrise', 'Birth of Lord Hanuman.', 'Jai Bajrangbali! May Lord Hanuman give you strength and courage.'],
    ['Akshaya Tritiya', 'Vaishakha', 3, 'midday', 'An auspicious day for new beginnings, gold and charity.', 'May this Akshaya Tritiya bring never-ending prosperity to your home.'],
    ['Buddha Purnima', 'Vaishakha', 15, 'sunrise', 'Birth, enlightenment and nirvana of Lord Buddha.', 'Wishing you peace and compassion this Buddha Purnima.'],
    ['Jagannath Rath Yatra', 'Ashadha', 2, 'sunrise', 'Chariot festival of Lord Jagannath at Puri.', 'Jai Jagannath! Happy Rath Yatra.'],
    ['Devshayani Ekadashi', 'Ashadha', 11, 'midday', 'Lord Vishnu goes into yoga nidra; Chaturmas begins.', null],
    ['Guru Purnima', 'Ashadha', 15, 'sunrise', 'A day to honour our gurus and teachers.', 'Happy Guru Purnima! Gratitude to every guru who lights our path.'],
    ['Hariyali Teej', 'Shravana', 3, 'sunrise', 'Monsoon festival; women fast for marital bliss.', 'Happy Hariyali Teej!'],
    ['Nag Panchami', 'Shravana', 5, 'sunrise', 'Worship of the serpent deities.', null],
    ['Raksha Bandhan', 'Shravana', 15, 'sunrise', 'Festival celebrating the bond between brothers and sisters.', 'Happy Raksha Bandhan! May the bond of love grow stronger every year.'],
    ['Krishna Janmashtami', 'Shravana', 23, 'sunrise', 'Birth of Lord Krishna, celebrated at midnight (Smarta tradition may observe the previous night when Ashtami begins before midnight).', 'Jai Shri Krishna! Wishing you a joyful Janmashtami.'],
    ['Hartalika Teej', 'Bhadrapada', 3, 'sunrise', 'Fast for Goddess Parvati and Lord Shiva.', null],
    ['Ganesh Chaturthi', 'Bhadrapada', 4, 'midday', 'Birth of Lord Ganesha; start of the 10-day Ganeshotsav.', 'Ganpati Bappa Morya! Wishing you a blessed Ganesh Chaturthi.'],
    ['Anant Chaturdashi / Ganesh Visarjan', 'Bhadrapada', 14, 'sunrise', 'Last day of Ganeshotsav.', null],
    ['Pitru Paksha begins', 'Bhadrapada', 16, 'sunrise', 'Fortnight of offerings to ancestors (shraddha).', null],
    ['Sarva Pitru Amavasya (Mahalaya)', 'Bhadrapada', 30, 'sunrise', 'Shraddha for all ancestors; end of Pitru Paksha.', null],
    ['Sharad Navratri begins', 'Ashwin', 1, 'sunrise', 'Nine nights of worship of Goddess Durga (Ghatasthapana).', 'Happy Navratri! May Maa Durga bless you with strength and joy.'],
    ['Durga Ashtami', 'Ashwin', 8, 'sunrise', 'Maha Ashtami of Navratri.', null],
    ['Maha Navami', 'Ashwin', 9, 'sunrise', 'Ninth day of Navratri.', null],
    ['Dussehra (Vijayadashami)', 'Ashwin', 10, 'afternoon', 'Victory of Lord Rama over Ravana.', 'Happy Dussehra! May good always triumph over evil in your life.'],
    ['Sharad Purnima', 'Ashwin', 15, 'pradosh', 'Full moon of Ashwin; kheer kept under the moonlight.', null],
    ['Karwa Chauth', 'Ashwin', 19, 'pradosh', 'Wives fast till moonrise for their husbands\' long life.', 'Happy Karwa Chauth! May your bond be blessed forever.'],
    ['Dhanteras', 'Ashwin', 28, 'pradosh', 'Worship of Lord Dhanvantari and Goddess Lakshmi; buying gold and utensils.', 'Happy Dhanteras! May your home be filled with wealth and health.'],
    ['Narak Chaturdashi (Choti Diwali)', 'Ashwin', 29, 'sunrise', 'Victory of Lord Krishna over Narakasura.', null],
    ['Diwali (Lakshmi Puja)', 'Ashwin', 30, 'pradosh', 'Festival of lights; Lakshmi Puja in the evening.', 'Happy Diwali! May the festival of lights fill your home with joy, peace and prosperity. 🪔'],
    ['Govardhan Puja', 'Kartika', 1, 'sunrise', 'Worship of Govardhan hill and Lord Krishna (Annakut).', null],
    ['Bhai Dooj', 'Kartika', 2, 'sunrise', 'Sisters pray for their brothers\' long life.', 'Happy Bhai Dooj!'],
    ['Chhath Puja', 'Kartika', 6, 'sunrise', 'Worship of Surya Dev and Chhathi Maiya (main evening arghya).', 'Happy Chhath Puja! May Surya Dev bless you.'],
    ['Dev Uthani Ekadashi', 'Kartika', 11, 'midday', 'Lord Vishnu awakens; Tulsi Vivah and the wedding season begin.', null],
    ['Kartik Purnima / Guru Nanak Jayanti', 'Kartika', 15, 'sunrise', 'Holy dip day; birth anniversary of Guru Nanak Dev Ji.', 'Happy Kartik Purnima and Guru Nanak Jayanti!'],
    ['Vivah Panchami', 'Margashirsha', 5, 'sunrise', 'Wedding anniversary of Lord Rama and Sita.', null],
    ['Gita Jayanti', 'Margashirsha', 11, 'midday', 'The day Lord Krishna gave the Bhagavad Gita.', null],
    ['Mauni Amavasya', 'Pausha', 30, 'sunrise', 'Day of silence and holy bath.', null],
];

/** Moon − Sun elongation (0–360°) at a unix time. */
function elongation(int $ts): float
{
    [$s, $m] = sun_moon($ts);
    return norm360($m - $s);
}

/** New-moon instants (unix) between two times. */
function new_moons(int $from, int $to): array
{
    $out = [];
    $prev = elongation($from);
    for ($t = $from + 6 * 3600; $t <= $to; $t += 6 * 3600) {
        $e = elongation($t);
        if ($prev > 300 && $e < 60) {
            [$lo, $hi] = [$t - 6 * 3600, $t];
            while ($hi - $lo > 60) {
                $mid = intdiv($lo + $hi, 2);
                if (elongation($mid) > 180) $lo = $mid; else $hi = $mid;
            }
            $out[] = $hi;
        }
        $prev = $e;
    }
    return $out;
}

/** Amanta lunar months [name, adhik, start ts, end ts] covering a period. */
function lunar_months(int $from, int $to): array
{
    $nm = new_moons($from - 40 * 86400, $to + 40 * 86400);
    $months = [];
    for ($i = 0; $i + 1 < count($nm); $i++) {
        $sign = (int)floor(sun_moon($nm[$i])[0] / 30);
        $nextSign = (int)floor(sun_moon($nm[$i + 1])[0] / 30);
        $months[] = ['name' => LUNAR_MONTHS[($sign + 1) % 12], 'adhik' => $sign === $nextSign, 'start' => $nm[$i], 'end' => $nm[$i + 1]];
    }
    return $months;
}

/**
 * Holika Dahan: Purnima evening, but not in Bhadra (the first half of Purnima). When Bhadra lasts past midnight
 * and Purnima is still running the next morning, the dahan moves to the next evening.
 */
function holika_dahan_date(string $date, float $lat, float $lon, float $tz): string
{
    $pradosh = deciding_time($date, 'pradosh', $lat, $lon, $tz);
    if (elongation($pradosh) >= 174) return $date; // Bhadra already over
    $bhadraEnd = next_change(fn(int $t) => elongation($t) >= 174, $pradosh) ?? $pradosh;
    $midnight = deciding_time($date, 'midnight', $lat, $lon, $tz);
    $next = date('Y-m-d', strtotime($date) + 86400);
    if ($bhadraEnd > $midnight && tithi_index(deciding_time($next, 'sunrise', $lat, $lon, $tz)) === 15) return $next;
    return $date;
}

/** Unix time of the deciding moment on a local date. */
function deciding_time(string $date, string $when, float $lat, float $lon, float $tz): int
{
    [$rise, $set] = sun_times($date, $lat, $lon, $tz);
    return match ($when) {
        'midday' => intdiv($rise + $set, 2),
        'pradosh', 'holika' => $set + 3600,                                          // about an hour after sunset
        'afternoon' => $rise + (int)(($set - $rise) * 0.65),                         // aparahna
        'midnight' => strtotime("$date 00:00:00 UTC") + (int)round((24 - $tz) * 3600), // local midnight at the end of the day
        default => $rise + 60,
    };
}

/** Sun's entry into a sidereal sign (0 = Mesha … 9 = Makara) within a year, as a local date. */
function sankranti_date(int $year, int $sign, float $tz): ?string
{
    $from = strtotime("$year-01-01 00:00:00 UTC");
    $to = strtotime(($year + 1) . '-01-01 00:00:00 UTC');
    $prev = (int)floor(sun_moon($from)[0] / 30);
    for ($t = $from + 86400; $t <= $to; $t += 86400) {
        $s = (int)floor(sun_moon($t)[0] / 30);
        if ($s === $sign && $prev !== $sign) {
            [$lo, $hi] = [$t - 86400, $t];
            while ($hi - $lo > 60) {
                $mid = intdiv($lo + $hi, 2);
                if ((int)floor(sun_moon($mid)[0] / 30) === $sign) $hi = $mid; else $lo = $mid;
            }
            return gmdate('Y-m-d', $hi + (int)round($tz * 3600));
        }
        $prev = $s;
    }
    return null;
}

/** All standard festivals of a calendar year: [name, date, description, greeting]. */
function standard_festivals(int $year, ?float $lat = null, ?float $lon = null, ?float $tz = null): array
{
    $lat ??= (float)eng('panchang_lat');
    $lon ??= (float)eng('panchang_lon');
    $tz ??= (float)eng('panchang_tz');
    $out = [];
    if ($d = sankranti_date($year, 9, $tz)) $out[] = ['Makar Sankranti / Pongal', $d, 'Sun enters Capricorn; harvest festival, kite flying and til-gud.', 'Happy Makar Sankranti! May the sun bring warmth and prosperity to your life.'];
    if ($d = sankranti_date($year, 0, $tz)) $out[] = ['Mesha Sankranti / Baisakhi', $d, 'Solar new year; harvest festival.', 'Happy Baisakhi!'];
    $from = strtotime("$year-01-01 00:00:00 UTC");
    $to = strtotime("$year-12-31 23:59:59 UTC");
    foreach (lunar_months($from, $to) as $m) {
        if ($m['adhik']) continue;
        foreach (FESTIVAL_RULES as $rule) {
            [$name, $month, $tithi, $when] = $rule;
            if ($month !== $m['name']) continue;
            $start = gmdate('Y-m-d', $m['start'] + (int)round($tz * 3600));
            $end = gmdate('Y-m-d', $m['end'] + (int)round($tz * 3600));
            // Days of this month only: the first day(s) can still show the previous month's Amavasya (tithi 30) at sunrise.
            $days = [];
            $inMonth = false;
            for ($t = strtotime($start); $t <= strtotime($end); $t += 86400) {
                $date = date('Y-m-d', $t);
                $sr = tithi_index(deciding_time($date, 'sunrise', $lat, $lon, $tz));
                if (!$inMonth && $sr >= 25) continue;
                $inMonth = true;
                $days[] = [$date, $sr];
            }
            $found = null;
            foreach ($days as [$date]) {
                if (tithi_index(deciding_time($date, $when, $lat, $lon, $tz)) === $tithi) { $found = $date; break; }
            }
            if ($found === null) { // the tithi never covered the deciding time (kshaya): the day it begins on
                foreach ($days as [$date, $sr]) {
                    if ($sr > $tithi) { $found = date('Y-m-d', strtotime($date) - 86400); break; }
                }
            }
            if ($found !== null && $when === 'holika') $found = holika_dahan_date($found, $lat, $lon, $tz);
            if ($found === null) continue;
            $found = date('Y-m-d', strtotime($found) + 86400 * (int)($rule[6] ?? 0));
            if ((int)substr($found, 0, 4) !== $year) continue;
            $out[] = [$name, $found, $rule[4], $rule[5]];
        }
    }
    usort($out, fn($a, $b) => strcmp($a[1], $b[1]));
    return $out;
}

/** Adds the standard festivals of a year to the Festival Calendar, skipping ones already there. Returns how many were added. */
function add_standard_festivals(int $year): array
{
    $added = [];
    foreach (standard_festivals($year) as [$name, $date, $desc, $greeting]) {
        $exists = q('SELECT 1 FROM festivals WHERE name = ? AND YEAR(date) = ?', [$name, $year])->fetch();
        if ($exists) continue;
        q("INSERT INTO festivals (name, date, type, description, greeting) VALUES (?, ?, 'festival', ?, ?)", [$name, $date, $desc, $greeting]);
        $added[] = [$name, $date];
    }
    return $added;
}

/** POST /admin/engage/festivals/generate {year}: fills the Festival Calendar for a year. */
function h_admin_generate_festivals(): void
{
    require_admin();
    $year = (int)(body()['year'] ?? date('Y'));
    if ($year < 2000 || $year > 2100) fail('Choose a year between 2000 and 2100');
    @set_time_limit(120);
    $added = add_standard_festivals($year);
    json_out(['year' => $year, 'added' => count($added), 'festivals' => array_map(fn($f) => ['name' => $f[0], 'date' => $f[1]], $added)]);
}
