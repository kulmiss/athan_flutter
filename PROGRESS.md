# Progress

Updated after every finished step. Newest task at the top.

## Current task: 12 resizable widgets in the app language (PR #1, branch `widgets-12`)

📍 Now: Step 4b of 9 — Theme options for Mihrab, Tile, Calendar, Hilal, Day path
📊 Progress: ▓▓▓▓▓▓▓░░░ 65% done / 35% left
✅ Just finished: widget settings screen (theme, background, Hijri, sunrise, live preview); right-to-left fixed for real (manifest lacked supportsRtl); CI green
⏭️ Next: options for the 5 art widgets; midnight/time-zone tests; report and phone checklist
⚠️ Waiting for me: make the repo private again (it is still public); GitHub billing for CI after that
⏱️ Time left (estimate): 2–3 working sessions

- [x] 1. Inventory of the 17 widgets; 12 approved; removed 6 stay working and hidden (Android 9+)
- [x] 2. Baseline commit pushed (`4bbc85a`); branch `widgets-12`; draft PR #1; CI workflow added and green
- [x] 2a. Live fixes: tick list missed Hilal/Horizon/Honeycomb; RTL (needed android:supportsRtl, added 29 Nov); redraw on phone-language change
- [x] 3. Design system: tokens (light, dark, follow phone, Material You on 12+), opacity, blocks (`widget/v2/W2.kt`)
- [x] 4. Today, Countdown, Minimal, Glass, Clock: a layout per size (1x1 … 4x4, 5x2); larger font → simpler layout
- [ ] 4b. Mihrab, Tile, Calendar, Hilal, Day path: theme/opacity options and Hijri where room
- [x] 5. Widget settings when placing (theme, opacity, Hijri, sunrise), reconfigurable; live preview
- [x] 6. Old providers: Mosaic, Honeycomb → Today; Shamsa → Countdown; Lantern → Mihrab; Celestial → Hilal; Orbit → Day path (hidden on 9+)
- [x] 7. Previews (rendered), TalkBack descriptions, names/descriptions in 5 languages (drafts for review)
- [ ] 8. Tests: done so far — size choice, options, providers, resources, 900-render overflow check (5 languages × font 1.0/1.3/2.0); still to do — next prayer across midnight/time zones, contact sheet for the report
- [ ] 9. Report `claude/widgets-report.md`, phone checklist `claude/widgets-phone-test.md`, version bump, release notes

Known limits so far: the Clock widget's digits follow the phone's language (it is the system clock, so it is always exact even when the app sleeps); no Android emulator on this PC (Paparazzi uses the real layout engine instead).

## Earlier: Qibla compass not moving on a Tecno phone (29 Nov 2026)

📍 Now: Step 3 of 3 — Checks and docs
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: compass picks sensors that really work on phones without a gyroscope; safety net after 5 s
⏭️ Next: you test on the Tecno phone; then the in-app update fix
⚠️ Waiting for me: a test on the Tecno (and its Diagnostics "Qibla compass" line)
⏱️ Time left (estimate): 0 min

- [x] 1. Cause found in code: the app trusted the phone's "rotation vector" sensor, which is a stub on many phones without a gyroscope, and never turned on the plain compass
- [x] 2. Fix: no gyroscope → accelerometer + magnetometer; silent rotation vector → switch after 1.5 s; no reading at all → sun guide after 5 s; Diagnostics shows the sensors
- [x] 3. Tests: `CompassSourceTest.kt` (6), 2 new widget tests; Kotlin 33 OK, Flutter 446 OK, analyzer clean

## Earlier: "no compass" dialog on the Qibla page (29 Nov 2026)

📍 Now: Step 3 of 3 — Checks and docs
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: dialog built, tested in 5 languages, light and dark checked
⏭️ Next: in-app update fix (waiting from 18 Nov)
⚠️ Waiting for me: native review of 3 new texts (ar, so, am, om)
⏱️ Time left (estimate): 0 min

- [x] 1. Dialog `lib/features/qibla/no_compass_dialog.dart`, opened by `qibla_screen.dart` when the compass stream reports no sensor (once per app run)
- [x] 2. Texts `qibla_nc_body`, `qibla_nc_tip`, `qibla_nc_ok` in 5 languages (title reuses `qibla_no_compass`); review CSVs remade
- [x] 3. Tests: `no_compass_dialog_test.dart` (8), `screens_test.dart` updated; 444 tests pass, analyzer clean

