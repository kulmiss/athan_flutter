# Salaad: Athan & Qibla

| | |
| --- | --- |
| **Play Store name** | Salaad: Athan & Qibla |
| **Launcher name** | Salaad (`res/values/strings.xml` → `app_name`) |
| **Package (applicationId)** | `com.kulmis.salaad`, permanent once uploaded |
| **Dart package / Kotlin package / namespace** | `salaad` / `com.kulmis.salaad` / `com.kulmis.salaad` (one name everywhere) |

> Why not "Athan Pro": that name belongs to an existing app by Quanticapps
> (`com.quanticapps.athan`), so it would risk rejection for impersonation.

An offline-first prayer times and Athan app for Android. Flutter for the UI, a thin native
Kotlin layer for everything that must work in the background. Prayer times, the Athan,
widgets and Qibla never need the internet; only the optional **Quran Radio** streams online.

---

## Contents

1. [Quick start](#quick-start)
2. [Features](#features)
3. [Languages](#languages)
4. [Ayah and Dua of the Day](#ayah-and-dua-of-the-day)
5. [Basmalah screen](#basmalah-screen)
6. [Design](#design)
7. [Athan audio](#athan-audio)
8. [Quran Radio](#quran-radio)
9. [Home-screen widgets](#home-screen-widgets)
10. [Reliability: why the Athan always sounds](#reliability-why-the-athan-always-sounds)
11. [Performance and low-end phones](#performance-and-low-end-phones)
12. [Updates and ratings (Google Play)](#updates-and-ratings-google-play)
13. [Firebase: crash reports, statistics, announcements](#firebase-crash-reports-statistics-announcements)
14. [Security and privacy](#security-and-privacy)
15. [Project structure](#project-structure)
16. [Accuracy](#accuracy)
17. [Icons](#icons)
18. [Google Play checklist](#google-play-checklist)
19. [Website](#website)

---

## Quick start

From the project folder (`C:\Users\faadi\StudioProjects\salaad` once renamed):

```powershell
flutter pub get
dart run flutter_launcher_icons   # launcher, adaptive and themed icons
flutter analyze                   # must report "No issues found!"
flutter test                      # 400+ tests: accuracy, defaults, Qibla, Play rules, guards
flutter run                       # debug on a phone
flutter run --release             # fast build, closest to what users get

# Native (Kotlin) tests: engine vs reference + alarm rules
cd android; .\gradlew :app:testDebugUnitTest; cd ..

# Release for testing on phones (one APK per CPU type, smallest)
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
# Release for Google Play (needs android/key.properties)
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

Budget phones (Tecno, Infinix, itel, Samsung A, Redmi) are almost all
`app-arm64-v8a-release.apk`; very old or Android Go phones may need
`app-armeabi-v7a-release.apk`. Keep `build/symbols` for reading crash stack traces.

> **When to rebuild fully.** Changes in `lib/` (Dart) load with **R** (hot restart).
> Changes in `android/` (Kotlin, widgets, sounds) need you to stop the app and run
> `flutter run` again.

If a package version can't be resolved: `flutter pub upgrade --major-versions`.

> **Flutter version.** Built with Flutter 3.47.7 (also checked on 3.50). From Flutter 3.47,
> `package:flutter/material.dart` is marked as moving to the separate `material_ui` package.
> Each such import has a one-line `// ignore: deprecated_member_use` so the analyzer stays at
> zero issues. To move later: `dart fix --apply --code=migrate_design_widgets`, then retest.

---

## Features

| Area | What it does |
| --- | --- |
| **Home** | Location and date bar (Gregorian date, and the Hijri date with its year, e.g. "17 Jumada al-Ula 1448 AH"); the sun (or moon at night) travelling along the day's arc with a large live countdown; a **Today** row of equal prayer cards (icon, name, Arabic, time; the next one tinted gold with a countdown badge, passed ones dimmed; opens scrolled to the next prayer); 2×2 tiles with live info (Qibla bearing, the next prayer's Athan, the month, Silent on/off); the **Quran Radio** card; the **Ayah of the Day** and **Dua of the Day** cards. The previous design is saved in `backup/home_ui_2026-11-08/`. |
| **Athan page** | A one-line summary ("The Athan plays for 4 of 5 prayers"), then one card per prayer: icon, name, Arabic, time and "in 1h 24m" (the next prayer is outlined in gold); a coloured **Athan / Notify / Off** choice (Off dims the card); and that prayer's muezzin with ▶ to listen. Tapping the muezzin opens a sheet with Full / Short, the voices (tap to choose, ▶ to listen; Fajr recordings first for Fajr), **Apply to all** (Fajr gets the matching Fajr recording) and **Done**. Sunrise has a compact card. Previews play inside the app with **no notification** (`alarm/PreviewPlayer.kt`). Older designs are in `backup/`. |
| **Stop with volume buttons** | While an Athan plays, pressing volume up or down fades it out over 1.5 s and stops it. Works on the lock screen. |
| **Qibla** | True north (magnetic declination from your location), fused rotation-vector sensor on phones with a gyroscope; accelerometer + magnetometer on phones without one (Tecno, Infinix, itel and other budget phones list a rotation vector that is often a stub), and also when the rotation vector stays silent for 1.5 s (`CompassSource` in `HeadingStreamHandler.kt`, `CompassSourceTest.kt`). If no reading arrives within 5 s, the sun guide takes over. Diagnostics shows which sensors are used ("Qibla compass"), tilt-proof heading, a red warning when a magnet or metal distorts the compass, and the figure-8 calibration hint. **No compass sensor** (common on budget phones): a friendly dialog the first time the Qibla page opens in each app run (gently swinging compass, why the dial can't turn, "Use the sun guide"; `no_compass_dialog.dart`, tested in `no_compass_dialog_test.dart`), then a still dial with North at the top and the Kaaba at the Qibla bearing, plus "Face the sun, then turn 120° left" (sun position from the clock and location; at night, degrees from North). A clean dial with the Kaaba on the rim and a ±3° target zone; the middle shows "Turn right 24°" or a green check with "Facing the Qibla" (with a gentle vibration). The dial glides at the screen's frame rate (readings set a target, a ticker eases toward it and stops when still). Direction and distance to Makkah sit below; a calibration hint appears only when the compass needs it. Tap the city to change it. |
| **Monthly timetable** | Opened from the Month quick action or Settings. Cached offline for 2 months. |
| **Default Athan** | **Nasser Al-Qatami, short** (the first two takbeers, about 13 s) for every prayer, shown at the top of the Short list with a *Default* tag. A saved "default" or a missing file also plays it (`AthanSound.defaultId` in Dart, `Sounds.DEFAULT` in Kotlin). |
| **Athan volume and fade-in** | On the Athan page: a volume slider (10–100% of the phone's alarm volume, previews play at that level) and **Fade in**, which starts the Athan softly and rises to your volume over a quarter of the recording (about 3 s for a short Athan, at most 10 s for a full one). **Defaults: 80% volume, fade-in on.** The volume-button fade-out still works. |
| **Ramadan** | Settings → Ramadan: **Automatic** (Hijri month 9), **Always** or **Off**. A **Suhoor reminder** 15–90 minutes before Imsak (Imsak = Fajr − 10 min) and an **Iftar alert** at Maghrib (no du'a text until you supply one). During Ramadan the home screen shows "Ramadan · Day 12" with Suhoor-ends and Iftar times. |
| **Hijri calendar** | Settings → Prayer times → Hijri date: move the Hijri date up to 3 days earlier or later to match local moon sighting, with a live preview and "Reset to calculated date". It applies everywhere: home, Ramadan alerts, longer Isha in Ramadan, widgets, the sticky notification and the timetable. |
| **Quran Radio** | A home card with live 24/7 recitation (Mishary Alafasy by default, 11 reciters to choose from). Plays in the background with a Stop button in its notification, pauses itself for the Athan and resumes after. See [Quran Radio](#quran-radio). |
| **Auto-silent** | Silences the phone during prayer and restores it safely afterwards. |
| **Travel mode** | Updates your location when you move to a new city, without using GPS. |
| **Ayah and Dua of the Day** | Two cards on the home page, from the Qur'an only: Arabic from Tanzil and meanings from QuranEnc.com, both verbatim. Share as image, copy, bookmark, tap to expand. See [Ayah and Dua of the Day](#ayah-and-dua-of-the-day). |
| **Languages** | English, العربية, Soomaali, Afaan Oromoo, አማርኛ. Picked on first start, changed any time in Settings, switched instantly in place. See [Languages](#languages). |
| **Updates and ratings** | Google Play's in-app update (downloads in the background, then "Restart") and its rating window (only for regular users whose Athan works). "Rate Salaad" in Settings → About. See [Updates and ratings](#updates-and-ratings-google-play). |
| **Firebase** | Crash reports (Crashlytics), usage statistics (Analytics) and announcements (Cloud Messaging), each with its own switch in **Settings → Privacy & data**. On by default. See [Firebase](#firebase-crash-reports-statistics-announcements). |
| **Onboarding** | Animated 5-page walkthrough. Location is asked only on the step that needs it; right after it (GPS allowed, refused, or a city chosen), Android's notification permission is asked by itself, once, unless it is already allowed (`onboarding_notifications_test.dart`). |
| **Settings** | Flat: every row opens one page, with nothing deeper. Under a summary card (location and method, with an icon-only reliability badge: a green shield when every item on the Reliability page is on (permissions, Do Not Disturb access when full silence is used, Maximum reliability, Keep the Athan running), a gold warning shield otherwise; tap it for Reliability. The home banner only warns about the 3 permissions): **Most used** — *Appearance & widgets* (theme, clock, haptics, performance, widget colours), *Athan*, *Prayer times* (method, Asr, fine-tune, Hijri date correction), *Reminders & notification* (reminder before prayer, play on silent, sticky notification), *Silent during prayer*; **More** — *Language*, *Ayah & Dua of the Day* (show/hide, saved verses), *Privacy & data* (crash reports, usage statistics, announcements), *Monthly timetable*, *Ramadan*, *Reliability*, *About* (about, plus fold-out privacy policy, terms and recording credits). The monthly timetable also opens from the home screen's Month tile. |
| **Appearance** | Light/dark/system theme, 24-hour clock, haptics, Performance (Auto/Lite/Full). Widget colours are under **Widgets**. |

**Default method by region** (until the user picks one in Settings → Prayer times):
**Muslim World League** (Fajr 18°, Isha 17°) for Somalia (incl. Somaliland), Ethiopia,
Djibouti, Kenya, Uganda, Tanzania, Rwanda and Burundi, matching most published timetables
there. Elsewhere the local convention: Yemen and Saudi Umm al-Qura, UAE Dubai, Sudan and
Egypt Egyptian, USA/Canada ISNA, UK and Europe MWL. Asr defaults to Shafi'i (standard).
**Cities:** 181 offline, including every Somali regional capital and diaspora hub. Search
understands Somali spellings (*Muqdisho, Hargeysa, Boosaaso, Burco, Laascaanood,
Gaalkacyo, Kismaayo, Baydhabo, Jabuuti*) and "Somaliland" / "Puntland".

**Asr:** Standard (shadow = object length) or Hanafi (twice its length, about an hour later), chosen in Settings → Prayer times. Both the app and the native alarm engine use it.

## Languages

English, Arabic (العربية), Somali (Soomaali), Afaan Oromo (Afaan Oromoo) and Amharic (አማርኛ).

**For users**
- **First start:** the first screen lists every language in its own script, each with a flag and a welcome line
  (all rows aligned to the same side; Arabic still reads right-to-left). The phone's language is pre-selected if it
  is one of the five, otherwise English. The same list is in Settings → Language. Order: English, العربية,
  Soomaali, አማርኛ, Afaan Oromoo (`languageOrder` in `language_screen.dart`).
- **Picking a language:** one tap switches the whole app, then onboarding continues in that language. The picker is
  shown once.
- **Changing it later:** Settings → Language, or *Use phone language*. Arabic also offers Western (0123, the
  default) or Arabic-Indic (٠١٢٣) digits.
- **Instant switch:** nothing restarts, and nothing pops or reloads. The same screen, scroll position, open sheet,
  text field, countdown and compass stay as they are; only the text changes. Arabic flips to right-to-left in the
  same frame.
  - Measured: **4 ms** to load and switch on the test machine (test `lang_switch_test.dart`, limit 100 ms).
- **Android side:** it follows at the same moment.
  - All five languages are always installed: the app bundle is **not split by language**
    (`bundle { language { enableSplit = false } }` in `android/app/build.gradle.kts`). With Play's default split, a
    phone in English only got the English pack, so notifications and widgets stayed English when the app was set to
    Somali or Arabic (checked with bundletool, Dec 2026; costs about 180 KB). Test: `play_policy_test.dart`.
  - Notification texts and channel names change.
  - The next-prayer notification and the radio notification are re-posted.
  - Widgets are refreshed.
  - Every notification built later (Athan, reminders, Suhoor, Iftar) uses the new language.

**How it works**
- **Strings:** `assets/i18n/<lang>.json`. ICU messages: `{prayer}` placeholders and plurals with real CLDR rules
  (Arabic zero/one/two/few/many, Amharic 0–1 = one).
- **Loader:** `lib/l10n/tr.dart`, `tr('key', {...})`. Only the chosen language is loaded (one small JSON, about 1 ms
  to parse). `lib/l10n/lang.dart` does the in-place switch: it marks every element for rebuild, keeping all state.
  - `MaterialApp.builder` sets the text direction.
  - Layouts use start/end padding and alignment, so they mirror in Arabic.
- **Native:** `android/app/src/main/res/values-{ar,so,om,am}/strings_l10n.xml`, generated by
  `tools/l10n/gen_native.py` from `tools/l10n/native_strings.json`. Prayer, month and Hijri names come from the app's
  JSON, so both sides match.
  - Kotlin reads the language the app chose, not the phone's: `L10n.kt`.
    It overrides only the language, and rebuilds its cached text if Android ever resets it, so widgets
    and notifications stay in that language on every later refresh (`L10nCacheTest.kt`).
- **Fonts:**
  - Noto Sans Ethiopic is bundled and loaded only when Amharic is used or the language list opens (no flash of
  boxes).
  - Android's own fonts cover Arabic.
  - Amiri Quran is used for the Qur'an text.
- **Never translated:** Qur'an, du'as, the Athan, hadith, dhikr, and the reciters' names. A guard test fails if
  Arabic religious text appears in code.

**Review by native speakers.** The Somali, Oromo, Amharic and Arabic files are AI drafts, marked
`"@@status": "needs native review"`.

1. **Give the reviewer two things:**
   - `tools/l10n/review/review_<lang>.csv`: key, English, translation, an empty **correction** column, where it
     appears, a screenshot file and notes.
   - `tools/l10n/review/screenshots/<lang>/`: every screen, 360 px wide.
2. **Import their corrections:** run `python3 tools/l10n/import_review.py tools/l10n/review/review_so.csv`. It
   refuses rows that lose a placeholder.
3. **Remake the CSVs:** run `python3 tools/l10n/export_review.py`.
4. **Words and prayer names:** see `tools/l10n/GLOSSARY.md` (key words, prayer-name choices and the reasons, open
   questions).

**Tests**
- `l10n_test.dart`:
  - every key in every language, with no empty strings;
  - placeholders kept, plurals valid;
  - no English left behind;
  - native strings in every language;
  - digits, dates and the Arabic prayer-name rule.
- `lang_switch_test.dart`:
  - the picker is shown once;
  - a switch keeps the route, scroll position, dialog and text field;
  - RTL ↔ LTR switching works;
  - the choice survives a restart;
  - the native config carries the language.
- `screens_test.dart`: every screen, in every language, at 360 px and 130% text, with real fonts. It fails on any
  overflow and writes the review screenshots:

  ```
  SALAAD_SHOTS=tools/l10n/review/screenshots flutter test test/screens_test.dart
  ```

**Cost:** about +350 KB to the app download.
- Ethiopic font: 156 KB compressed.
- Amiri Quran font: 78 KB.
- Five language files: about 45 KB.
- Verses: 51 KB.

Start-up adds one JSON read and parse before the first frame: 0.4–0.8 ms on a laptop, roughly 2–5 ms on a budget
phone. Memory holds one language (about 520 strings). Measure on your phone with Settings → About → tap the version
7 times → Diagnostics (cold start).

---

## Ayah and Dua of the Day

Two separate cards on the home page:
- **Ayah of the Day:** emerald.
- **Dua of the Day:** gold, using only du'as that are in the Qur'an.

**Text.** Nothing is written by AI or by hand.
- **Arabic:** Tanzil Quran Text (Uthmani), verbatim (CC BY 3.0). Its copyright block is stored with the data.
- **Meanings:** from QuranEnc.com, verbatim.

| Language | Meaning from QuranEnc.com |
|---|---|
| English | Saheeh International |
| Somali | Abdullah Hasan Yaqoub |
| Afaan Oromo | Rowwad Translation Center |
| Amharic | Africa Academy |
| Arabic | the Qur'an text only (no meaning line) |

Credits are in Settings → About → Credits and on every card. There are no ads anywhere.

**Lists.** `tools/verse_lists.md`, references only, approved by the owner (59 ayat, 44 du'as) and kept for the
imam to check. To change a list, edit that file, then:

```
python3 tools/quran/fetch_verses.py            # download and bundle assets/data/daily_verses.json
python3 tools/quran/fetch_verses.py --verify   # download again, compare every character, fail on any difference
```

`--verify` also reports a newer QuranEnc version, so the meanings can be kept up to date.

**Daily pick.**
- Everyone sees the same card on the same day, offline.
- Each list is walked with a stride coprime to its length, so every card appears once before any card repeats.

**Card.**
- Arabic in Amiri Quran, large and centred; ayah-end markers between ayat of a range (display only).
- The meaning in the app language, falling back to English.
- Surah name and number:ayah.
- A source line.
- Buttons: share as image, copy, bookmark (Settings → Ayah & Dua → Saved verses).
- Long texts collapse; tap to expand (footnotes then show).
- Hide both cards in Settings → Ayah & Dua of the Day.
- Tested in all languages at 360 px and up to 2× text.

**What's off.** The Daily home-screen widget is still off, because it uses the old format.

---

## Basmalah screen

A short, calm Basmalah screen before the home screen (the calligraphy artwork, not AI text).

| When | What happens |
| --- | --- |
| **First install** | After the walkthrough, the Basmalah fades in for about 2.6 s, then home appears. Shown **once**. |
| **Every open (optional)** | Settings → Appearance → **Show Basmalah when the app opens**. **Off** by default. At most 1.4 s. |
| **Tap** | Skips it at once. |

- **Never delays the Athan.** It is only a layer over the home screen inside the app. Alarms, notifications and widgets run in Android and don't wait for it.
- **Artwork:** public-domain Thuluth calligraphy by Abdelghani AZZI (Wikimedia Commons). Drawn as a vector in the theme colour: dark ink in light mode, gold in dark mode, no white box. See [CREDITS.md](CREDITS.md).
- **Text:** the screen-reader label (and a fallback if the artwork can't load) is Qur'an 1:1 copied exactly from Tanzil, like the Ayah card.
- **Meaning line:** QuranEnc's meaning of 1:1, copied exactly, for English, Afaan Oromoo and Amharic. None for Arabic; none for Somali because QuranEnc's Somali file has English text for 1:1 (see `QUESTIONS.md` #13).
- **Fits every screen:** small phones (360 px), big phones, tablets, portrait and landscape.
- **Reduce motion:** with Android's "Remove animations" on, it appears without fading.
- **Size:** about 32 KB (15 KB compressed). Works offline.

Files: `lib/features/onboarding/basmalah_screen.dart`, `lib/data/basmalah.dart`, `assets/data/basmalah_art.json`.
To rebuild the artwork: `python3 tools/basmalah/make_basmalah_art.py --check`.
Tests: `test/basmalah_test.dart`.

---

## Design

One calm style across every screen, in light and dark:

- **Surfaces:** flat cards in the theme's card colour with a thin border, rounded 20 to 26 px.
- **Bottom bar:** its own raised surface (white in light mode, a lifted navy in dark), rounded 24 px top corners, a hairline top border and a soft upward shadow, so it never blends into the page. The selected tab is gold.
- **Accent:** gold, used sparingly: the next prayer, selections, the progress bar. Selected items get a soft gold tint with gold text (prayer pills, switches, chips, segmented buttons).
- **Labels:** small, bold, muted uppercase group labels ("PRAYERS", "ALERT"). Page titles are bold.
- **Icons:** tinted rounded squares in lists (Settings, reliability), round buttons for actions (home shortcuts, preview play, month arrows).
- **Headers:** the home countdown card and the Athan page's prayer card share one fixed look that never changes colour.

Shared styling lives in `core/theme/app_theme.dart` (theme, segmented buttons, chips, buttons) and `core/ui/widgets.dart` (`SoftCard`, `SectionLabel`).

### Accessibility

- Every icon-only button has a name for TalkBack (its tooltip). The minute − / + buttons in
  Settings read "Fajr −1 minute" / "Fajr +1 minute", built from texts that are already translated.
- `test/a11y_buttons_test.dart` opens Home, Qibla, Settings and every Settings page, scrolls each,
  and fails on any icon button without a name.

---

## Athan audio

All recordings live in `android/app/src/main/res/raw/` as mono Opus `.ogg` files. Titles,
regions, durations and licences are in `assets/data/athans.json`.

| Files | What they are |
| --- | --- |
| `athan_<name>.ogg` | Full Athans (29). A name containing `fajr` is a Fajr version. |
| `athan_short_<name>.ogg` | Short Athans (24): the first two takbeers only (8 to 26 s), clipped from the full ones. |

**Adding a recording:** drop `athan_<name>.ogg` into `res/raw` and add an entry to
`athans.json` for a proper title and credit. It appears in the app automatically.

**Remaking the short Athans** (after adding or changing full recordings):

```powershell
python tools/make_short_athans.py   # needs Python 3, numpy and ffmpeg
```

The script finds the breath after the first two takbeers, cuts there, fades out and
updates `athans.json`. Listen to the results: if a reciter's cut is off, set a manual cut
time in `CUT_OVERRIDES` at the top of the script and run it again.

**Licences:** only the 5 Doha recordings are clearly public domain. Check the `licence`
field of every other recording before publishing. Short versions carry the same licence as
the recording they were clipped from. Credits are shown in the app under **Settings → Recording
credits & licences**.

**How the volume-button stop works:** during a real or test Athan (not previews),
`AthanService` registers a media session with a remote volume provider, so Android sends
the volume keys to the app even when the screen is locked. As a fallback on phones that
don't route keys, a real change in any volume level also triggers the fade-out.

---

## Quran Radio

Live, 24/7 Quran recitation on the home screen.

**The card**

| State | What you see |
| --- | --- |
| Off | Reciter name, Arabic name and riwayah, a soft sound wave drifting slowly, ▶ |
| Connecting | "CONNECTING" and a ring spinning around the button |
| Playing | The card, sound wave and button **glow emerald** and breathe; red pulsing **● LIVE** dot; ripples around ■ Stop; the wave moves like a voice |
| Athan time | Gold glow and "PAUSED FOR ATHAN"; it resumes by itself afterwards |
| No connection | "OFFLINE · Couldn't connect, tap ▶ to retry" |

The card and sheet don't name the stream provider; MP3Quran.net is credited in
About → Recording credits and named in the privacy policy (it sees the listener's IP).

**Change** opens a sheet with the reciters; tapping one plays it straight away and the app
remembers it. The wave moves even before you press play; in Lite mode or with reduced
motion turned on the card stays still (the playing glow remains).

**Stations** (`lib/features/radio/radio_stations.dart`), all from the free
[MP3Quran.net API](https://www.mp3quran.net/api/v3/radios), pure recitation, 128 kbps MP3:

| Reciter | Riwayah |
| --- | --- |
| **Mishary Alafasy** (default) | Hafs |
| Abdulrasheed Soufi | Al-Soosi from Abu Amr |
| Abdulrasheed Soufi | Khalaf from Hamzah |
| Maher Al-Muaiqly, Yasser Al-Dosari, Nasser Al-Qatami, Saud Al-Shuraim | Hafs |
| Abdulbasit Abdulsamad, Muhammad Al-Minshawi, Mahmoud Al-Husary | Hafs |
| Main radio | Many reciters |

To add a reciter, copy its slug from the API (the last part of its `url`) into the list.

**How it plays** (`alarm/RadioService.kt`)

- A foreground media service, so it keeps playing with the screen off.
- **One notification, not two.** When the sticky next-prayer notification is on (the
  default), the radio merges into it instead of adding its own:
  - collapsed: `28 min left · ▶ Mishary Alafasy`
  - expanded: under the six prayer columns, `▶ Now playing: Mishary Alafasy · Live`
    (or "Connecting…", or "paused for the Athan")
  - a **Stop radio** button; when the radio stops, the line and button disappear and the
    prayer notification stays.

  Both services share that notification's id (`ID_KEEPALIVE`); the radio leaves it with
  `STOP_FOREGROUND_DETACH`, so the prayer countdown is never removed. Turning the sticky
  notification on or off while the radio plays moves the radio into or out of it.
- **Sticky notification off:** the radio shows its own silent media-player notification
  (reciter, "Quran Radio · Live", **Stop**; channel `quran_radio_v2`, default importance),
  also on the lock screen and the quick-settings media player (Android 11+).
- On first play the app asks for notification permission if it hasn't been given.
- Each station has two servers. `backup.qurango.net` starts fastest (about 0.55 s in
  testing); if it fails or takes over 12 s, `qurango.net` is tried. After that, up to 3
  retries (2 s, 4 s, 8 s), then the card shows the offline state.
- **Athan first:** when an Athan starts, the radio stops; 1.5 s after the Athan ends it
  reconnects by itself. Athan previews also stop the radio, so two sounds never overlap.
- Phone calls and navigation mute it briefly; another music app starting stops it.
- Data: about 58 MB per hour (128 kbps). Not shown in the app.

**Permissions and privacy:** `INTERNET` and `ACCESS_NETWORK_STATE` are used by the radio
only, and only while it plays. The privacy policy (Settings → About) explains that
MP3Quran's servers see the listener's IP address and nothing else is sent. Credits for
MP3Quran.net are under About → Recording credits.

---

## Home-screen widgets

**7 widgets in the widget list.** All are resizable, and each size gets its own layout, not a stretched one.
They always show the app's own times and settings, in the app's language and direction.

| Widget | Shows | Class (kept since v1) |
| --- | --- | --- |
| **Today** | Next prayer, time left, the day's prayers | `PrayerWidgetProvider` |
| **Countdown** | Big time left, a progress bar when larger | `CountdownWidgetProvider` |
| **Clock** | The phone's clock and the next prayer | `ClockWidgetProvider` |
| **Calendar** | Tear-off page: Hijri day, date, next prayer; timetable when tall | `CalendarWidgetProvider` |
| **Tile** | Countdown on a flat colour tile; the day's prayers when wide; a round badge when large (7 palettes, Settings → Appearance) | `TileWidgetProvider` |
| **Ayah & Dua of the Day** | The same verified verse and du'a as the app's home cards | `DailyWidgetProvider` |
| **Quran Radio** | Play / stop, change reciter | `RadioWidgetProvider` |

**Hidden but kept** (Dec 2026, only the chosen 7 are listed). Their code stays and they keep
their own look, so widgets people already placed keep working. Hidden from the widget list on
Android 9+ (`hide_from_picker`); Android 8 still lists them:

| Widget | Shows | Class |
| --- | --- | --- |
| **Minimal** | One line: next prayer and its time | `PillWidgetProvider` |
| **Glass** | Today with no card, on the wallpaper | `LineWidgetProvider` |
| **Mihrab** | Next prayer in a gold arch; the full day when large | `MihrabWidgetProvider` |
| **Horizon** (Day path) | The sun's path through the day; countdown under the dome | `HorizonWidgetProvider` |

To show one again: remove `hide_from_picker` from its `res/xml/widget_*_info.xml` and update
the list in `test/widget_resources_test.dart`.

**Tile** (back in the list, 1 Dec 2026): flat colours with no gradients, the same rim and face
colours as the palette swatches in Settings (a test checks they match). The highlighted row is
the prayer the countdown points to ("To Maghrib" → Maghrib). On the large badge, the city and
date pills use the palette colours too.

**Older designs were merged or removed** (Nov 2026). Their classes stay registered, so widgets
that people already placed keep working, and they are hidden from the widget list on Android 9+
(`hide_from_picker`): Mosaic and Honeycomb draw **Today**, Shamsa draws **Countdown**, Lantern
draws **Mihrab**, Orbit draws **Horizon**. The **Hilal** design was removed: placed Hilal and
Celestial widgets now show **Today**.

### Sizes

From 1×1 to 4×4 and 5×2. Small: the most important thing only. Medium: + time left, + Hijri
date. Large: place, dates and the full day. With larger phone text the widget uses a simpler
layout instead of cutting text. Android 12+ gets every layout at once (size map); Android 8–11
gets the layout for the size the launcher reports.

### Settings (Today, Countdown, Minimal, Glass, Clock)

A small screen when the widget is placed (optional on Android 12+) and from **Reconfigure**
later, with a live preview:

- **Theme**: follow the phone, light, dark, or Material You (wallpaper colours, Android 12+).
- **Background**: 0–100 % (Glass starts at 0 %).
- **Hijri date** and **Sunrise**: on or off.

12/24-hour follows the app. The four art widgets (Mihrab, Tile, Calendar, Horizon) keep
their own look: they are illustrated scenes, so light/dark does not apply to them.

### Always correct

- Times come from the app's own engine and settings (`AlarmScheduler.upcoming`).
- Updated at each prayer (exact alarm), at 00:01 (new day and Hijri date), after any settings or
  language change, after reboot, app update, time or time-zone change, and when the phone's
  language changes.
- The countdown moves once a minute with a **non-waking** alarm (no battery drain). The next
  prayer's clock time is always shown too, so a delayed update never shows a wrong prayer.
- After Isha the widget shows tomorrow's Fajr ("· tmrw") with tomorrow's time.
- No city yet: "Open Salaad to set your location".
- **Updates replace, never add.** A launcher applies each update on top of the widget already on
  the screen. `W2.build` empties every container before adding to it; before this fix each
  minute added another copy of the content (seen on a Samsung A16). `W2ReapplyTest` (in
  `tools/widget-shots`, run by CI) updates every layout 3 times and checks nothing piles up.

### Language and right-to-left

Every word comes from the app's language (`L10n`), not the phone's. Arabic mirrors because the
manifest has `android:supportsRtl="true"` (added Nov 2026; without it Android ignores layout
direction) and each widget sets its direction from the app language. Times use Western digits
unless the user chose Arabic-Indic. **Known limit:** the Clock widget uses the phone's own
clock (always exact, even when the app sleeps), so its digits follow the phone's language.

### Code

- `widget/v2/W2.kt`: renderer for the five new-look widgets, built from small blocks (header,
  hero, line, cells, rows, clock, progress bar) in `res/layout/w2_*.xml`.
- `widget/Widgets.kt`: providers, `PRAYER_PROVIDERS` (one list for rendering and the minute
  tick), the art designs, and Ayah & Dua.
- `widget/W2Glue.kt`: per-widget options and themes. `widget/WidgetSettingsActivity.kt`: settings.
- `widget/NextPrayer.kt`: which prayer is current and next (pure, tested).
- `widget/art/`: the Horizon drawing (`Gfx`, Canvas on the phone, java.awt in tests).

### Tests

- `tools/widget-shots` (Paparazzi, the real Android layout engine, no phone needed): renders
  every new-look widget at 10 sizes plus the "no location" state and the settings screen, and
  **fails if any text is cut**. Run for 5 languages × font size 1.0, 1.3 and 2.0. Also makes the
  widget-list preview images (`previews.py`).
- Kotlin: layout choice per size and font size (`W2SizeTest`), options and themes
  (`W2OptionsTest`), providers and merges (`WidgetProvidersTest`), next prayer across midnight and
  time zones and countdown digits (`NextPrayerTest`), Horizon art (`WidgetArtTest`, plain JVM).
- Flutter: `widget_resources_test.dart` checks every layout has the views the code writes to,
  every widget is registered, resources exist, RTL is on, and settings are wired.
- On a real phone: the checklist in the Salaad project (`claude/widgets-phone-test.md`).

---

## Reliability: why the Athan always sounds

1. **Exact alarms, a week ahead.** Athan and notification prayers use `setAlarmClock`
   (*Maximum reliability*, **on by default**): Android never defers, batches or rate-limits
   it, even in deep sleep, so the Athan starts at the exact second. It shows a small alarm
   icon in the status bar; turning it off uses `setExactAndAllowWhileIdle` instead, which
   Doze can space a few minutes apart. Prayers set to **Off** and Sunrise use a non-waking
   exact alarm (widgets only, no battery cost). A rolling **8-day** window (today + 7) is
   re-armed after every prayer, at midnight, on boot, on app update, on time or timezone
   change, on travel, and on every settings change. At most ~184 alarms, well under
   Android's 500 limit. Rules are unit-tested (`AlarmSchedulerRulesTest`).
   - An alarm delivered **more than 10 min late** (phone off, battery saver) plays no loud
     Athan at the wrong time but still shows a silent "It's time for …" notification
     (up to 2 h late).
   - The boot / time-change receiver is exported (system broadcasts need it) but ignores
     anything except the expected system actions.
2. **Native-only background path.** The Kotlin engine recomputes prayer times from a JSON
   snapshot of your settings, so Flutter never starts in the background.
3. **Athan playback** runs in a short-lived `mediaPlayback` foreground service. It stops
   when the Athan ends, after 7 minutes, when you tap Stop, or when you press a volume
   button.
4. **Keep Athan running** (off by default; the user turns it on in Reliability, as Google Play wants for this `specialUse` service): a small native foreground service with a pinned,
   silent notification:
   - **Collapsed** (standard Android layout): city · "Maghrib 6:02 PM" · live countdown,
     then "28 min left" on the second line.
   - **Expanded** (`res/layout/notif_next_expanded.xml`): Hijri date with year and "To Maghrib"
     with a live countdown, then the six prayers in columns; the current one is in orange
     (bright on dark shades, deep on light ones).
   - **Status-bar icon:** an outlined crescent (`res/drawable/ic_stat_crescent.xml`) while
     the next prayer is an hour or more away. Under an hour it becomes a solid mosque
     (two minarets, low dome) with the minutes left cut out of its body ("55", "09"),
     redrawn each minute. Other notifications use the mosque icon (`ic_stat_waqt.xml`).

   The countdown is drawn by Android only while the shade is open. A non-waking minute
   alarm re-posts the notification while the phone is awake, so it costs nothing asleep.
   It restarts itself if swiped away, and a 30-minute watchdog alarm brings it back. To
   hide it, long-press the notification and turn off the "Next prayer" channel.
5. **Reliability checklist** (Settings → Reliability): notifications, alarms & reminders,
   unrestricted battery, Do Not Disturb access (for full silent), Maximum reliability, and
   a **Test the Athan** button that plays a real Athan 10 seconds later. Aggressive
   brands (Tecno / Infinix / itel, Xiaomi / Redmi / Poco, Samsung, Oppo / Realme, Vivo,
   Huawei / Honor, OnePlus…) get their autostart screen and a dontkillmyapp.com guide.

   **Unrestricted battery → Fix** works in two steps (`BatteryFix.kt`):

   | Step | What the user sees |
   | --- | --- |
   | 1. Popup | Android's "Let Salaad always run in the background?" → **Allow**. Done in one tap. |
   | 2. Backup | If they tap Deny (next Fix tap), the popup did nothing, or the phone has no popup: **Salaad's own battery page** opens, where they choose **Unrestricted**. No searching a list. |

   If that page isn't on the phone, App info opens instead, then Android's battery list as a last
   resort. The tick turns green by itself when the user comes back. Android never lets an app
   remove its own battery limits without a tap.
6. **Diagnostics** (Settings → About → tap *Version* 7 times): measured on the phone itself:
   Athan delay (due time → first sound, target < 1 s), alarm delivery delay, cold start
   (process start → first frame) and Qibla fps, plus a 15-second lock-screen Athan test and
   **Copy report**. Stored only on the phone (`alarm/Diagnostics.kt`).

---

## Performance and low-end phones

- **Instant start:** the first frame needs only two Hive reads (opened in parallel with the
  device-tier check) and a cached month lookup. Location, native sync and content load
  after the first frame. Measure it on your phone in Diagnostics.
- **Cheap updates:** countdowns repaint only their own text; whole cards rebuild only when
  the prayer changes. Hidden tabs stop ticking and the compass unsubscribes from sensors.
- **Lite mode** (Settings → Appearance → Performance): **Auto** turns it on for phones with
  under ~3.5 GB RAM, 4 or fewer cores, or Android 9 and older. Lite removes blur, glows,
  shadows, background patterns and heavy animations.
- Release builds use R8 and resource shrinking. minSdk 24.
- **Size:** the 54 bundled Athan recordings (mono Opus, 35–49 kbps) are 33 MB of the app;
  everything else is about 2 MB plus the Flutter engine. Build per ABI
  (`--split-per-abi`, or an App Bundle) so each phone downloads only its own engine.

## Updates and ratings (Google Play)

Both use the Google Play Store app on the phone (`lib/platform/store.dart`, packages
`in_app_update` and `in_app_review`). Salaad sends no personal data and never sees ratings.
They only work in a copy installed from Google Play; debug builds, sideloaded APKs and tests
skip them quietly.

**In-app update**

| When | What happens |
| --- | --- |
| App start, at most every 12 hours | Salaad asks Play if a newer version exists. |
| Normal update | Play's **flexible** update: Play asks once, downloads in the background while the app keeps working, then a bar says "A new version of Salaad is ready" with **Restart**. |
| Critical fix (Play priority **4 or 5**) | Play's **immediate** full-screen update. |
| User says "No thanks" | Not asked again about that version for 3 days (critical fixes are never held back). |
| Download finished but app was closed | The Restart bar shows on the next start. |

Set the priority when you release (Play Developer API `inAppUpdatePriority`, 0–5). Use 4–5
only for prayer-time or Athan fixes that must reach everyone.

**In-app review (rating window)**

Shown 8 seconds after Home opens, only when **all** of these are true:

- at least **7 days** since the first open, and **10 or more app opens**;
- the reliability check is all green (nobody is asked while their Athan is being blocked);
- **not close to an Athan**: not from a prayer time until 10 minutes later, not in the 3 minutes
  before the next one, and not while any recording is playing;
- at least **90 days** (3 months) since the last ask, and at most **3 asks** ever;
- the person is still on Home.

Google also limits how often the window really appears, so sometimes nothing shows. That is
normal. **Settings → About → Rate Salaad** always opens the Play Store page.

What Salaad stores (Hive `settings` box, key `store_state`, on the phone only): first day of
use, number of app opens, number of days used, last rating ask, number of asks, last update check, and a declined
version. The rules are pure functions (`ReviewPolicy`, `UpdatePolicy`) tested in
`test/store_test.dart`.

**Testing it:** upload a build to an internal testing track in the Play Console, install it
from Play, then upload a higher `versionCode`. In-app review never shows a real window in
internal app sharing; use internal testing (the window shows but nothing is posted).

## Firebase: crash reports, statistics, announcements

Firebase project **`salaad-be769`**, config in `android/app/google-services.json`. Code:
`lib/platform/telemetry.dart`. Without the JSON file the app still builds and runs, and
Firebase stays off (the Gradle plugins are applied only when the file exists).

| Part | What it sends | Switch (default) |
| --- | --- | --- |
| **Crashlytics** | Crashes in Dart and Kotlin (also from Athan alarms with the app closed): stack trace, phone model, Android/app version, free memory and storage, random installation ID, app language. | Send crash reports (**on**) |
| **Analytics** | Screen views (`home`, `qibla`, `settings`) and a few events (below), app version, phone model, language, random app ID. Google adds country/region from the connection. **No advertising ID** (`AD_ID` permission removed, ad signals off). | Share usage statistics (**on**) |
| **Cloud Messaging** | A random token so messages can arrive. Topics: `all`, `updates`, `lang_<code>`. | Announcements (**on**) |

**Events** (never location, names or free text):

| Event | Parameters |
| --- | --- |
| `language_set` | `language` (en, ar, so, om, am) |
| `athan_mode_set` | `prayer`, `mode` |
| `radio_play` | `station`, `started` (1/0) |
| `daily_share`, `daily_copy`, `daily_bookmark` | `kind` (ayah / dua) |

**All on by default, no extra onboarding page.** The user can turn any of them off any time in
Settings → Privacy & data. The privacy policy explains each one.

**Uses the internet only when it is there.** Crash reports and statistics wait on the phone
and are sent when a connection is available. Announcement topic changes made offline are
retried when the app comes back to the front (and give up after 20 s instead of waiting).

**Nothing is sent before the switches are read.** All three are off in
`AndroidManifest.xml`; the app turns each one on (or keeps it off) after the first frame.
The SDKs remember the choice, so later starts and background alarms follow it.
Turning Announcements off unsubscribes the topics and deletes the token.

**Sending an announcement** (Firebase console → Messaging → New campaign → Notifications):

| To reach | Target: Topic |
| --- | --- |
| Everyone | `all` |
| Everyone, about a new version | `updates`, plus custom data `type` = `update` (tapping it opens the Play Store page) |
| Any topic, with a web page | add custom data `url` = `https://…` (tapping it opens that page in the browser; only `https` links) |
| One language | `lang_en`, `lang_ar`, `lang_so`, `lang_om` or `lang_am` |

Write each message in the language of its topic. Messages show on the **Announcements**
channel with the crescent icon; while the app is open they appear as a bar at the bottom.
Don't put religious text (du'as, verses) in announcements unless it is from a verified source.

**Firebase console settings to make once:**
- Analytics → Admin → Data retention: **2 months** (the privacy policy says so).
- Analytics → Admin → Data collection: leave **Google signals off**.
- Crashlytics keeps crash reports for 90 days (fixed).

**Release builds and readable stack traces:**
- Kotlin: the Crashlytics Gradle plugin uploads the R8 mapping file automatically.
- Dart (built with `--obfuscate --split-debug-info=build/symbols`): upload the symbols
  after each release build, with the Firebase CLI:
  `firebase crashlytics:symbols:upload --app=<Android app ID from google-services.json> build/symbols`

**Checking it works:** run a release or profile build on a phone, open the app, then:
- Crashlytics: a crash appears in the console after the next app start (test with a
  temporary `FirebaseCrashlytics.instance.crash()` call, then remove it).
- Analytics: Firebase console → Analytics → DebugView, after
  `adb shell setprop debug.firebase.analytics.app com.kulmis.salaad`.
- Messaging: send a test message to topic `all`.

**Cold start:** Firebase starts natively when the app process starts (about 10–30 ms on a
budget phone). The Dart part runs after the first frame, so the first screen is not delayed.

## Security and privacy

- **Permissions:** coarse location only (precise and background location are explicitly
  removed from the merged manifest), internet for Quran Radio and Firebase, no advertising
  ID (`AD_ID` removed, and the two Privacy Sandbox ad permissions Firebase merges in,
  `ACCESS_ADSERVICES_AD_ID` and `ACCESS_ADSERVICES_ATTRIBUTION`), and the alarm,
  notification and foreground-service permissions the Athan needs. Exact alarms use
  `SCHEDULE_EXACT_ALARM` (not `USE_EXACT_ALARM`); `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` for the
  one-tap battery "Allow" popup (your choice; Play reviews it); no full-screen-intent permission. Full list with reasons: `tools/store/PLAY_RELEASE.md`, section 2.
- **No cloud backup:** settings include your location, so Google cloud backup is off
  (`allowBackup=false`, `res/xml/data_extraction_rules.xml`); phone-to-phone transfer
  still copies settings.
- **Network:** HTTPS only, system certificate authorities only
  (`res/xml/network_security_config.xml`). The app calls no API of its own, so there is
  nothing to pin.
- **Exported components:** only the launcher activity, the widget providers and the
  boot/time receiver (which accepts only the expected system actions).
- **Release:** R8 + `--obfuscate --split-debug-info`; release signing from
  `android/key.properties` (git-ignored). No secrets in the code (scanned).
- No accounts or ads. Firebase (crash reports, usage statistics, announcements) can each be
  turned off in Settings → Privacy & data; see [Firebase](#firebase-crash-reports-statistics-announcements).
  No secrets are stored on the phone, so no root check is needed.
  `google-services.json` holds only public client identifiers; it is safe in the repo.
- In-app update and the rating window go through the Google Play Store app, not through
  Salaad's internet use. The privacy policy has a section on this ("Updates and ratings").
- **Privacy policy sections:** short version, Quran Radio, updates and ratings, Firebase, location,
  permissions, your data on this phone, deleting your data, children, your rights (GDPR-style and
  Ethiopia's Proclamation No. 1321/2024), links, changes, contact. The website shows the same texts.

---

## Project structure

```
lib/
  main.dart, app.dart          Start-up and MaterialApp
  core/prayer/                 Prayer engine, calculation methods, Hijri, Qibla
  core/theme/                  Colours and themes (WaqtColors)
  core/ui/                     Shared widgets, haptics, Perf (Lite mode)
  data/                        Settings, schedule cache, location, cities, daily content,
                               Athan catalogue
  platform/native_bridge.dart  Calls into Kotlin
  platform/store.dart          Google Play in-app update and rating window
  platform/telemetry.dart      Firebase: crash reports, usage statistics, announcements
  state/providers.dart         Riverpod state
  features/
    home/                      home_v3.dart (sun arc, prayer cards, shortcut tiles),
                               next_card.dart (top bar), daily card
    settings/                  Settings pages, Athan page, reliability checklist,
                               location sheet
    radio/                     Quran Radio card, station list
    qibla/, timetable/, onboarding/, shell/

android/app/src/main/kotlin/com/kulmis/salaad/
  MainActivity.kt              Method and event channels
  BatteryFix.kt                What "Fix" opens for Unrestricted battery, in order
  OemSettings.kt               Brand-specific battery/autostart help
  engine/                      Kotlin mirror of the prayer engine + settings snapshot
  alarm/AlarmScheduler.kt      Exact alarms, watchdog, widget tick
  alarm/AlarmReceiver.kt       Prayer, reminder, silent, boot and time-change handling
  alarm/AthanService.kt        Athan playback, volume-button fade-out stop
  alarm/PreviewPlayer.kt       In-app previews (no notification, no service)
  alarm/Diagnostics.kt         On-phone measurements (Athan delay, cold start)
  alarm/RadioService.kt        Quran Radio streaming (failover, pauses for the Athan)
  alarm/KeepAliveService.kt    Keep Athan running
  alarm/Notifier.kt            Notification channels and notifications
  alarm/SilentController.kt    Auto-silent and travel mode
  widget/Widgets.kt            Widget providers, art designs, Ayah & Dua
  widget/v2/W2.kt              New-look widgets (Today, Countdown, Minimal, Glass, Clock)
  widget/WidgetSettingsActivity.kt  Widget settings (theme, background, Hijri, sunrise)
  sensors/HeadingStreamHandler.kt  Tilt-proof compass heading

tools/make_short_athans.py     Builds the short (takbeer) Athans
tools/make_reference_times.py  Builds test/fixtures/reference_times.json (adhan library)
tools/pending_review/          AI-drafted Daily Ayah & Dua, NOT shipped (see its README)
tools/store/                   Play listing (en, so), PLAY_RELEASE.md, screenshot/graphic/privacy-page scripts
store/play_v2/                 Play screenshots (light), feature graphics, promo videos
store/screenshots_dark/en/     Play screenshots, dark theme (8, 1080×1920: gold-rimmed phone + pop-out close-up; tools/store/screenshots_dark.py)
web/legal/                     Public privacy policy and terms (PHP, 5 languages, from the app's texts)
docs/privacy/, docs/terms/     The same pages as static HTML (for hosts without PHP)
lib/core/website.dart          The website address; "Read online" opens /<language>/privacy/ and /terms/
QUESTIONS.md                   Decisions taken during the final Play check
test/                          Dart tests (engine vs reference, defaults, Qibla, widget layouts, Play rules, guards)
android/app/src/test/          Kotlin tests (native engine vs reference, alarm rules, widgets)
android/app/src/testDesktop/   Widget art tests on a plain JVM (java.awt)
tools/widget-shots/            Widget screenshots and "no cut text" check (Paparazzi)
docs/widgets.md                Widget design spec (7 widgets listed)
.github/workflows/ci.yml       CI: analyze, tests, release build, Kotlin and art tests
backup/                        Earlier UI designs, kept for reference (not compiled)
```

---

## Accuracy

**Tested against an independent library.** `test/reference_times_test.dart` (Dart) and
`PrayerEngineReferenceTest.kt` (the native engine that fires the alarms) compare every
prayer with the `adhan` reference library (Batoul Apps, via adhanpy) for Mogadishu,
Hargeisa, Djibouti, Jigjiga, Addis Ababa, Nairobi, Kampala, Dar es Salaam, Makkah, London,
Minneapolis and Oslo, in January, June, September and December and on the 2026 daylight-saving
change days (US 8 Mar / 1 Nov, EU 29 Mar / 25 Oct), Shafi'i and Hanafi Asr: 128 days.
Result: **within 1 minute** everywhere in East Africa, Makkah and London. Far from the
equator the libraries' solar formulas differ by up to 3 min for Fajr, Isha and Asr (Oslo)
and 2 min for Asr (Minneapolis), the known spread between published libraries. Spot check
against SearchTruth's published Mogadishu timetable (MWL, June 2026): all within 1 minute.
Regenerate the fixture with `python3 tools/make_reference_times.py` (needs `pip install
adhanpy`).

Times are absolute instants (computed in UTC from the location), so time zones and daylight
saving can't shift them: travel or a DST change only changes how they are displayed.

The engine uses the standard astronomical method (as PrayTimes and adhan do), with two
refinement passes, high-latitude rules and a polar fallback (nearest 65° latitude). It was
checked against published times for London, Oslo and the Makkah Umm al-Qura timetable.
`flutter test` covers these cases.

**Isha after midnight.** In early summer north of about 48° (Paris, London, Stockholm,
Toronto…), Isha falls after midnight: Paris, 21 June 2027 (MWL, middle of the night):
01:07 on the 22nd, before Fajr at 01:52. So the native alarms are armed from **yesterday** to
today + 7 (`AlarmScheduler.WINDOW`); arming from today alone dropped last evening's Isha at the
00:01 refresh.

**Next prayer = one timeline.** The home screen (`PrayerMoment.at`), widgets and the next-prayer
notification (`NextPrayer.timeline` / `NextPrayer.at`) sort yesterday's, today's and tomorrow's
prayers by time; the next prayer is the first one still ahead. That covers Isha after midnight,
Fajr **before** midnight east of a time-zone meridian (Kazan, 22 June 2027: 23:45 the evening
before) and missing times near the poles. Tests: `isha_after_midnight_test.dart`,
`IshaAfterMidnightTest.kt`. Both copies must agree on 1,248 shared cases (equator to the Arctic,
solstices and equinoxes, a moment every 37 minutes): `test/fixtures/next_prayer_cases.json`,
checked by `next_prayer_parity_test.dart` and `NextPrayerParityTest.kt`.

**Cached times follow the engine.** Months of times are cached (offline, fast start). The cache
key includes an engine version (`AppSettings.calcVersion`) and the method's numbers, so an
update that corrects a method or the engine recomputes them instead of showing old times.
Test: `schedule_cache_test.dart`.

---

## Icons

- `assets/icon/app_icon_source.svg` is the master artwork: a golden mihrab arch around a
  domed mosque with twin minarets and a crescent, on the app's navy gradient (`#1B3854` → `#0B1220`), matching the app. The launch (splash) screen shows the same icon on a navy disc (`drawable/ic_splash.xml`).
- `dart run flutter_launcher_icons` generates every launcher, adaptive and themed icon.
- `res/drawable/ic_stat_waqt.xml` is the white status-bar icon: the mosque silhouette.

---

## Google Play checklist

The full step-by-step guide, with every text to paste into the Play Console, is
**[`tools/store/PLAY_RELEASE.md`](tools/store/PLAY_RELEASE.md)**. Choices made during the final check
are logged in **[`QUESTIONS.md`](QUESTIONS.md)**.

**Done in the app**

- [x] Targets **Android 16 (API 36)** (`compileSdk`/`targetSdk` at least 36), as Play requires for new apps.
- [x] Exact alarms use **`SCHEDULE_EXACT_ALARM`** (user-granted, asked in onboarding and Reliability);
      `USE_EXACT_ALARM` is removed, so no exact-alarm declaration is needed.
- [ ] `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is declared (one-tap "Allow" popup, your choice).
      Play may ask why: see `tools/store/PLAY_RELEASE.md` section 1. If Play rejects it, remove
      the line from the manifest; Fix then opens Salaad's battery page and nothing else changes.
- [x] No full-screen intent; the Athan uses a heads-up notification with Stop.
- [x] Foreground services: `mediaPlayback` (Athan, radio) and `specialUse` ("Keep the Athan running",
      **off by default**, the user turns it on).
- [x] Coarse location only; no precise or background location; no advertising ID.
- [x] Firebase (Crashlytics, Analytics, Cloud Messaging): on by default, each can be turned off
      in Settings → Privacy & data, explained in the privacy policy.
- [x] In-app update and in-app review (`lib/platform/store.dart`).
- [x] Privacy policy and terms on the website: `https://salaad.kulmiss.com/en/privacy/` and `/en/terms/` (see [Website](#website)). The older PHP pages (`web/legal/`) and static pages (`docs/`) still work as a backup.
      matches what the app does, in all 5 languages.
- [x] Basmalah artwork credit (public domain) in Settings → About → Credits and in `CREDITS.md`.
- [x] Tanzil and QuranEnc credits in Settings → About → Recording credits & licences; no ads anywhere.
- [x] Upload key `android/upload-keystore.jks` + `android/key.properties` (both git-ignored; back them up).
- [x] `applicationId` `com.kulmis.salaad`; iOS bundle ID the same (iOS build not ready yet).
- [x] Store art: dark-theme screenshots in `store/screenshots_dark/en/` (8, the ones to upload), light ones in `store/play_v2/`, feature graphics, promo videos; icon in `assets/icon/512/`.
- [x] Listing text: `tools/store/listing_en.md` and `tools/store/listing_so.md` (Somali, needs a native read).
- [x] `test/play_policy_test.dart` fails if any of the rules above come back.

**You must do** (details in `tools/store/PLAY_RELEASE.md`)

- [ ] Put the website online (site folder `docs/deploy.md`), then paste
      `https://salaad.kulmiss.com/en/privacy/` in the Play Console.
- [ ] Data safety form, foreground-service declarations (+ demo video), content rating, target
      audience (13+), ads = No: answers in PLAY_RELEASE.md sections 3–5.
- [ ] Personal account created after 13 Nov 2023: closed test with 12+ testers for 14 days first.
- [ ] Build the AAB, upload, accept Play App Signing; check "Memory page size" (16 KB) in the
      App bundle explorer; upload Crashlytics symbols.
- [ ] Firebase console: Analytics data retention **2 months**, Google signals **off**.
- [ ] Confirm the licence of every bundled recording (including use in the promo video).
- [ ] Quran Radio: send MP3Quran.net a short courtesy note that the app uses their public radio API, with credit.
- [ ] Have native speakers review the so/om/am/ar texts (`tools/l10n/review/`).
- [ ] Test on your phones: PLAY_RELEASE.md section 10.

---

## Website

The landing page, privacy policy and terms live in a separate project: **`C:\laragon\www\salaad`**
(its own README explains everything). Address: **https://salaad.kulmiss.com**.

| | |
| --- | --- |
| **Pages** | `/<lang>/` home, `/<lang>/privacy/`, `/<lang>/terms/` in en, ar, so, om, am |
| **Play Console links** | Privacy `https://salaad.kulmiss.com/en/privacy/` · Terms `https://salaad.kulmiss.com/en/terms/` |
| **Same texts as the app** | The privacy policy and terms on the site are this app's `privacy_*` / `terms_*` texts, copied by the site's `tools/sync_app_texts.py --app <this folder>`; a site test fails if they differ |
| **From the app** | Settings → About → Privacy policy / Terms → **Read online** opens the page in the app's language (`lib/core/website.dart`) |
| **Screenshots** | Real app screens from `test/store_shots_test.dart` (`SALAAD_STORE_THEME=light` or `dark` for the site) |
| **Preview** | In the site folder: `python3 build.py`, then open http://salaad.test (Laragon) |
| **Put online** | The site's `docs/deploy.md`: Cloudflare Pages, GitHub Pages or shared hosting |

When you change a privacy or terms text here, run in the site folder:

```
python3 tools/sync_app_texts.py --app C:\Users\faadi\StudioProjects\salaad
python3 build.py
```

