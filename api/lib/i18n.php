<?php
declare(strict_types=1);

/*
 * App language system.
 *  - UI texts: app_translations (lang, src -> text), managed in admin.
 *  - Optional: Google Cloud Translation key in config.php auto-translates
 *    missing UI texts and admin content (temples, poojas, horoscope ...), cached in DB.
 */

/** Language requested by the app (X-Lang header or ?lang=). */
function want_lang(): string
{
    $l = strtolower(trim((string)($_SERVER['HTTP_X_LANG'] ?? $_GET['lang'] ?? 'en')));
    return preg_match('/^[a-z]{2,3}(-[a-z]{2})?$/', $l) ? $l : 'en';
}

function translate_enabled(): bool
{
    return trim((string)(cfg('google_translate_key') ?? '')) !== '';
}

/**
 * Translates English texts to $lang with DB cache + Google Cloud Translation.
 * Returns texts in the same order; on any failure returns the originals.
 */
function translate_batch(array $texts, string $lang): array
{
    if ($lang === 'en' || !$texts) return $texts;
    $out = $texts;
    $missing = [];
    foreach ($texts as $i => $t) {
        if (!is_string($t) || trim($t) === '') continue;
        $hash = sha1($lang . '|' . $t);
        $cached = q('SELECT text FROM translation_cache WHERE hash = ?', [$hash])->fetchColumn();
        if ($cached !== false) $out[$i] = $cached;
        else $missing[$hash][] = $i;
    }
    if (!$missing || !translate_enabled() || !function_exists('curl_init')) return $out;

    foreach (array_chunk(array_keys($missing), 100) as $chunk) {
        $q = array_map(fn($h) => $texts[$missing[$h][0]], $chunk);
        $ch = curl_init('https://translation.googleapis.com/language/translate/v2?key=' . urlencode((string)cfg('google_translate_key')));
        curl_setopt_array($ch, [
            CURLOPT_POST => true,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => 10,
            CURLOPT_HTTPHEADER => ['Content-Type: application/json'],
            CURLOPT_POSTFIELDS => json_encode(['q' => $q, 'source' => 'en', 'target' => $lang, 'format' => 'text']),
        ]);
        $res = json_decode((string)curl_exec($ch), true);
        curl_close($ch);
        $translated = $res['data']['translations'] ?? null;
        if (!is_array($translated)) {
            error_log('Google translate failed: ' . json_encode($res));
            break;
        }
        foreach ($chunk as $k => $hash) {
            $text = html_entity_decode((string)($translated[$k]['translatedText'] ?? ''), ENT_QUOTES, 'UTF-8');
            if ($text === '') continue;
            q('INSERT IGNORE INTO translation_cache (hash, lang, text) VALUES (?, ?, ?)', [$hash, $lang, $text]);
            foreach ($missing[$hash] as $i) $out[$i] = $text;
        }
    }
    return $out;
}

/** Translates the given fields of a list of rows (only when auto-translation is configured). */
function tr_items(array $items, array $fields, ?string $lang = null): array
{
    $lang = $lang ?? want_lang();
    if ($lang === 'en' || !$items || !translate_enabled()) return $items;
    $refs = [];
    $texts = [];
    foreach ($items as $i => $item) {
        foreach ($fields as $f) {
            if (isset($item[$f]) && is_string($item[$f]) && trim($item[$f]) !== '') {
                $refs[] = [$i, $f];
                $texts[] = $item[$f];
            }
        }
    }
    $done = translate_batch($texts, $lang);
    foreach ($refs as $k => [$i, $f]) $items[$i][$f] = $done[$k];
    return $items;
}

function tr_item(array $item, array $fields): array
{
    return tr_items([$item], $fields)[0];
}

/** GET /app/i18n?lang=hi -> languages + UI strings for that language. */
function h_app_i18n(): void
{
    $lang = want_lang();
    $languages = array_map(fn($l) => ['code' => $l['code'], 'name' => $l['name'], 'native_name' => $l['native_name']],
        q('SELECT * FROM app_languages WHERE is_active = 1 ORDER BY sort_order, id')->fetchAll());

    $strings = [];
    if ($lang !== 'en') {
        foreach (q('SELECT src, text FROM app_translations WHERE lang = ?', [$lang])->fetchAll() as $r) $strings[$r['src']] = $r['text'];

        // Auto-fill texts that have no translation yet (only when a Google key is configured)
        if (translate_enabled()) {
            $missing = array_values(array_filter(
                array_column(q("SELECT src FROM app_translations WHERE lang = 'en'")->fetchAll(), 'src'),
                fn($s) => !isset($strings[$s])
            ));
            if ($missing) {
                $done = translate_batch($missing, $lang);
                foreach ($missing as $i => $src) {
                    if ($done[$i] === $src) continue;
                    q('INSERT IGNORE INTO app_translations (lang, src, text, is_auto) VALUES (?, ?, ?, 1)', [$lang, $src, $done[$i]]);
                    $strings[$src] = $done[$i];
                }
            }
        }
    }
    $version = (string)q('SELECT COALESCE(MAX(updated_at), 0) FROM app_translations WHERE lang = ?', [$lang])->fetchColumn();
    json_out(['lang' => $lang, 'languages' => $languages, 'strings' => (object)$strings, 'version' => $version]);
}

/** Options for the language select in admin (safe if the table is not imported yet). */
function language_options(): array
{
    try {
        $opts = [];
        foreach (q('SELECT code, name, native_name FROM app_languages ORDER BY sort_order, id')->fetchAll() as $l) {
            $opts[$l['code']] = $l['name'] . ' (' . $l['native_name'] . ')';
        }
        return $opts ?: ['en' => 'English'];
    } catch (Throwable $e) {
        return ['en' => 'English', 'hi' => 'Hindi', 'gu' => 'Gujarati'];
    }
}