## Earlier: Play check "screen.portrait restricts availability" (18 Nov 2026)

📍 Now: Step 3 of 3 — Checks and docs
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: portrait screen marked optional in the manifest; test added (failed before, passes now)
⏭️ Next: you build and upload 1.70.0 (170)
⚠️ Waiting for me: new upload in Play Console
⏱️ Time left (estimate): 0 min

- [x] 1. Found the cause: portrait-only app → Play adds "portrait screen required"
- [x] 2. Manifest: `android.hardware.screen.portrait` required="false"
- [x] 3. Test in `play_policy_test.dart` (7 tests pass), PLAY_RELEASE.md updated

## Earlier: widgets fall back to English after a while (18 Nov 2026)

📍 Now: Step 3 of 3 — Checks and docs
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: native text keeps the chosen language on every widget refresh; checks pass
⏭️ Next: you test on the phone (full rebuild)
⚠️ Waiting for me: a test on a real phone (can't be reproduced in the build machine)
⏱️ Time left (estimate): 0 min

- [x] 1. Traced every widget text: all go through `L10n`; the saved config always keeps the language
- [x] 2. Fix in `L10n.kt`: override only the language; rebuild the cached text when its language is not the chosen one
- [x] 3. Test `L10nCacheTest.kt` (5 cases), Kotlin compile + 27 tests OK, README updated

## Earlier: better dark screenshots + in-app update question (18 Nov 2026)

📍 Now: Step 3 of 3 — Check and deliver
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: 8 new dark screenshots (app colours, gold-rimmed phone, big pop-out close-ups); in-app update explained
⏭️ Next: nothing (Somali set if you want it)
⚠️ Waiting for me: upload the new screenshots; test in-app update from a Play testing track
⏱️ Time left (estimate): 0 min

- [x] 1. New design: app dark colours (#0B1220, emerald and gold light), bold headline with one gold word, gold-rimmed phone with glow
- [x] 2. Pop-out close-up of the key part of every screen, larger than the phone, gold border and deep shadow
- [x] 3. Checked each picture, fixed crops (moon, Ayah top, Radio, Reliability), docs updated

## Earlier: dark-theme Play screenshots (18 Nov 2026)

📍 Now: Step 3 of 3 — Check and deliver
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: 8 dark screenshots (1080×1920) made, checked one by one and sent
⏭️ Next: nothing (Somali set if you want it)
⚠️ Waiting for me: upload them in Play Console
⏱️ Time left (estimate): 0 min

- [x] 1. Fresh dark screens from the current app (flags now show; Reliability with everything on)
- [x] 2. Frames: dark background, big phone, close-up of the key part (`tools/store/screenshots_dark.py`)
- [x] 3. Checked each picture, fixed two crops, sent; README and PLAY_RELEASE.md updated

## Earlier: shield counts every Reliability item (18 Nov 2026)

📍 Now: Step 3 of 3 — Docs and checks
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: the shield turns gold when any Reliability item or switch is off; all tests pass
⏭️ Next: nothing (waiting for your next request)
⚠️ Waiting for me: nothing
⏱️ Time left (estimate): 0 min for this task

- [x] 1. Count every item on the Reliability page (3 permissions, DND when full silence is on, Maximum reliability, Keep the Athan running)
- [x] 2. Shield and the Reliability row use the same count; the home banner keeps warning only about the 3 permissions
- [x] 3. Tests (8 badge tests, 410 app + 25 screen tests pass), README updated

## Earlier today: Settings top card + language order

- [x] Top card: "Reliable" text chip removed; Appearance & widgets moved to the top
- [x] Top card: icon-only reliability shield (green / gold, tap → Reliability)
- [x] Language list: English, العربية, Soomaali, አማርኛ, Afaan Oromoo

## Done earlier today

- [x] Ayah & Dua widget follows the app language (read the right file, same verse as the app, translated headings)
- [x] Setup page: notification permission is asked by itself right after the location step
- [x] Website online at https://salaad.kulmiss.com (privacy and terms, 5 languages, draft box removed)
- [x] kulmiss.com moved to Cloudflare; 10 missing subdomains restored

## Decided

- Qibla widget: not wanted (18 Nov 2026)

## Open (needs you)

- [ ] Test on a phone: Ayah & Dua widget, notification permission flow, top-card badge
- [ ] If any prayer widget or notification still stays in the old language after a full rebuild and re-adding the widget: send a screenshot
