#!/usr/bin/env python3
"""Builds the public privacy policy and terms pages from the app's own texts,
so the web page always says exactly what the app says.

    python3 tools/store/make_privacy_page.py

Two outputs, same texts:

1. web/legal/  (PHP website, recommended for kulmiss.com)
   privacy.php, terms.php, legal.php and texts.json (all 5 languages).
   Upload the whole folder; the privacy URL is then for example
   https://kulmiss.com/salaad/privacy.php  (add ?lang=so for Somali).
   The page picks the visitor's language by itself.

2. docs/privacy/ and docs/terms/  (static HTML, for hosts without PHP such as
   GitHub Pages): index.html (English) and ar/so/om/am.html.

Paste the privacy URL into the Play Console (App content -> Privacy policy)
and the store listing. Re-run this script whenever the in-app texts change.
"""
import html
import json
import os
import shutil

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
I18N = os.path.join(ROOT, 'assets', 'i18n')
OUT = os.path.join(ROOT, 'docs')
WEB = os.path.join(ROOT, 'web', 'legal')
TEMPLATES = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'web')

# Shown on the page so people can reach the developer (Play also shows the
# developer email publicly). Change it here if you use another address.
CONTACT_EMAIL = 'info@kulmiss.com'
APP = 'Salaad: Athan & Qibla'
LANGS = ['en', 'ar', 'so', 'om', 'am']
NAMES = {'en': 'English', 'ar': 'العربية', 'so': 'Soomaali', 'om': 'Afaan Oromoo', 'am': 'አማርኛ'}

# Same order as the in-app screens (Settings -> About).
PRIVACY = ['privacy_short', 'privacy_radio', 'privacy_play', 'privacy_firebase', 'privacy_location',
           'privacy_permissions', 'privacy_data', 'privacy_delete', 'privacy_children', 'privacy_rights',
           'privacy_links', 'privacy_changes', 'privacy_contact']
TERMS = ['terms_using', 'terms_free', 'terms_times', 'terms_alarms', 'terms_recordings', 'terms_licences',
         'terms_warranty', 'terms_changes', 'terms_contact']

CSS = """
body{margin:0;background:#F5F3ED;color:#0F172A;font:17px/1.6 system-ui,-apple-system,'Segoe UI',Roboto,'Noto Sans','Noto Sans Arabic','Noto Sans Ethiopic',sans-serif}
main{max-width:760px;margin:0 auto;padding:40px 22px 60px}
header{display:flex;align-items:center;gap:14px;margin-bottom:8px}
.mark{width:44px;height:44px;border-radius:12px;background:#11203A;display:grid;place-items:center;color:#E3B65D;font-weight:700}
h1{font-size:30px;line-height:1.2;margin:0}
.meta{color:#5C687C;margin:6px 0 26px}
h2{font-size:20px;margin:30px 0 6px;color:#11203A}
p{margin:0 0 10px;white-space:pre-line}
nav{margin:0 0 26px;display:flex;flex-wrap:wrap;gap:8px}
nav a{padding:6px 12px;border-radius:999px;background:#fff;border:1px solid #E3D9C2;color:#0F172A;text-decoration:none;font-size:15px}
nav a.on{background:#11203A;color:#E3B65D;border-color:#11203A}
footer{margin-top:40px;padding-top:18px;border-top:1px solid #E3D9C2;color:#5C687C;font-size:15px}
a{color:#A8791D}
"""


def page(lang, d, kind, keys, title_key, updated_key):
    rtl = lang == 'ar'
    title = d[title_key]
    parts = [f'<!DOCTYPE html><html lang="{lang}" dir="{"rtl" if rtl else "ltr"}"><head><meta charset="utf-8">',
             '<meta name="viewport" content="width=device-width,initial-scale=1">',
             f'<title>{html.escape(title)} · {html.escape(APP)}</title><style>{CSS}</style></head><body><main>',
             f'<header><div class="mark">S</div><h1>{html.escape(title)}</h1></header>',
             f'<div class="meta">{html.escape(APP)} · {html.escape(d[updated_key])}</div><nav>']
    for l in LANGS:
        href = 'index.html' if l == 'en' else f'{l}.html'
        parts.append(f'<a href="{href}" class="{"on" if l == lang else ""}">{NAMES[l]}</a>')
    parts.append('</nav>')
    for k in keys:
        parts.append(f'<h2>{html.escape(d[k])}</h2><p>{html.escape(d[k + "_body"])}</p>')
    parts.append(f'<footer>{html.escape(APP)} · <a href="mailto:{CONTACT_EMAIL}">{CONTACT_EMAIL}</a></footer>')
    parts.append('</main></body></html>\n')
    return ''.join(parts)


def write_web():
    """texts.json for the PHP pages, plus the PHP files themselves."""
    data = {'appName': APP, 'contactEmail': CONTACT_EMAIL, 'languageNames': NAMES, 'privacy': {}, 'terms': {}}
    for lang in LANGS:
        d = json.load(open(os.path.join(I18N, f'{lang}.json'), encoding='utf-8'))
        for kind, keys, title_key, updated_key in [
            ('privacy', PRIVACY, 'about_privacy', 'privacy_updated'),
            ('terms', TERMS, 'about_terms', 'terms_updated'),
        ]:
            data[kind][lang] = {
                'title': d[title_key],
                'updated': d[updated_key],
                'sections': [{'title': d[k], 'body': d[k + '_body']} for k in keys],
            }
    os.makedirs(WEB, exist_ok=True)
    with open(os.path.join(WEB, 'texts.json'), 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write('\n')
    for name in ['legal.php', 'privacy.php', 'terms.php']:
        shutil.copyfile(os.path.join(TEMPLATES, name), os.path.join(WEB, name))
    print('web/legal/ (privacy.php, terms.php, legal.php, texts.json)')


def main():
    for kind, keys, title_key, updated_key in [
        ('privacy', PRIVACY, 'about_privacy', 'privacy_updated'),
        ('terms', TERMS, 'about_terms', 'terms_updated'),
    ]:
        os.makedirs(os.path.join(OUT, kind), exist_ok=True)
        for lang in LANGS:
            d = json.load(open(os.path.join(I18N, f'{lang}.json'), encoding='utf-8'))
            missing = [k for k in keys + [k + '_body' for k in keys] if k not in d]
            assert not missing, (lang, missing)
            name = 'index.html' if lang == 'en' else f'{lang}.html'
            with open(os.path.join(OUT, kind, name), 'w', encoding='utf-8') as f:
                f.write(page(lang, d, kind, keys, title_key, updated_key))
            print(f'docs/{kind}/{name}')
    write_web()


if __name__ == '__main__':
    main()
