# Salaad widgets: design spec (v2, 7 widgets listed)

Branch `widgets-12`, PR #1. Approved by the owner on 29 Nov 2026.

## The 11 widgets

| # | Name | Provider class (kept) | Shows | Replaces (old, kept working, hidden from picker on Android 9+) |
|---|---|---|---|---|
| 1 | Today | `PrayerWidgetProvider` | Next prayer + all 6 times | Classic, Mosaic, Honeycomb |
| 2 | Countdown | `CountdownWidgetProvider` | Big time-left, next prayer | Countdown, Shamsa |
| 3 | Minimal | `PillWidgetProvider` | One line: next prayer, time | Pill |
| 4 | Glass | `LineWidgetProvider` | Text on the wallpaper, no card | Line |
| 5 | Tile | `TileWidgetProvider` | Colour tile with countdown (its 7 palettes) | Tile |
| 6 | Day path | `HorizonWidgetProvider` | Sun path / progress through the day | Horizon, Orbit |
| 7 | Hijri calendar | `CalendarWidgetProvider` | Hijri + Gregorian date, next prayer | Calendar |
| 9 | Mihrab | `MihrabWidgetProvider` | Next prayer in a gold arch, full day when big | Mihrab, Lantern |
| 10 | Ayah & Dua | `DailyWidgetProvider` | Verified verse and du'a of the day (unchanged text) | Ayah & Dua |
| 11 | Quran Radio | `RadioWidgetProvider` | Play/stop, change reciter | Quran Radio |
| 12 | Clock | `ClockWidgetProvider` (new) | System clock (TextClock) + next prayer | – |

Old classes `MosaicWidgetProvider`, `HoneycombWidgetProvider`, `LanternWidgetProvider`,
`CelestialWidgetProvider`, `OrbitWidgetProvider`, `ShamsaWidgetProvider` stay in the manifest
so placed widgets never break; they draw the widget in the right-hand column and carry
`widgetFeatures="hide_from_picker"` (API 28+).

**Hilal removed (30 Nov 2026, owner's request).** `HilalWidgetProvider` and
`CelestialWidgetProvider` stay in the manifest, hidden from the picker, and draw **Today**,
so a placed Hilal widget never breaks. Numbers 9–12 above keep their old numbers.

**Only the chosen 7 listed (1 Dec 2026, owner's request).** The widget list shows Today,
Countdown, Clock, Calendar, Tile, Ayah & Dua and Quran Radio. Tile came back the same day with
flat colours (no gradients) that match the palette swatches in Settings, and it highlights the
prayer its countdown points to. Minimal, Glass, Day path (Horizon) and Mihrab are hidden with `hide_from_picker` but keep their code and their own look, so placed
ones keep working. A Flutter test checks the exact list.

## Sizes

Size classes from the widget's real size in dp (Android 12+: size map; Android 8–11:
`OPTION_APPWIDGET_*` on place/resize):

| Width | dp | Height | dp |
|---|---|---|---|
| W1 | < 110 | H1 | < 90 |
| W2 | 110–179 | H2 | 90–179 |
| W3 | 180–249 | H3 | 180–259 |
| W4 | 250–319 | H4 | ≥ 260 |
| W5 | ≥ 320 | | |

Rule of thumb: small = the most important line only; medium = + countdown, + Hijri if it
fits; large = full day, dates, place. Text never clips: a smaller layout is chosen instead.

## Look

One family: rounded card (system widget radius on 12+, 20 dp before), app colours,
system font, next prayer highlighted with the gold pill.

| Token | Dark | Light |
|---|---|---|
| Card | `#121C2E` | `#FFFFFF` |
| Text | `#E8EDF5` | `#0F172A` |
| Muted | `#8A96AB` | `#64748B` |
| Accent (gold) | `#E3B75C` | `#9A6A12` |
| Emerald | `#3FCBA6` | `#138A6E` |

Themes: Follow phone (default), Light, Dark, Material You (Android 12+). Background opacity
0–100 % (Glass is always 0).

## Behaviour

- Language: always the app's language and direction (`L10n`), including after reboot, app
  update and phone-language change.
- Times: the app's own engine and settings (`AlarmScheduler.upcoming`), never recomputed
  differently.
- Updates: each prayer (exact alarm), 00:01 (new day, Hijri), settings/language sync, boot,
  app update, time/time zone change, phone language; a non-waking minute tick for the
  countdown only while a widget with a countdown is placed. The next prayer's clock time is
  always shown too, so a stale countdown never gives a wrong prayer.
- No location yet: "Open Salaad to set your location".
- Settings on placing (reconfigurable later): theme, opacity, show Hijri, show sunrise.
  12/24 h follows the app.

## Tests

- JVM: size-class choice, texts per language, Hijri, next prayer across midnight and time zones.
- Paparazzi (real layout engine): every widget × size × light/dark × 2 languages (one RTL) ×
  font scale 1.0 and 2.0, with an overflow check; contact sheet in the report.
