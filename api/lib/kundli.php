<?php
declare(strict_types=1);

/*
 * Vedic birth chart (kundli) calculations — no external service needed.
 * Planet positions: Paul Schlyter's orbital-element method (accuracy ~1-2 arc-minutes,
 * which is far below the 1° resolution that matters for signs / nakshatras / houses).
 * Sidereal zodiac with Lahiri ayanamsa, whole-sign houses, Vimshottari dasha, Ashtakavarga.
 */

const RASHIS = [
    ['Aries', 'Mesh'], ['Taurus', 'Vrishabh'], ['Gemini', 'Mithun'], ['Cancer', 'Kark'], ['Leo', 'Simha'], ['Virgo', 'Kanya'],
    ['Libra', 'Tula'], ['Scorpio', 'Vrishchik'], ['Sagittarius', 'Dhanu'], ['Capricorn', 'Makar'], ['Aquarius', 'Kumbh'], ['Pisces', 'Meen'],
];
const SIGN_LORDS = ['Mars', 'Venus', 'Mercury', 'Moon', 'Sun', 'Mercury', 'Venus', 'Mars', 'Jupiter', 'Saturn', 'Saturn', 'Jupiter'];
const NAKSHATRAS = ['Ashwini', 'Bharani', 'Krittika', 'Rohini', 'Mrigashira', 'Ardra', 'Punarvasu', 'Pushya', 'Ashlesha', 'Magha',
    'Purva Phalguni', 'Uttara Phalguni', 'Hasta', 'Chitra', 'Swati', 'Vishakha', 'Anuradha', 'Jyeshtha', 'Mula', 'Purva Ashadha',
    'Uttara Ashadha', 'Shravana', 'Dhanishta', 'Shatabhisha', 'Purva Bhadrapada', 'Uttara Bhadrapada', 'Revati'];
const DASHA_ORDER = [['Ketu', 7], ['Venus', 20], ['Sun', 6], ['Moon', 10], ['Mars', 7], ['Rahu', 18], ['Jupiter', 16], ['Saturn', 19], ['Mercury', 17]];
const PLANET_SHORT = ['Sun' => 'Su', 'Moon' => 'Mo', 'Mars' => 'Ma', 'Mercury' => 'Me', 'Jupiter' => 'Ju', 'Venus' => 'Ve', 'Saturn' => 'Sa', 'Rahu' => 'Ra', 'Ketu' => 'Ke'];

/** Benefic places counted from each reference (Parashara's Bhinnashtakavarga). */
const ASHTAKAVARGA = [
    'Sun' => ['Sun' => [1,2,4,7,8,9,10,11], 'Moon' => [3,6,10,11], 'Mars' => [1,2,4,7,8,9,10,11], 'Mercury' => [3,5,6,9,10,11,12],
              'Jupiter' => [5,6,9,11], 'Venus' => [6,7,12], 'Saturn' => [1,2,4,7,8,9,10,11], 'Lagna' => [3,4,6,10,11,12]],
    'Moon' => ['Sun' => [3,6,7,8,10,11], 'Moon' => [1,3,6,7,10,11], 'Mars' => [2,3,5,6,9,10,11], 'Mercury' => [1,3,4,5,7,8,10,11],
               'Jupiter' => [1,4,7,8,10,11,12], 'Venus' => [3,4,5,7,9,10,11], 'Saturn' => [3,5,6,11], 'Lagna' => [3,6,10,11]],
    'Mars' => ['Sun' => [3,5,6,10,11], 'Moon' => [3,6,11], 'Mars' => [1,2,4,7,8,10,11], 'Mercury' => [3,5,6,11],
               'Jupiter' => [6,10,11,12], 'Venus' => [6,8,11,12], 'Saturn' => [1,4,7,8,9,10,11], 'Lagna' => [1,3,6,10,11]],
    'Mercury' => ['Sun' => [5,6,9,11,12], 'Moon' => [2,4,6,8,10,11], 'Mars' => [1,2,4,7,8,9,10,11], 'Mercury' => [1,3,5,6,9,10,11,12],
                  'Jupiter' => [6,8,11,12], 'Venus' => [1,2,3,4,5,8,9,11], 'Saturn' => [1,2,4,7,8,9,10,11], 'Lagna' => [1,2,4,6,8,10,11]],
    'Jupiter' => ['Sun' => [1,2,3,4,7,8,9,10,11], 'Moon' => [2,5,7,9,11], 'Mars' => [1,2,4,7,8,10,11], 'Mercury' => [1,2,4,5,6,9,10,11],
                  'Jupiter' => [1,2,3,4,7,8,10,11], 'Venus' => [2,5,6,9,10,11], 'Saturn' => [3,5,6,12], 'Lagna' => [1,2,4,5,6,7,9,10,11]],
    'Venus' => ['Sun' => [8,11,12], 'Moon' => [1,2,3,4,5,8,9,11,12], 'Mars' => [3,5,6,9,11,12], 'Mercury' => [3,5,6,9,11],
                'Jupiter' => [5,8,9,10,11], 'Venus' => [1,2,3,4,5,8,9,10,11], 'Saturn' => [3,4,5,8,9,10,11], 'Lagna' => [1,2,3,4,5,8,9,11]],
    'Saturn' => ['Sun' => [1,2,4,7,8,10,11], 'Moon' => [3,6,11], 'Mars' => [3,5,6,10,11,12], 'Mercury' => [6,8,9,10,11,12],
                 'Jupiter' => [5,6,11,12], 'Venus' => [6,11,12], 'Saturn' => [3,5,6,11], 'Lagna' => [1,3,4,6,10,11]],
];

