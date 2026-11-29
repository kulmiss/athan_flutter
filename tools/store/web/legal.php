<?php
/**
 * Salaad: Athan & Qibla — public privacy policy and terms of use.
 *
 * One page, all five app languages. The texts come from texts.json, which
 * tools/store/make_privacy_page.py builds from the app's own language files,
 * so the website always says exactly what the app says.
 *
 *   privacy.php            -> privacy policy, in the visitor's language
 *   privacy.php?lang=so    -> privacy policy in Somali
 *   terms.php?lang=ar      -> terms of use in Arabic
 *
 * Needs PHP 7.4 or newer. No database, no cookies, no tracking.
 */

declare(strict_types=1);

const LANGS = ['en', 'ar', 'so', 'om', 'am'];
const RTL_LANGS = ['ar'];

/** Escape text for HTML. */
function e(string $s): string
{
    return htmlspecialchars($s, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

/** ?lang= first, then the browser's preferred languages, then English. */
function pick_language(): string
{
    $asked = isset($_GET['lang']) ? strtolower(trim((string) $_GET['lang'])) : '';
    if (in_array($asked, LANGS, true)) {
        return $asked;
    }
    $header = strtolower((string) ($_SERVER['HTTP_ACCEPT_LANGUAGE'] ?? ''));
    foreach (explode(',', $header) as $part) {
        $code = substr(trim(explode(';', $part)[0]), 0, 2);
        if (in_array($code, LANGS, true)) {
            return $code;
        }
    }
    return 'en';
}

/** Loads texts.json once. Shows a plain error page if it is missing. */
function load_texts(): array
{
    $file = __DIR__ . '/texts.json';
    $raw = is_readable($file) ? file_get_contents($file) : false;
    $data = $raw === false ? null : json_decode($raw, true);
    if (!is_array($data)) {
        http_response_code(500);
        header('Content-Type: text/plain; charset=utf-8');
        exit('texts.json is missing or broken. Run tools/store/make_privacy_page.py and upload it.');
    }
    return $data;
}

/**
 * Renders the privacy policy or the terms of use.
 *
 * @param string $page 'privacy' or 'terms'
 */
function render_legal_page(string $page): void
{
    $texts = load_texts();
    $app = (string) $texts['appName'];
    $email = (string) $texts['contactEmail'];
    $lang = pick_language();
    $doc = $texts[$page][$lang] ?? $texts[$page]['en'];
    $names = $texts['languageNames'];
    $dir = in_array($lang, RTL_LANGS, true) ? 'rtl' : 'ltr';
    $self = basename($_SERVER['SCRIPT_NAME'] ?? ($page . '.php'));
    $other = $page === 'privacy' ? 'terms' : 'privacy';
    $otherTitle = $texts[$other][$lang]['title'] ?? $texts[$other]['en']['title'];

    header('Content-Type: text/html; charset=utf-8');
    header('Content-Language: ' . $lang);
    header('Cache-Control: public, max-age=3600');
    header('X-Content-Type-Options: nosniff');
    header('Referrer-Policy: no-referrer');
    header("Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:");
    header('Vary: Accept-Language');
    ?>
<!DOCTYPE html>
<html lang="<?= e($lang) ?>" dir="<?= $dir ?>">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title><?= e($doc['title']) ?> · <?= e($app) ?></title>
<meta name="description" content="<?= e($doc['title']) ?> · <?= e($app) ?>">
<?php foreach (LANGS as $l): ?>
<link rel="alternate" hreflang="<?= e($l) ?>" href="<?= e($self . '?lang=' . $l) ?>">
<?php endforeach; ?>
<style>
:root{--bg:#F5F3ED;--ink:#0F172A;--muted:#5C687C;--gold:#A8791D;--gold2:#E3B65D;--navy:#11203A;--line:#E3D9C2;--card:#fff}
@media (prefers-color-scheme:dark){:root{--bg:#0B1220;--ink:#E8ECF3;--muted:#9AA6B8;--gold:#E3B65D;--line:#22314A;--card:#121C2E}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:17px/1.65 system-ui,-apple-system,"Segoe UI",Roboto,"Noto Sans","Noto Sans Arabic","Noto Sans Ethiopic",sans-serif}
main{max-width:780px;margin:0 auto;padding:36px 20px 64px}
header{display:flex;align-items:center;gap:14px}
.mark{flex:none;width:48px;height:48px;border-radius:14px;background:linear-gradient(135deg,#1B3854,#0B1220);display:grid;place-items:center;color:var(--gold2);font-weight:800;font-size:22px;border:2px solid var(--gold2)}
h1{font-size:30px;line-height:1.2;margin:0}
.meta{color:var(--muted);margin:8px 0 22px}
nav.langs{display:flex;flex-wrap:wrap;gap:8px;margin:0 0 26px}
nav.langs a{padding:7px 14px;border-radius:999px;background:var(--card);border:1px solid var(--line);color:var(--ink);text-decoration:none;font-size:15px}
nav.langs a[aria-current]{background:var(--navy);color:var(--gold2);border-color:var(--navy)}
section{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:18px 20px;margin:0 0 14px}
h2{font-size:19px;margin:0 0 6px;color:var(--gold)}
p{margin:0;white-space:pre-line}
footer{margin-top:32px;padding-top:18px;border-top:1px solid var(--line);color:var(--muted);font-size:15px;display:flex;flex-wrap:wrap;gap:6px 18px}
a{color:var(--gold)}
</style>
</head>
<body>
<main>
  <header>
    <div class="mark" aria-hidden="true">S</div>
    <h1><?= e($doc['title']) ?></h1>
  </header>
  <div class="meta"><?= e($app) ?> · <?= e($doc['updated']) ?></div>
  <nav class="langs" aria-label="Language">
<?php foreach (LANGS as $l): ?>
    <a href="<?= e($self . '?lang=' . $l) ?>" lang="<?= e($l) ?>"<?= $l === $lang ? ' aria-current="page"' : '' ?>><?= e($names[$l]) ?></a>
<?php endforeach; ?>
  </nav>
<?php foreach ($doc['sections'] as $s): ?>
  <section>
    <h2><?= e($s['title']) ?></h2>
    <p><?= e($s['body']) ?></p>
  </section>
<?php endforeach; ?>
  <footer>
    <span><?= e($app) ?></span>
    <a href="mailto:<?= e($email) ?>"><?= e($email) ?></a>
    <a href="<?= e($other . '.php?lang=' . $lang) ?>"><?= e($otherTitle) ?></a>
  </footer>
</main>
</body>
</html>
<?php
}
