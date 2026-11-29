# Google Play release guide: Salaad: Athan & Qibla

Everything you need to publish, in order. Texts in grey boxes are ready to paste into the
Play Console. Rules were checked against Google's pages on 17 November 2026 (links at the end).

---

## 1. What was changed so Play accepts the app

| Rule (Play, Nov 2026) | What the app does now |
| --- | --- |
| New apps must target **Android 16 (API 36)** | `compileSdk` and `targetSdk` are at least 36 (`android/app/build.gradle.kts`). |
| **Exact alarms**: `USE_EXACT_ALARM` only for alarm-clock and calendar apps | Uses **`SCHEDULE_EXACT_ALARM`** on every Android version. `USE_EXACT_ALARM` is removed (also from libraries). The user allows it in the onboarding "Reliable alarms" step and in Settings → Reliability. Without it the Athan still plays, a few minutes late in deep sleep. No Play declaration is needed for `SCHEDULE_EXACT_ALARM`. |
| **Full-screen intent** only for alarm and calling apps | **Not used.** The Athan shows a high-priority (heads-up) notification with a Stop button and plays as media. |
| **Battery optimisation** request only for allowed app types | `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` **is declared** (your choice) so "Fix" shows Android's one-tap "Allow" popup. It is only shown when the user taps Fix. Play lists acceptable uses and may question it for a prayer app. **If asked:** "The core feature is a time-critical Athan at each prayer time. Many phones (Tecno, Infinix, Xiaomi, Samsung) delay or kill alarms of battery-optimised apps, so users miss prayers. The exemption is requested only when the user taps Fix in the Reliability checklist." **If rejected:** delete that one line from `AndroidManifest.xml` and upload again; Fix then opens Salaad's own battery page (Unrestricted) instead. |
| **Foreground services** must have a type and a declaration | Athan and Quran Radio: `mediaPlayback`. "Keep the Athan running": `specialUse`, now **off by default** (user turns it on). Declaration texts in section 4. |
| **Location**: foreground only, coarse is enough | Coarse location only; precise and background location are removed from the merged manifest. A city can be chosen instead. |
| **Notifications** (Android 13+) | Asked in onboarding with the reason shown ("to show the Athan and its Stop button"). |
| **Advertising ID** | Removed (`AD_ID` permission removed, ad signals off). |
| **Target audience / ads** | No ads. Not designed for children. |

Automatic checks: `test/play_policy_test.dart` fails if any of these come back (for example a
library adding `USE_EXACT_ALARM`).

---

## 2. Every permission and why

| Permission | Why | Asked at runtime? |
| --- | --- | --- |
| `INTERNET` | Quran Radio (only while it plays), Firebase crash reports / statistics / announcements (when on), in-app update and review (through Google Play) | No |
| `ACCESS_COARSE_LOCATION` | Work out prayer times and the Qibla for where you are (optional; a city can be picked instead) | Yes, only when you tap "Use GPS" |
| `RECEIVE_BOOT_COMPLETED` | Set the Athan alarms again after the phone restarts | No |
| `SCHEDULE_EXACT_ALARM` | Play the Athan at the exact minute | User allows it in "Alarms & reminders" |
| `POST_NOTIFICATIONS` | Show the Athan notification with its Stop button, reminders, radio controls | Yes (Android 13+) |
| `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | Play the Athan and Quran Radio with the screen off | No |
| `FOREGROUND_SERVICE_SPECIAL_USE` | Optional "Keep the Athan running" (off by default) | No |
| `WAKE_LOCK` | Keep the phone awake while the Athan plays | No |
| `VIBRATE` | Vibrate with reminders | No |
| `ACCESS_NOTIFICATION_POLICY` | Optional "Silent during prayer" (Do Not Disturb access) | User allows it in system settings |

Libraries add a few normal permissions (for example `ACCESS_NETWORK_STATE` and the Firebase
Cloud Messaging receiver). Check the final list in Android Studio: open `AndroidManifest.xml` →
**Merged Manifest** tab.

---

## 3. Data safety form (Play Console → App content → Data safety)

Firebase crash reports, usage statistics and announcements are **on by default** (your choice)
and can be turned off any time in Settings → Privacy & data.

**Does your app collect or share any of the required user data types?** Yes
**Is all of the user data collected by your app encrypted in transit?** Yes
**Do you provide a way for users to request that their data is deleted?** Yes. Answer: users can
turn collection off in the app; crash reports are deleted after 90 days and statistics after 2
months. (If Play asks for a deletion link, use your privacy page and email.)

| Data type | Collected | Shared | Optional? | Purpose |
| --- | --- | --- | --- | --- |
| App info and performance → **Crash logs** | Yes | No | Yes (user can turn off) | App functionality, Analytics |
| App info and performance → **Diagnostics** | Yes | No | Yes | App functionality, Analytics |
| App activity → **App interactions** | Yes | No | Yes | Analytics |
| Device or other IDs → **Device or other IDs** (Firebase installation ID) | Yes | No | Yes | Analytics, App functionality (announcements) |
| Location (approximate / precise) | **No** (stays on the phone) | No | | |
| Personal info, financial, health, messages, photos, contacts, files, calendar, audio | No | No | | |

"Shared" is No because Google Firebase processes the data for you as a service provider.
Data processed only on the phone (location, settings) does not count as collected.

---

## 4. Foreground service declarations (App content → Foreground services)

**Type: Media playback** (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`)