/** Common birth places (lat, lon). Users can also send their own coordinates. */
const BIRTH_PLACES = [
    'Delhi, India' => [28.7041, 77.1025], 'New Delhi, India' => [28.6139, 77.2090], 'Mumbai, Maharashtra' => [19.0760, 72.8777],
    'Kolkata, West Bengal' => [22.5726, 88.3639], 'Chennai, Tamil Nadu' => [13.0827, 80.2707], 'Bengaluru, Karnataka' => [12.9716, 77.5946],
    'Hyderabad, Telangana' => [17.3850, 78.4867], 'Ahmedabad, Gujarat' => [23.0225, 72.5714], 'Pune, Maharashtra' => [18.5204, 73.8567],
    'Jaipur, Rajasthan' => [26.9124, 75.7873], 'Lucknow, Uttar Pradesh' => [26.8467, 80.9462], 'Kanpur, Uttar Pradesh' => [26.4499, 80.3319],
    'Nagpur, Maharashtra' => [21.1458, 79.0882], 'Indore, Madhya Pradesh' => [22.7196, 75.8577], 'Bhopal, Madhya Pradesh' => [23.2599, 77.4126],
    'Patna, Bihar' => [25.5941, 85.1376], 'Vadodara, Gujarat' => [22.3072, 73.1812], 'Surat, Gujarat' => [21.1702, 72.8311],
    'Rajkot, Gujarat' => [22.3039, 70.8022], 'Ludhiana, Punjab' => [30.9010, 75.8573], 'Agra, Uttar Pradesh' => [27.1767, 78.0081],
    'Varanasi, Uttar Pradesh' => [25.3176, 82.9739], 'Prayagraj, Uttar Pradesh' => [25.4358, 81.8463], 'Noida, Uttar Pradesh' => [28.5355, 77.3910],
    'Ghaziabad, Uttar Pradesh' => [28.6692, 77.4538], 'Gurugram, Haryana' => [28.4595, 77.0266], 'Faridabad, Haryana' => [28.4089, 77.3178],
    'Chandigarh, India' => [30.7333, 76.7794], 'Amritsar, Punjab' => [31.6340, 74.8723], 'Dehradun, Uttarakhand' => [30.3165, 78.0322],
    'Haridwar, Uttarakhand' => [29.9457, 78.1642], 'Rishikesh, Uttarakhand' => [30.0869, 78.2676], 'Shimla, Himachal Pradesh' => [31.1048, 77.1734],
    'Jammu, Jammu & Kashmir' => [32.7266, 74.8570], 'Srinagar, Jammu & Kashmir' => [34.0837, 74.7973], 'Udaipur, Rajasthan' => [24.5854, 73.7125],
    'Jodhpur, Rajasthan' => [26.2389, 73.0243], 'Ajmer, Rajasthan' => [26.4499, 74.6399], 'Kota, Rajasthan' => [25.2138, 75.8648],
    'Gwalior, Madhya Pradesh' => [26.2183, 78.1828], 'Jabalpur, Madhya Pradesh' => [23.1815, 79.9864], 'Ujjain, Madhya Pradesh' => [23.1765, 75.7885],
    'Raipur, Chhattisgarh' => [21.2514, 81.6296], 'Ranchi, Jharkhand' => [23.3441, 85.3096], 'Jamshedpur, Jharkhand' => [22.8046, 86.2029],
    'Bhubaneswar, Odisha' => [20.2961, 85.8245], 'Puri, Odisha' => [19.8135, 85.8312], 'Guwahati, Assam' => [26.1445, 91.7362],
    'Siliguri, West Bengal' => [26.7271, 88.3953], 'Visakhapatnam, Andhra Pradesh' => [17.6868, 83.2185], 'Vijayawada, Andhra Pradesh' => [16.5062, 80.6480],
    'Tirupati, Andhra Pradesh' => [13.6288, 79.4192], 'Coimbatore, Tamil Nadu' => [11.0168, 76.9558], 'Madurai, Tamil Nadu' => [9.9252, 78.1198],
    'Kochi, Kerala' => [9.9312, 76.2673], 'Thiruvananthapuram, Kerala' => [8.5241, 76.9366], 'Kozhikode, Kerala' => [11.2588, 75.7804],
    'Mysuru, Karnataka' => [12.2958, 76.6394], 'Mangaluru, Karnataka' => [12.9141, 74.8560], 'Hubballi, Karnataka' => [15.3647, 75.1240],
    'Goa (Panaji), India' => [15.4909, 73.8278], 'Nashik, Maharashtra' => [19.9975, 73.7898], 'Aurangabad, Maharashtra' => [19.8762, 75.3433],
    'Kolhapur, Maharashtra' => [16.7050, 74.2433], 'Thane, Maharashtra' => [19.2183, 72.9781], 'Meerut, Uttar Pradesh' => [28.9845, 77.7064],
    'Bareilly, Uttar Pradesh' => [28.3670, 79.4304], 'Gorakhpur, Uttar Pradesh' => [26.7606, 83.3732], 'Mathura, Uttar Pradesh' => [27.4924, 77.6737],
    'Ayodhya, Uttar Pradesh' => [26.7922, 82.1998], 'Jhansi, Uttar Pradesh' => [25.4484, 78.5685], 'Gaya, Bihar' => [24.7914, 85.0002],
    'Muzaffarpur, Bihar' => [26.1209, 85.3647], 'Bhagalpur, Bihar' => [25.2425, 86.9842], 'Dhanbad, Jharkhand' => [23.7957, 86.4304],
    'Kathmandu, Nepal' => [27.7172, 85.3240], 'Dubai, UAE' => [25.2048, 55.2708], 'London, UK' => [51.5074, -0.1278],
    'New York, USA' => [40.7128, -74.0060], 'Singapore' => [1.3521, 103.8198], 'Toronto, Canada' => [43.6532, -79.3832],
    'Sydney, Australia' => [-33.8688, 151.2093],
];

