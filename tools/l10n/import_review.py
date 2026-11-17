#!/usr/bin/env python3
"""Applies a reviewed CSV (the "correction" column) back into the app.

    python3 tools/l10n/import_review.py tools/l10n/review/review_so.csv [--dry-run]

* Only rows with a non-empty correction change anything.
* A correction is refused if it drops or adds a placeholder ({prayer},
  %1$s, ...) or breaks a plural; the script lists those rows and changes
  nothing until they are fixed.
* App text goes to assets/i18n/<lang>.json, notification/widget text to
  tools/l10n/native_strings.json; the Android XML is then regenerated.
After importing, run the tests: flutter test test/l10n_test.dart
"""
import csv
import subprocess
import sys
from pathlib import Path

from review_common import I18N, NATIVE, ROOT, load_json, placeholders, save_json


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    path = Path(sys.argv[1])
    dry = '--dry-run' in sys.argv
    lang = path.stem.replace('review_', '')
    if lang not in ('so', 'om', 'am', 'ar'):
        raise SystemExit(f'Cannot tell the language from the file name {path.name} (expected review_so.csv etc.)')
    app = load_json(I18N / f'{lang}.json')
    native = load_json(NATIVE)
    changed, problems = [], []
    with open(path, newline='', encoding='utf-8-sig') as f:
        for row in csv.DictReader(f):
            key, eng, new = row['key'].strip(), row['english'], (row.get('correction') or '').strip()
            if not new:
                continue
            if placeholders(new) != placeholders(eng):
                problems.append(f'{key}: placeholders {placeholders(eng)} expected, got {placeholders(new)}')
                continue
            if ', plural,' in eng and 'other{' not in new:
                problems.append(f'{key}: plural must keep an other{{...}} case')
                continue
            if key.startswith('native:'):
                k = key[len('native:'):]
                if '#' in k:
                    k, q = k.split('#')
                    native['plurals'][k][lang][q] = new
                else:
                    group = 'widget_descriptions' if k in native['widget_descriptions'] else 'strings'
                    native[group][k][lang] = new
            else:
                if key not in app:
                    problems.append(f'{key}: unknown key')
                    continue
                app[key] = new
            changed.append(key)
    if problems:
        print('Nothing imported. Fix these rows first:')
        print('\n'.join(problems))
        sys.exit(1)
    print(f'{len(changed)} corrections for {lang}' + (' (dry run)' if dry else ''))
    for k in changed:
        print('  ', k)
    if dry or not changed:
        return
    save_json(I18N / f'{lang}.json', app)
    save_json(NATIVE, native)
    subprocess.run([sys.executable, str(ROOT / 'tools' / 'l10n' / 'gen_native.py')], check=True)


if __name__ == '__main__':
    main()
