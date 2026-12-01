# Progress

Updated after every finished step. Newest task at the top.

## Current task: bug hunt + performance (PR #2, branch `bughunt`, stacked on #1)

📍 Step 10 of 10: done → next: your phone checklist, then merge #1 and #2
📊 This job: ▓▓▓▓▓▓▓▓▓▓ 100% done · 0% left
⚠️ Confirm version 1.90.0 (190); restrict the Firebase key; make the repo private

- [x] 1. In-app update: checks on resume, resumes critical updates, retries failed starts
- [x] 2. Big text: city list and timetable no longer cut text
- [x] 3. Qibla without a compass: no overflow with big text
- [x] 4. Screen tour also at 2x text (5 languages)
- [x] 5. Dead code and 19 unused strings removed
- [x] 6. Damaged saved settings no longer crash every start
- [x] 7. Privacy: ad-services permissions removed (checked in the release APK)
- [x] 8. Accessibility: minute − / + buttons named; test scans every screen
- [x] 9. Secret scan (history + APK): none. Size and startup checked; dependencies listed
- [x] 10. Report: `claude/bug-hunt-performance-2026-12-01.md` (Salaad project). Tests 413 → 444, CI green

## Earlier: bring back the Tile widget, flat colours (PR #1, branch `widgets-12`)

📍 Now: Step 4 of 4 — Done
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: Tile back in the widget list; no gradients; highlights the next prayer; badge pills match the palette
⏭️ Next: CI, then install on your phone and look
⚠️ Waiting for me: look at it on the phone; make the repo private again
⏱️ Time left (estimate): none

- [x] 1. Tile back in the widget list (7 widgets listed)
- [x] 2. All 7 palettes: flat rim and face, same colours as the swatches in Settings; gloss layer removed (test)
- [x] 3. The highlighted row is the prayer the countdown points to (test); large badge pills in palette colours
- [x] 4. Pictures of all 7 palettes × 4 sizes checked; README, spec and release notes say 7

## Earlier: show only the best 6 widgets (PR #1, branch `widgets-12`)

📍 Now: Step 3 of 3 — Done
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: widget list shows 6; the other 5 are hidden but keep their code; test added; all checks pass
⏭️ Next: CI on the PR, then your look on the phone
⚠️ Waiting for me: make the repo private again
⏱️ Time left (estimate): none

- [x] 1. Picked 6: Today, Countdown, Clock, Calendar, Ayah & Dua, Quran Radio
- [x] 2. Hidden (code kept, placed ones keep working): Minimal, Glass, Mihrab, Tile, Horizon
- [x] 3. Test checks the exact list (failed before, passes after); README, spec and release notes say 6

## Earlier: fix the widget bugs from your phone test (PR #1, branch `widgets-12`)

📍 Now: Step 6 of 6 — Done
📊 Progress: ▓▓▓▓▓▓▓▓▓▓ 100% done / 0% left
✅ Just finished: fixed build installed on your Samsung A16; all 8 widgets show once and correctly after 2 minutes of updates; CI green
⏭️ Next: your own look at the widgets (resize Horizon to 2x1), then merge PR #1
⚠️ Waiting for me: make the repo private again
⏱️ Time left (estimate): none

- [x] 1. Read the phone: Samsung A16 (Android 16), 8 Salaad widgets, no crashes in the log
- [x] 2. Main bug: every update (each minute) added another copy of the content. Fixed in `W2.build`; `W2ReapplyTest` failed before (64 of 64 layouts) and passes after (0 of 64). Fixes Today, Countdown, Minimal, Glass and Clock
- [x] 3. Hilal removed from the widget list; placed Hilal / Celestial widgets show Today (11 widgets now)
- [x] 3b. Horizon: new 2x1 layout; bigger sizes show a big countdown in the left section (it was 0 pixels tall)
- [x] 4. Installed as an update on your phone (release build); screenshots of every home page after 2 minutes
- [x] 5. Phone check: Today, Countdown, Minimal, Glass, Clock, Calendar and Horizon each show once, nothing stacked; the Clock shows the time
- [x] 6. CI green (with the new update test), report updated

## Earlier: 12 resizable widgets in the app language (PR #1, branch `widgets-12`)

📍 Now: Step 9 of 9 — Waiting for your phone test
📊 Progress: ▓▓▓▓▓▓▓▓▓░ 95% done / 5% left
✅ Just finished: art widgets mirror in Arabic; Glass readable on any wallpaper; screenshot sheets; report updated; CI green
⏭️ Next: your phone checklist on an internal-testing build, then merge and staged rollout
⚠️ Waiting for me: the phone test; make the repo private
⏱️ Time left (estimate): your phone test (about 1 hour)

- [x] 1. Inventory of the 17 widgets; 12 approved; removed 6 stay working and hidden (Android 9+)
- [x] 2. Baseline pushed; branch `widgets-12`; draft PR #1; CI green
- [x] 3. Design system (`widget/v2/W2.kt`): light, dark, follow phone, Material You, opacity
- [x] 4. Today, Countdown, Minimal, Glass, Clock: a layout per size; larger font → simpler layout
- [x] 4b. Art widgets keep their look; mirror correctly in Arabic (110 texts aligned by widget direction)
- [x] 5. Widget settings when placing, reconfigurable, live preview
- [x] 6. Old providers draw their replacement; hidden from the picker on 9+
- [x] 7. Previews, TalkBack, names and descriptions in 5 languages (drafts for review)
- [x] 8. Tests: 55 Kotlin, all Flutter, 900+ renders without cut text, next prayer across midnight/time zones
- [x] 9. Report and phone checklist (Salaad project), version 1.80.0 (180), release notes, rollout plan
- [ ] 10. Phone test (you), then merge and staged rollout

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