function h_places(): void
{
    $qText = mb_strtolower(trim((string)($_GET['q'] ?? '')));
    $out = [];
    foreach (BIRTH_PLACES as $name => [$lat, $lon]) {
        if ($qText !== '' && mb_strpos(mb_strtolower($name), $qText) === false) continue;
        $out[] = ['name' => $name, 'lat' => $lat, 'lon' => $lon, 'tz' => kundli_default_tz($lon)];
        if (count($out) >= 20) break;
    }
    json_out(['items' => $out]);
}

/** Rough time-zone guess from longitude when the place is outside India. */
function kundli_default_tz(float $lon): float
{
    if ($lon > 68 && $lon < 98) return 5.5;
    return round($lon / 15 * 2) / 2;
}

/* ================= astronomy ================= */

function norm360(float $x): float
{
    $x = fmod($x, 360.0);
    return $x < 0 ? $x + 360 : $x;
}

function sind(float $x): float { return sin(deg2rad($x)); }
function cosd(float $x): float { return cos(deg2rad($x)); }
function atan2d(float $y, float $x): float { return rad2deg(atan2($y, $x)); }

/** Schlyter day number (0.0 = 2000 Jan 0.0 UT). */
function day_number(int $y, int $m, int $d, float $ut): float
{
    return 367 * $y - intdiv(7 * ($y + intdiv($m + 9, 12)), 4) + intdiv(275 * $m, 9) + $d - 730530 + $ut / 24.0;
}

function kepler(float $M, float $e): float
{
    $E = $M + rad2deg($e * sind($M) * (1 + $e * cosd($M)));
    for ($i = 0; $i < 12; $i++) {
        $dE = ($E - rad2deg($e * sind($E)) - $M) / (1 - $e * cosd($E));
        $E -= $dE;
        if (abs($dE) < 1e-7) break;
    }
    return $E;
}

