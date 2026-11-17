#!/usr/bin/env python3
"""Makes the native-speaker review files: tools/l10n/review/review_<lang>.csv

    python3 tools/l10n/export_review.py

Open the CSV in Excel or Google Sheets (UTF-8). Reviewers only fill the
"correction" column, leaving it empty when the translation is fine. Then:

    python3 tools/l10n/import_review.py tools/l10n/review/review_so.csv
"""
import csv

from review_common import COLUMNS, I18N, NATIVE, REVIEW, load_json, notes_for, where


def main():
    en = load_json(I18N / 'en.json')
    native = load_json(NATIVE)
    REVIEW.mkdir(parents=True, exist_ok=True)
    for lang in ['so', 'om', 'am', 'ar']:
        d = load_json(I18N / f'{lang}.json')
        rows = []
        for k in sorted(en):
            if k.startswith('@'):
                continue
            place, shot = where(k)
            rows.append([k, en[k], d[k], '', place, f'screenshots/{lang}/{shot}' if shot else '', notes_for(k, en[k], lang)])
        for group in ('strings', 'widget_descriptions'):
            for k, v in native[group].items():
                place, shot = where(k)
                rows.append([f'native:{k}', v['en'], v[lang], '', place, '', notes_for(k, v['en'], lang)])
        for k, v in native['plurals'].items():
            for q, t in v[lang].items():
                eng = v['en'].get(q, v['en']['other'])
                rows.append([f'native:{k}#{q}', eng, t, '', 'Notifications', '', notes_for(k, eng, lang) + f' Number form "{q}".'])
        path = REVIEW / f'review_{lang}.csv'
        with open(path, 'w', newline='', encoding='utf-8-sig') as f:  # BOM: Excel opens it as UTF-8
            w = csv.writer(f)
            w.writerow(COLUMNS)
            w.writerows(rows)
        print(f'{path.relative_to(REVIEW.parents[2])}: {len(rows)} strings')


if __name__ == '__main__':
    main()
