"""Shared helpers for the native-speaker review files."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
I18N = ROOT / 'assets' / 'i18n'
NATIVE = ROOT / 'tools' / 'l10n' / 'native_strings.json'
REVIEW = ROOT / 'tools' / 'l10n' / 'review'
COLUMNS = ['key', 'english', 'translation', 'correction', 'where it appears', 'screenshot', 'notes']

# Key prefix -> (where it appears, screenshot file in review/screenshots/<lang>/)
SCREENS = [
    ('lang_', 'Language picker (first start) and Settings > Language', '../all/00_language_picker.png'),
    ('onb_', 'Onboarding (first start)', '01_onboarding.png'),
    ('nav_', 'Bottom bar', '02_home.png'),
    ('home_', 'Home', '02_home.png'), ('hero_', 'Home, top', '02_home.png'), ('greet_', 'Home, greeting', '02_home.png'),
    ('next_', 'Home, next prayer', '02_home.png'), ('view_', 'Home, prayer list views', '02_home.png'),
    ('list_', 'Home, prayer list', '02_home.png'), ('radio_', 'Home, Quran Radio card', '02_home.png'),
    ('daily_', 'Home, Ayah and Dua cards', '03_home_ayah_dua.png'),
    ('qibla_', 'Qibla', '04_qibla.png'), ('compass_', 'Qibla compass and Home shortcut', '04_qibla.png'),
    ('athan_', 'Settings > Athan', '06_athan.png'), ('region_', 'Settings > Athan (recording country)', '06_athan.png'),
    ('mode_', 'Settings > Athan (alert type)', '06_athan.png'),
    ('method_', 'Settings > Prayer times > Calculation method', '07_prayer_times.png'),
    ('tt_', 'Monthly timetable', '12_timetable.png'),
    ('rel_', 'Settings > Reliability', '14_reliability.png'),
    ('tile_', 'Settings > Appearance (widget colours)', '15_appearance.png'),
    ('about_', 'Settings > About', '16_about.png'), ('credits_', 'Settings > About > Credits', '16_about.png'),
    ('privacy_', 'Settings > About > Privacy policy', '16_about.png'), ('terms_', 'Settings > About > Terms', '16_about.png'),
    ('loc_', 'Choose location sheet', '05_settings.png'), ('shell_', 'Pop-up messages', '02_home.png'),
    ('set_', 'Settings', '05_settings.png'),
    ('prayer_', 'Prayer names (everywhere)', '02_home.png'), ('hijri_', 'Hijri date (Home, Settings, widgets)', '02_home.png'),
    ('day_', 'Dates (everywhere)', '02_home.png'), ('month_', 'Dates (everywhere)', '12_timetable.png'),
    ('date_', 'Date format', '02_home.png'), ('time_', 'Time format', '02_home.png'),
    ('dur_', 'Durations ("1 h 5 min")', '02_home.png'), ('rel_in', 'Relative time', '02_home.png'),
    ('common_', 'Buttons and words used on many screens', '05_settings.png'),
    ('n_ch_', 'Android > App info > Notifications (category names)', ''),
    ('n_', 'Notifications', ''), ('w_', 'Home-screen widgets', ''), ('rw_', 'Quran Radio widget', ''),
    ('widget_', 'Widget picker (long-press the home screen > Widgets)', ''),
]

PRAYER_NOTES = {
    'so': {'prayer_fajr': 'Chosen "Subax": the everyday Somali name (owner\'s example "Subax/Fajr").',
           'prayer_sunrise': '"Qorrax-soo-bax" (sunrise). Not a prayer; shown in the list.',
           'prayer_dhuhr': 'Somali spelling "Duhur".', 'prayer_asr': 'Somali spelling "Casar".',
           'prayer_maghrib': 'Somali spelling "Maqrib".', 'prayer_isha': 'Somali spelling "Cishe".'},
    'om': {'prayer_fajr': '"Subii": the name Oromo Muslims use (from Arabic Subh). Please confirm.',
           'prayer_sunrise': '"Ba\'a aduu" = sunrise. Please confirm.',
           'prayer_dhuhr': '"Zuhrii", Arabic-based. Alternatives heard: Zuhuraa, Duhrii. Please confirm.',
           'prayer_asr': '"Asrii", Arabic-based. Please confirm.', 'prayer_maghrib': '"Maghriba". Alternative: Magriba. Please confirm.',
           'prayer_isha': '"Ishaa". Please confirm.'},
    'am': {'prayer_fajr': 'ሱብሒ (Subhi): name used by Ethiopian Muslims for Fajr. Alternative: ፈጅር. Please confirm.',
           'prayer_sunrise': 'ፀሐይ መውጫ = sunrise. Please confirm.',
           'prayer_dhuhr': 'ዙህር (Zuhr). Alternative spelling: ዙሁር. Please confirm.',
           'prayer_asr': 'ዐስር (Asr). Alternative spelling: አስር. Please confirm.',
           'prayer_maghrib': 'መግሪብ (Maghrib). Please confirm.', 'prayer_isha': 'ዒሻእ (Isha). Alternative spelling: ኢሻ. Please confirm.'},
    'ar': {k: 'Standard Arabic prayer name.' for k in ['prayer_fajr', 'prayer_sunrise', 'prayer_dhuhr', 'prayer_asr', 'prayer_maghrib', 'prayer_isha']},
}


def where(key):
    for prefix, place, shot in SCREENS:
        if key.startswith(prefix):
            return place, shot
    return 'Several screens', ''


def placeholders(s):
    return sorted(set(re.findall(r'(?<!one)(?<!two)(?<!few)(?<!many)(?<!zero)(?<!other)(?<!=\d)\{(\w+)\s*[,}]', s)
                      + re.findall(r'%\d\$s', s)))


def notes_for(key, english, lang):
    n = []
    if key in PRAYER_NOTES.get(lang, {}):
        n.append(PRAYER_NOTES[lang][key])
    ph = placeholders(english)
    if ph:
        n.append('Keep exactly: ' + ' '.join(p if p.startswith('%') else '{' + p + '}' for p in ph))
    if ', plural,' in english:
        n.append('Number form: keep the "one{...} other{...}" structure; # is the number.')
    if english.isupper():
        n.append('Shown in capitals.')
    return ' '.join(n)


def load_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8'))


def save_json(path, data):
    Path(path).write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