/** Tropical geocentric ecliptic longitudes of all grahas (degrees). */
function tropical_positions(float $d): array
{
    // Sun
    $w = 282.9404 + 4.70935E-5 * $d;
    $e = 0.016709 - 1.151E-9 * $d;
    $M = norm360(356.0470 + 0.9856002585 * $d);
    $E = kepler($M, $e);
    $xv = cosd($E) - $e;
    $yv = sqrt(1 - $e * $e) * sind($E);
    $vSun = atan2d($yv, $xv);
    $rs = sqrt($xv * $xv + $yv * $yv);
    $lonSun = norm360($vSun + $w);
    $xs = $rs * cosd($lonSun);
    $ys = $rs * sind($lonSun);
    $Ms = $M;
    $Ls = norm360($M + $w);

    $out = ['Sun' => $lonSun];

    // Moon
    $N = 125.1228 - 0.0529538083 * $d;
    $i = 5.1454;
    $w = 318.0634 + 0.1643573223 * $d;
    $a = 60.2666;
    $e = 0.054900;
    $M = norm360(115.3654 + 13.0649929509 * $d);
    $E = kepler($M, $e);
    $xv = $a * (cosd($E) - $e);
    $yv = $a * sqrt(1 - $e * $e) * sind($E);
    $v = atan2d($yv, $xv);
    $r = sqrt($xv * $xv + $yv * $yv);
    $xh = $r * (cosd($N) * cosd($v + $w) - sind($N) * sind($v + $w) * cosd($i));
    $yh = $r * (sind($N) * cosd($v + $w) + cosd($N) * sind($v + $w) * cosd($i));
    $lon = atan2d($yh, $xh);
    $Lm = norm360($N + $w + $M);
    $D = $Lm - $Ls;
    $F = $Lm - $N;
    $lon += -1.274 * sind($M - 2 * $D) + 0.658 * sind(2 * $D) - 0.186 * sind($Ms) - 0.059 * sind(2 * $M - 2 * $D)
        - 0.057 * sind($M - 2 * $D + $Ms) + 0.053 * sind($M + 2 * $D) + 0.046 * sind(2 * $D - $Ms) + 0.041 * sind($M - $Ms)
        - 0.035 * sind($D) - 0.031 * sind($M + $Ms) - 0.015 * sind(2 * $F - 2 * $D) + 0.011 * sind($M - 4 * $D);
    $out['Moon'] = norm360($lon);
    $out['Rahu'] = norm360($N); // mean node
    $out['Ketu'] = norm360($N + 180);

    $elements = [
        'Mercury' => [48.3313, 3.24587E-5, 7.0047, 5.00E-8, 29.1241, 1.01444E-5, 0.387098, 0.205635, 5.59E-10, 168.6562, 4.0923344368],
        'Venus' => [76.6799, 2.46590E-5, 3.3946, 2.75E-8, 54.8910, 1.38374E-5, 0.723330, 0.006773, -1.302E-9, 48.0052, 1.6021302244],
        'Mars' => [49.5574, 2.11081E-5, 1.8497, -1.78E-8, 286.5016, 2.92961E-5, 1.523688, 0.093405, 2.516E-9, 18.6021, 0.5240207766],
        'Jupiter' => [100.4542, 2.76854E-5, 1.3030, -1.557E-7, 273.8777, 1.64505E-5, 5.20256, 0.048498, 4.469E-9, 19.8950, 0.0830853001],
        'Saturn' => [113.6634, 2.38980E-5, 2.4886, -1.081E-7, 339.3939, 2.97661E-5, 9.55475, 0.055546, -9.499E-9, 316.9670, 0.0334442282],
    ];
    $Mj = norm360(19.8950 + 0.0830853001 * $d);
    $Msat = norm360(316.9670 + 0.0334442282 * $d);
    foreach ($elements as $name => [$N0, $N1, $i0, $i1, $w0, $w1, $a, $e0, $e1, $M0, $M1]) {
        $N = $N0 + $N1 * $d;
        $i = $i0 + $i1 * $d;
        $w = $w0 + $w1 * $d;
        $e = $e0 + $e1 * $d;
        $M = norm360($M0 + $M1 * $d);
        $E = kepler($M, $e);
        $xv = $a * (cosd($E) - $e);
        $yv = $a * sqrt(1 - $e * $e) * sind($E);
        $v = atan2d($yv, $xv);
        $r = sqrt($xv * $xv + $yv * $yv);
        $xh = $r * (cosd($N) * cosd($v + $w) - sind($N) * sind($v + $w) * cosd($i));
        $yh = $r * (sind($N) * cosd($v + $w) + cosd($N) * sind($v + $w) * cosd($i));
        $zh = $r * sind($v + $w) * sind($i);
        $lonh = atan2d($yh, $xh);
        $lath = atan2d($zh, sqrt($xh * $xh + $yh * $yh));
        if ($name === 'Jupiter') {
            $lonh += -0.332 * sind(2 * $Mj - 5 * $Msat - 67.6) - 0.056 * sind(2 * $Mj - 2 * $Msat + 21) + 0.042 * sind(3 * $Mj - 5 * $Msat + 21)
                - 0.036 * sind($Mj - 2 * $Msat) + 0.022 * cosd($Mj - $Msat) + 0.023 * sind(2 * $Mj - 3 * $Msat + 52) - 0.016 * sind($Mj - 5 * $Msat - 69);
        } elseif ($name === 'Saturn') {
            $lonh += 0.812 * sind(2 * $Mj - 5 * $Msat - 67.6) - 0.229 * cosd(2 * $Mj - 4 * $Msat - 2) + 0.119 * sind($Mj - 2 * $Msat - 3)
                + 0.046 * sind(2 * $Mj - 6 * $Msat - 69) + 0.014 * sind($Mj - 3 * $Msat + 32);
        }
        $xh = $r * cosd($lonh) * cosd($lath);
        $yh = $r * sind($lonh) * cosd($lath);
        $out[$name] = norm360(atan2d($yh + $ys, $xh + $xs));
    }
    return $out;
}