> Salaad plays the Athan (the Islamic call to prayer) at each prayer time the user has turned on,
> and plays live Quran Radio when the user presses Play. Both must keep playing with the screen
> off or the phone locked. The notification shows a Stop button the whole time.
>
> User impact if the task is deferred or interrupted: the Athan would start late or be cut off,
> so the user misses the prayer time they asked to be told about; the radio the user started
> would stop.

**Type: Special use** (`FOREGROUND_SERVICE_SPECIAL_USE`, subtype in the manifest)

> "Keep the Athan running" is an optional setting, off by default, that the user turns on in
> Settings → Reliability. It shows an ongoing notification with a live countdown to the next
> prayer time, and keeps the prayer alarms reliable on phones whose battery manager closes
> background apps (common on Tecno, Infinix, itel and Xiaomi phones in our users' countries).
> The user can turn it off in the app or long-press the notification.
>
> User impact if deferred or interrupted: on those phones the system can remove the app's
> alarms, so the Athan does not sound at the prayer time.

**Demo video (record on your phone, 60–90 s, upload unlisted to YouTube):**
1. Open Salaad. Show the Today screen and the next prayer.
2. Settings → Athan: pick a voice, press ▶ to preview, then Stop.
3. Settings → Reliability → "Test the Athan" → lock the phone. The Athan plays with the screen
   off; show the notification and press Stop.
4. Home → Quran Radio → Play, lock the phone, show it keeps playing, press Stop in the
   notification.
5. Settings → Reliability → turn on "Keep the Athan running"; pull down the notification bar to
   show the countdown notification; turn it off again.

---

## 5. Other App content answers

| Question | Answer |
| --- | --- |
| Privacy policy | Your public URL (see section 8) |
| App access | All functionality is available without special access (no login) |
| Ads | **No**, the app has no ads |
| Content rating (IARC) | Category: **All other app types** (utility). Violence, sexuality, language, controlled substances, gambling: **No** to all. Users interact or exchange content: **No**. Shares the user's location with other users: **No**. Digital purchases: **No**. Expected rating: Everyone / PEGI 3 |
| Target audience | **13–15, 16–17, 18 and over** (not under 13; under 13 brings the Families policy) |
| News app | No |
| Government app | No |
| Financial features | None |
| Health app | No |
| Exact alarm declaration | Not needed (the app uses `SCHEDULE_EXACT_ALARM`, not `USE_EXACT_ALARM`) |

---

## 6. Store listing

**App name** (28/30): `Salaad: Prayer Times & Athan` (or `Salaad: Athan & Qibla`, 21/30)
**Category:** Lifestyle · **Tags:** Prayer, Religion, Islamic
**Contact email:** info@kulmiss.com · **Website:** your privacy page or project page

English short and full description: `tools/store/listing_en.md`.
Somali: `tools/store/listing_so.md` (have a native speaker read it before you publish).

**Phone screenshots (dark theme, upload these):** `store/screenshots_dark/en/01_home.png` … `08_reliability.png`,
1080 × 1920 PNG, in this order. Design: the app's dark colours, a bold headline with one gold word,
the real screen in a gold-rimmed phone, and a large pop-out close-up of the key part (crop boxes in `SHOTS`).
Remake after app changes:
```
TZ=Africa/Mogadishu SALAAD_STORE=build/store_raw_dark SALAAD_STORE_LANG=en SALAAD_STORE_THEME=dark flutter test test/store_shots_test.dart
python3 tools/store/screenshots_dark.py en
```

**Other graphics** (in `store/play_v2/`):

| Asset | File |
| --- | --- |
| App icon 512×512 | `assets/icon/512/play_store_icon_512.png` |
| Feature graphic 1024×500 | `feature_graphic_v2_1024x500.png` (night look) or `feature_graphic_1024x500.png` (cream) |
| Phone screenshots (7, 1080×1920, English) | `01_home_light_dark.png` … `07_widget_styles.png` |
| Promo video | Upload `salaad_promo_islam_sobhy.mp4` to YouTube, paste the link |

For the Somali listing you can reuse the English screenshots, or make Somali ones with
`SALAAD_STORE_LANG=so` (see README → Store screenshots).

---

## 7. New personal developer account: closed test first

If your Play developer account is a **personal** account created after 13 November 2023, you
must run a **closed test with at least 12 testers who stay opted in for 14 days in a row** before
you can apply for production. Organisation accounts don't need this.

1. Play Console → your app → **Testing → Closed testing** → Create track (or use "Alpha").
2. **Testers** tab → create an email list with at least 12 Gmail addresses (aim for 15–20, in
   case someone leaves).
3. **Create new release** → upload `app-release.aab` → roll out to the closed track.
4. Wait for review, then copy the **opt-in link** and send it to the testers. Each tester opens
   the link, taps "Become a tester", then installs Salaad **from Play** (not an APK).
5. Ask testers to keep the app installed and open it every few days for 14 days. If the count
   drops below 12 the 14 days can restart.
6. After 14 days: **Dashboard → Apply for production**. Answer the questions honestly and in
   detail (who tested, what feedback you got, what you fixed).

---

## 8. Privacy policy URL

The public pages are made from the app's own texts, in all 5 languages:
`python3 tools/store/make_privacy_page.py`. It writes two versions:

- **Recommended: the Salaad website** (`C:\laragon\www\salaad`, see its `docs/deploy.md`). Privacy policy URL
  **`https://salaad.kulmiss.com/en/privacy/`**, terms **`https://salaad.kulmiss.com/en/terms/`**. Same texts as the app,
  in 5 languages; the app's "Read online" opens them.
- **Backup — PHP (for kulmiss.com):** `web/legal/` = `privacy.php`, `terms.php`, `legal.php`, `texts.json`.
  Upload the 4 files to one folder on your site, for example `kulmiss.com/salaad/`. Your URL is
  then **`https://kulmiss.com/salaad/privacy.php`**. The page shows the visitor's language by
  itself (from the browser); `?lang=so`, `?lang=ar`, `?lang=om`, `?lang=am` force one. Needs
  PHP 7.4+, no database.
- **Static HTML (GitHub Pages or any host without PHP):** `docs/privacy/` and `docs/terms/`.

Paste the privacy URL in App content → Privacy policy and in the store listing. Re-run the
script and upload again whenever the in-app privacy text changes.

---

## 9. Build and upload

1. Raise the version in `pubspec.yaml` for every upload (`1.0.0+1` → `1.0.1+2`; the number after
   `+` must always grow).
2. `android/key.properties` and `android/upload-keystore.jks` must exist (made 17 Nov 2026; back
   them up).
3. Build:
   ```
   flutter clean
   flutter pub get
   flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
   ```
   Upload `build/app/outputs/bundle/release/app-release.aab`.
4. Upload Dart symbols to Crashlytics (needs the Firebase CLI):
   `firebase crashlytics:symbols:upload --app=<mobilesdk_app_id from google-services.json> build/symbols`
5. First upload: accept **Play App Signing**.
6. **16 KB pages check:** Play Console → your release → App bundle explorer → "Memory page size"
   must say supported. In Android Studio: Build → Analyze APK → open the APK → the lib folder
   shows a warning if a library is not 16 KB aligned. The app's only native code is Flutter's own
   engine (no plugin ships `.so` files).
7. **Size per device:** App bundle explorer → "Download size" per device type (expected about
   10–14 MB on a 64-bit phone; Play reports the exact figure).

---

## 10. Test on your phones before you submit

1. **Fresh install** (uninstall first): pick a language, go through onboarding, allow
   notifications, tap "Reliable alarms" → allow "Alarms & reminders", tap Fix on battery and
   tap **Allow**. Then, on a second phone, tap **Deny** and Fix again: Salaad's battery page
   should open; choose **Unrestricted**. The tick should turn green when you come back.
2. **Athan on time:** Settings → Reliability → "Test the Athan", lock the phone, wait. Then leave
   the phone locked through one real prayer time. Check it starts on the minute and Stop works
   (also with the volume buttons).
3. **Deep sleep:** leave the phone untouched for 3+ hours before a prayer (screen off, not
   charging). The Athan must still play.
4. **Restart:** restart the phone, don't open the app, wait for the next prayer.
5. **Silent and Do Not Disturb:** set the phone to silent; check the Athan follows your "Play on
   silent" choice.
6. **Without the exact-alarm permission:** turn it off in system settings; the Reliability page
   must show it and the Athan should still come (maybe a few minutes late).
7. **Languages:** switch to Arabic (right-to-left), Somali and Amharic; check notifications and
   widgets follow.
8. **Offline:** airplane mode: prayer times, Athan, Qibla must work; radio shows it can't connect.
9. **Firebase:** with internet on, open the app, then check Firebase console → Crashlytics and
   Analytics → DebugView (see README → Firebase). Send a test message to topic `all`.
10. **Your phone brands:** repeat test 3 on a Tecno/Infinix/itel and a Samsung or Xiaomi if you
    can; follow the brand guide linked in Reliability if the Athan is late.

---

## Sources

- Target API level: https://developer.android.com/google/play/requirements/target-sdk
- Exact alarms: https://developer.android.com/training/scheduling/alarms
- Full-screen intent limits: https://source.android.com/docs/core/permissions/fsi-limits
- Foreground service declarations: https://support.google.com/googleplay/android-developer/answer/13392821
- Device and network abuse policy (power management, FGS): https://support.google.com/googleplay/android-developer/answer/16559646
- Closed testing for new personal accounts: https://support.google.com/googleplay/android-developer/answer/14151465
- 16 KB page sizes: https://developer.android.com/guide/practices/page-sizes

## Pre-review check: "Required hardware feature declarations"

Play said `android.hardware.screen.portrait` restricts the app (Phone, Tablet, Desktop, XR).
Cause: the app is portrait-only (`screenOrientation="portrait"`), and Play then treats a
portrait screen as required. Fix (from 1.70.0+170): the manifest declares
`<uses-feature android:name="android.hardware.screen.portrait" android:required="false" />`.
`test/play_policy_test.dart` checks that no hardware feature is ever required.

## Release 1.80.0 (180): widgets

Salaad is live, so this goes out in steps. Release notes: `tools/store/release_notes_1.80.md`.

1. **Build** (version is already `1.80.0+180` in `pubspec.yaml`):
   `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols`
2. **Internal testing first.** Upload the `.aab` to Testing → Internal testing, install it on your
   phone from the Play link, and go through the phone checklist (Salaad project,
   `claude/widgets-phone-test.md`). Also install it over the old version on a phone that
   already has widgets placed: none may show "Problem loading widget".
3. **Production, staged:** create the Production release from the same build and start at
   **10 %**. Wait 2–3 days, then **50 %**, then **100 %**.
4. **Watch before each step:** Play Console → Quality → Android vitals (crash rate and ANRs, compared
   with 1.70) and Firebase Crashlytics (filter by version 1.80.0; look for anything in
   `com.kulmis.salaad.widget`). If crashes rise or widget errors appear, **halt the rollout**
   (Production → Manage → Halt) and fix first.
5. App size: 1.70 arm64 APK 52.0 MB → 1.80 about 52.1 MB.