function lahiri_ayanamsa(float $d): float
{
    return 23.853 + ($d / 365.25) * 0.0139694;
}

function ascendant(float $d, float $lat, float $lon): float
{
    $jd = $d + 2451543.5;
    $gmst = norm360(280.46061837 + 360.98564736629 * ($jd - 2451545.0));
    $ramc = norm360($gmst + $lon);
    $eps = 23.4393 - 3.563E-7 * $d;
    $asc = atan2d(cosd($ramc), -(sind($ramc) * cosd($eps) + tan(deg2rad($lat)) * sind($eps)));
    return norm360($asc);
}

function deg_label(float $lon): string
{
    $inSign = fmod($lon, 30.0);
    $deg = (int)floor($inSign);
    $min = (int)floor(($inSign - $deg) * 60);
    return "{$deg}° " . str_pad((string)$min, 2, '0', STR_PAD_LEFT) . "'";
}

function nakshatra_of(float $lon): array
{
    $span = 360 / 27;
    $idx = (int)floor($lon / $span) % 27;
    $pada = (int)floor(fmod($lon, $span) / ($span / 4)) + 1;
    return [$idx, $pada];
}

/* ================= chart ================= */

/** Full kundli for a birth moment (local date & time with tz offset in hours). */
function compute_kundli(string $date, string $time, float $lat, float $lon, float $tz): array
{
    [$y, $m, $dd] = array_map('intval', explode('-', $date));
    [$hh, $mi] = array_map('intval', explode(':', $time));
    $ut = $hh + $mi / 60 - $tz;
    $d = day_number($y, $m, $dd, $ut);

    $ayan = lahiri_ayanamsa($d);
    $trop = tropical_positions($d);
    $next = tropical_positions($d + 0.5);
    $ascSid = norm360(ascendant($d, $lat, $lon) - $ayan);
    $lagnaSign = (int)floor($ascSid / 30);

    $planets = [];
    foreach (['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu'] as $name) {
        $sid = norm360($trop[$name] - $ayan);
        $sign = (int)floor($sid / 30);
        [$nak, $pada] = nakshatra_of($sid);
        $delta = norm360($next[$name] - $trop[$name] + 180) - 180;
        $planets[] = [
            'name' => $name, 'short' => PLANET_SHORT[$name], 'longitude' => round($sid, 4),
            'sign' => $sign + 1, 'rashi' => RASHIS[$sign][0], 'rashi_hi' => RASHIS[$sign][1],
            'degree' => deg_label($sid), 'nakshatra' => NAKSHATRAS[$nak], 'pada' => $pada,
            'house' => (($sign - $lagnaSign + 12) % 12) + 1,
            'retrograde' => in_array($name, ['Rahu', 'Ketu'], true) ? true : $delta < 0,
            'sign_lord' => SIGN_LORDS[$sign],
        ];
    }
    $byName = array_column($planets, null, 'name');
    $moonSign = $byName['Moon']['sign'] - 1;
    [$lagnaNak, $lagnaPada] = nakshatra_of($ascSid);

    // charts: house => [sign number, planet shorts]
    $chart = function (int $firstSign) use ($planets): array {
        $houses = [];
        for ($h = 1; $h <= 12; $h++) {
            $sign = ($firstSign + $h - 1) % 12;
            $houses[] = ['house' => $h, 'sign' => $sign + 1, 'planets' => array_values(array_map(
                fn($p) => $p['short'], array_filter($planets, fn($p) => $p['sign'] - 1 === $sign)))];
        }
        return $houses;
    };

    $houseDetails = [];
    for ($h = 1; $h <= 12; $h++) {
        $sign = ($lagnaSign + $h - 1) % 12;
        $houseDetails[] = ['house' => $h, 'rashi' => RASHIS[$sign][0], 'rashi_hi' => RASHIS[$sign][1], 'lord' => SIGN_LORDS[$sign]];
    }

    $dashas = vimshottari($byName['Moon']['longitude'], sprintf('%04d-%02d-%02d %02d:%02d:00', $y, $m, $dd, $hh, $mi));
    $now = date('Y-m-d');
    $current = null;
    $nextDasha = null;
    foreach ($dashas as $i => $ds) {
        if ($ds['start'] <= $now && $ds['end'] > $now) {
            $current = $ds;
            $nextDasha = $dashas[$i + 1] ?? null;
        }
    }

    return [
        'ayanamsa' => round($ayan, 4),
        'lagna' => [
            'sign' => $lagnaSign + 1, 'rashi' => RASHIS[$lagnaSign][0], 'rashi_hi' => RASHIS[$lagnaSign][1],
            'degree' => deg_label($ascSid), 'nakshatra' => NAKSHATRAS[$lagnaNak], 'pada' => $lagnaPada, 'lord' => SIGN_LORDS[$lagnaSign],
        ],
        'moon_sign' => ['sign' => $moonSign + 1, 'rashi' => RASHIS[$moonSign][0], 'rashi_hi' => RASHIS[$moonSign][1]],
        'sun_sign' => ['sign' => $byName['Sun']['sign'], 'rashi' => $byName['Sun']['rashi'], 'rashi_hi' => $byName['Sun']['rashi_hi']],
        'nakshatra' => ['name' => $byName['Moon']['nakshatra'], 'pada' => $byName['Moon']['pada']],
        'planets' => $planets,
        'lagna_chart' => $chart($lagnaSign),
        'rashi_chart' => $chart($moonSign),
        'houses' => $houseDetails,
        'ashtakavarga' => ashtakavarga($planets, $lagnaSign),
        'dashas' => $dashas,
        'current_dasha' => $current,
        'next_dasha' => $nextDasha,
        'summary' => kundli_summary($lagnaSign, $moonSign, $byName),
        'predictions' => kundli_predictions($lagnaSign, $moonSign, $byName, $current),
        'remedies' => kundli_remedies($lagnaSign, $byName, $current),
    ];
}

function vimshottari(float $moonLon, string $birth): array
{
    $span = 360 / 27;
    $nak = (int)floor($moonLon / $span);
    $elapsed = fmod($moonLon, $span) / $span;
    $start = (int)($nak % 9);
    $t = strtotime($birth);
    $out = [];
    for ($k = 0; $k < 9; $k++) {
        [$lord, $years] = DASHA_ORDER[($start + $k) % 9];
        $len = $k === 0 ? $years * (1 - $elapsed) : $years;
        $end = $t + (int)round($len * 365.2425 * 86400);
        $out[] = ['lord' => $lord, 'years' => round($len, 1), 'start' => date('Y-m-d', $t), 'end' => date('Y-m-d', $end)];
        $t = $end;
    }
    return $out;
}

function ashtakavarga(array $planets, int $lagnaSign): array
{
    $signOf = ['Lagna' => $lagnaSign];
    foreach ($planets as $p) $signOf[$p['name']] = $p['sign'] - 1;
    $sav = array_fill(0, 12, 0);
    $out = [];
    foreach (ASHTAKAVARGA as $planet => $refs) {
        $bindus = array_fill(0, 12, 0);
        foreach ($refs as $ref => $places) {
            foreach ($places as $pl) $bindus[($signOf[$ref] + $pl - 1) % 12]++;
        }
        foreach ($bindus as $i => $b) $sav[$i] += $b;
        $out[] = ['planet' => $planet, 'score' => $bindus[$signOf[$planet]], 'max' => 8, 'by_sign' => $bindus];
    }
    return ['planets' => $out, 'sarva' => $sav, 'total' => array_sum($sav)];
}

const SIGN_TRAITS = [
    'confident, energetic and independent, with natural leadership and quick decision-making ability',
    'patient, reliable and practical, with a strong love for comfort, beauty and financial security',
    'curious, witty and communicative, quick to learn and adapt to new situations',
    'caring, intuitive and emotionally deep, strongly attached to family and home',
    'generous, proud and creative, with a warm heart and a natural desire to lead and shine',
    'analytical, hardworking and detail-oriented, with a strong sense of service and perfection',
    'balanced, diplomatic and charming, valuing harmony, partnership and fairness',
    'intense, determined and secretive, with great inner strength and transformative power',
    'optimistic, philosophical and freedom-loving, drawn to higher learning and travel',
    'disciplined, ambitious and responsible, building success steadily through patience',
    'innovative, humanitarian and independent-minded, thinking ahead of their time',
    'compassionate, imaginative and spiritual, deeply sensitive to others and to the divine',
];

function kundli_summary(int $lagna, int $moon, array $p): string
{
    return 'Your Lagna is ' . RASHIS[$lagna][0] . ' (' . RASHIS[$lagna][1] . '), which indicates a personality that is ' . SIGN_TRAITS[$lagna] . '. '
        . 'Your Moon is in ' . RASHIS[$moon][0] . ', so emotionally you are ' . SIGN_TRAITS[$moon] . '. '
        . 'Born in ' . $p['Moon']['nakshatra'] . ' nakshatra (pada ' . $p['Moon']['pada'] . '), with the Sun in ' . $p['Sun']['rashi']
        . ' in your ' . ordinal($p['Sun']['house']) . ' house.';
}

function ordinal(int $n): string
{
    return $n . (in_array($n % 100, [11, 12, 13], true) ? 'th' : (['th', 'st', 'nd', 'rd'][$n % 10] ?? 'th'));
}

const HOUSE_AREAS = [1 => 'self and health', 2 => 'wealth and family', 3 => 'courage and communication', 4 => 'home and comforts',
    5 => 'education, creativity and children', 6 => 'work, service and health', 7 => 'marriage and partnerships', 8 => 'transformation and longevity',
    9 => 'fortune, dharma and travel', 10 => 'career and status', 11 => 'gains and friendships', 12 => 'spirituality and expenses'];

function kundli_predictions(int $lagna, int $moon, array $p, ?array $dasha): array
{
    $h = fn($planet) => $p[$planet]['house'];
    $dashaText = $dasha ? "You are running {$dasha['lord']} Mahadasha (till " . date('M Y', strtotime($dasha['end'])) . '). ' : '';
    return [
        ['area' => 'Love & Relationship', 'icon' => 'love',
         'text' => 'Venus in your ' . ordinal($h('Venus')) . ' house shapes your love life around ' . HOUSE_AREAS[$h('Venus')] . '. '
            . 'The 7th house is ruled by ' . SIGN_LORDS[($lagna + 6) % 12] . ', so a partner with ' . strtolower(explode(',', SIGN_TRAITS[($lagna + 6) % 12])[0]) . ' nature suits you.'],
        ['area' => 'Career & Business', 'icon' => 'career',
         'text' => $dashaText . 'Your 10th house lord ' . SIGN_LORDS[($lagna + 9) % 12] . ' and Saturn in the ' . ordinal($h('Saturn'))
            . ' house point to steady growth through ' . HOUSE_AREAS[$h('Saturn')] . '. Jupiter in the ' . ordinal($h('Jupiter')) . ' house supports ' . HOUSE_AREAS[$h('Jupiter')] . '.'],
        ['area' => 'Finance & Wealth', 'icon' => 'finance',
         'text' => 'Your 2nd house lord is ' . SIGN_LORDS[($lagna + 1) % 12] . ' and 11th house lord is ' . SIGN_LORDS[($lagna + 10) % 12]
            . '. Gains come mainly through ' . HOUSE_AREAS[$h(SIGN_LORDS[($lagna + 10) % 12])] . '. Save steadily and avoid speculation in Rahu/Saturn periods.'],
        ['area' => 'Health & Wellbeing', 'icon' => 'health',
         'text' => 'Lagna lord ' . SIGN_LORDS[$lagna] . ' sits in your ' . ordinal($h(SIGN_LORDS[$lagna])) . ' house. Mars in the ' . ordinal($h('Mars'))
            . ' house gives energy for ' . HOUSE_AREAS[$h('Mars')] . '. Regular yoga and a balanced routine keep you strong.'],
    ];
}

const PLANET_REMEDIES = [
    'Sun' => ['Offer water to the Sun every morning', 'Recite Aditya Hridayam on Sundays', 'Ruby (Manik) after consultation'],
    'Moon' => ['Offer milk on a Shivling on Mondays', 'Chant "Om Som Somaya Namah"', 'Natural Pearl (Moti) after consultation'],
    'Mars' => ['Recite Hanuman Chalisa on Tuesdays', 'Donate red lentils', 'Red Coral (Moonga) after consultation'],
    'Mercury' => ['Feed green grass to cows on Wednesdays', 'Chant "Om Budhaya Namah"', 'Emerald (Panna) after consultation'],
    'Jupiter' => ['Offer yellow flowers on Thursdays', 'Respect teachers and elders', 'Yellow Sapphire (Pukhraj) after consultation'],
    'Venus' => ['Worship Goddess Lakshmi on Fridays', 'Donate white sweets', 'Diamond / Opal after consultation'],
    'Saturn' => ['Light a mustard-oil lamp under a Peepal tree on Saturdays', 'Serve the needy', 'Blue Sapphire (Neelam) only after expert advice'],
    'Rahu' => ['Chant "Om Rahave Namah" 108 times', 'Donate blankets', 'Hessonite (Gomed) after consultation'],
    'Ketu' => ['Worship Lord Ganesha', 'Feed stray dogs', "Cat's Eye (Lehsunia) after consultation"],
];

function kundli_remedies(int $lagna, array $p, ?array $dasha): array
{
    $lords = array_unique(array_filter([SIGN_LORDS[$lagna], $dasha['lord'] ?? null]));
    $out = [];
    foreach ($lords as $l) {
        $out[] = ['planet' => $l, 'reason' => $l === SIGN_LORDS[$lagna] ? 'Lagna lord - strengthens health and confidence' : 'Current Mahadasha lord', 'items' => PLANET_REMEDIES[$l]];
    }
    $out[] = ['planet' => 'General', 'reason' => 'For peace and positivity', 'items' => ['Chant the Gayatri Mantra daily', 'Keep a Rudraksha mala for meditation', 'Donate food on your birth day']];
    return $out;
}

/* ================= handlers ================= */

function kundli_public(array $k, bool $full = false): array
{
    $out = [
        'id' => (int)$k['id'], 'name' => $k['name'], 'relation' => $k['relation'] ?? 'other', 'relation_label' => FAMILY_RELATIONS[$k['relation'] ?? 'other'] ?? 'Other',
        'sun_sign' => SIGNS[sun_sign_of($k['birth_date'])] ?? null, 'gender' => $k['gender'], 'birth_date' => $k['birth_date'],
        'birth_time' => substr($k['birth_time'], 0, 5), 'place' => $k['place'], 'lat' => (float)$k['lat'], 'lon' => (float)$k['lon'],
        'tz' => (float)$k['tz_offset'], 'created_at' => iso($k['created_at']),
    ];
    $chart = compute_kundli($k['birth_date'], substr($k['birth_time'], 0, 5), (float)$k['lat'], (float)$k['lon'], (float)$k['tz_offset']);
    if ($full) return $out + ['chart' => $chart];
    return $out + ['lagna' => $chart['lagna']['rashi'], 'moon_sign' => $chart['moon_sign']['rashi'], 'nakshatra' => $chart['nakshatra']['name']];
}

function h_kundlis(): void
{
    $me = app_auth('user');
    $rows = q("SELECT * FROM kundlis WHERE user_id = ? ORDER BY relation = 'self' DESC, id DESC LIMIT 50", [$me['id']])->fetchAll();
    json_out(['items' => array_map('kundli_public', $rows)]);
}

function h_kundli(string $id): void
{
    $me = app_auth('user');
    $k = q('SELECT * FROM kundlis WHERE id = ? AND user_id = ?', [(int)$id, $me['id']])->fetch();
    if (!$k) fail('Kundli not found', 404);
    json_out(kundli_public($k, true));
}

function h_kundli_create(): void
{
    $me = app_auth('user');
    $b = body();
    $name = str_in($b, 'name', 120);
    $date = str_in($b, 'birth_date', 10);
    $time = str_in($b, 'birth_time', 5);
    $place = str_in($b, 'place', 150);
    if (!$name) fail('Please enter the full name');
    if (!$date || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) fail('Please select the date of birth');
    if (!$time || !preg_match('/^\d{2}:\d{2}$/', $time)) $time = '12:00'; // "I don't know exact time"
    if (!$place) fail('Please enter the place of birth');
    $lat = num_in($b, 'lat');
    $lon = num_in($b, 'lon');
    if ($lat === null || $lon === null) {
        $known = BIRTH_PLACES[$place] ?? null;
        if (!$known) fail('Please pick the birth place from the list');
        [$lat, $lon] = $known;
    }
    $tz = num_in($b, 'tz') ?? kundli_default_tz($lon);
    $relation = isset(FAMILY_RELATIONS[$b['relation'] ?? '']) ? $b['relation'] : 'other';
    q('INSERT INTO kundlis (user_id, name, relation, gender, birth_date, birth_time, place, lat, lon, tz_offset) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [$me['id'], $name, $relation, str_in($b, 'gender', 20), $date, $time, $place, $lat, $lon, $tz]);
    $k = q('SELECT * FROM kundlis WHERE id = ?', [(int)db()->lastInsertId()])->fetch();
    json_out(kundli_public($k, true), 201);
}

function h_kundli_delete(string $id): void
{
    $me = app_auth('user');
    q('DELETE FROM kundlis WHERE id = ? AND user_id = ?', [(int)$id, $me['id']]);
    json_out(['ok' => true]);
}
