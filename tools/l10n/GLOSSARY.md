# Salaad: translation glossary

These are the key words, and they are used the same way everywhere. A native reviewer who changes one of them here should
change it in every string (search the review CSV).

**Status:** Somali, Afaan Oromo, Amharic and Arabic are drafts written by AI. They are marked **needs native
review** (`@@status` in each `assets/i18n/<lang>.json`). Give `tools/l10n/review/review_<lang>.csv` to a native
speaker, then run `python3 tools/l10n/import_review.py tools/l10n/review/review_<lang>.csv`.

**Never translated:**
- Religious text: Qur'an (Tanzil), du'as, the Athan wording, hadith, dhikr.
- The reciters' names.
- The brand name "Salaad".

Qur'an meanings come only from QuranEnc.com, verbatim.

## Key words

| English | Somali | Afaan Oromo | Amharic | Arabic |
|---|---|---|---|---|
| Prayer | Salaad | Salaata | ሶላት | الصلاة |
| Athan | Aadaan | Azaana | አዛን | الأذان |
| Qibla | Qibla | Qiblaa | ቂብላ | القبلة |
| Reminder | Xasuusin | Yaadachiisa | አስታዋሽ | تذكير |
| Notification | Ogeysiis | Beeksisa | ማሳወቂያ | إشعار |
| Settings | Dejinta | Qindaa'ina | ቅንብሮች | الإعدادات |
| Location | Goobta | Bakka | ቦታ | الموقع |
| City | Magaalo | Magaalaa | ከተማ | مدينة |
| Alarm | Alaarm | Alaarmii | ማንቂያ | منبّه |
| Battery | Batari | Baatirii | ባትሪ | البطارية |
| Silent | Aamusin | Callisuu | ጸጥታ | إسكات / صامت |
| Today / Tomorrow | Maanta / Berri | Har'a / Boru | ዛሬ / ነገ | اليوم / غدًا |
| Off / On | Dami (dansan) / Shid (shidan) | Cufaa / Banaa | ጠፍቷል / በርቷል | إيقاف / تشغيل |
| minute(s) | daqiiqo (daq) | daqiiqaa (daq) | ደቂቃ (ደቂ) | دقيقة (د) |
| hour | saac | sa'aatii (sa'a) | ሰዓት | ساعة (س) |
| Quran Radio | Raadiyaha Quraanka | Raadiyoo Qur'aanaa | የቁርኣን ሬዲዮ | إذاعة القرآن |
| Ayah / Dua | Aayad / Duco | Aayaa / Du'aa | አንቀጽ / ዱዓ | آية / دعاء |
| Hijri (AH) | Hijri (H) | Hijraa (H) | ሂጅራ (ሂ.) | هجري (هـ) |
| Suhoor / Iftar | Suxuur / Afur | Suhuura / Afuura | ሱሑር / ኢፍጣር | السحور / الإفطار |
| AM / PM | sn / gn | WD / WB | ጥዋት / ከሰዓት | ص / م |

## Prayer names, and why

| | Somali | Afaan Oromo | Amharic | Arabic |
|---|---|---|---|---|
| Fajr | **Subax** | **Subii** | **ሱብሒ** | الفجر |
| Sunrise | Qorrax-soo-bax | Ba'a aduu | ፀሐይ መውጫ | الشروق |
| Dhuhr | Duhur | Zuhrii | ዙህር | الظهر |
| Asr | Casar | Asrii | ዐስር | العصر |
| Maghrib | Maqrib | Maghriba | መግሪብ | المغرب |
| Isha | Cishe | Ishaa | ዒሻእ | العشاء |

- **Somali:** these are the names people say every day, from the owner's own list ("Subax/Fajr, Duhur, Casar,
  Maqrib, Cishe"). They're written in standard Somali spelling, so readers in Somalia, Somaliland, Djibouti,
  Ethiopia and Kenya will recognise them.
- **Afaan Oromo:** Oromo Muslims mostly use the Arabic names, adapted to Qubee spelling with an Oromo ending (Subii,
  Zuhrii, Asrii…).
  - *Please confirm:* Zuhrii vs Zuhuraa, and Maghriba vs Magriba.
- **Amharic:** Ethiopian Muslims use the Arabic names written in Ethiopic letters. The spellings follow common
  Ethiopian Islamic usage.
  - *Please confirm:* ሱብሒ vs ፈጅር, ዐስር vs አስር, and ዒሻእ vs ኢሻ.
- **Arabic:** the standard names.
- **Arabic beside other languages:** in the other four languages the Arabic name also shows next to the prayer
  name. It's hidden in the Arabic app, where it would repeat.

## Dates and numbers

- **Calendars:**
  - Gregorian month and weekday names are in each language (CLDR-style names).
  - The Ethiopian calendar is not used. The app shows Gregorian dates plus the Hijri date.
- **Hijri month names** are in each language's usual spelling. In Arabic: محرم … ذو الحجة.
- **Times:**
  - Times follow the app's 12/24-hour setting.
  - In Arabic, Settings → Language → Numbers switches between 0123 (the default) and ٠١٢٣.
- **Number grammar:** plurals follow the CLDR rules for each language. Arabic has zero, one, two, few, many and
  other; Amharic treats 0 and 1 as "one".

## Things I was unsure about (please check)

- **Somali:**
  - "Dejinta" for Settings ("Habaynta" is also used).
  - The short AM/PM forms "sn/gn".
- **Afaan Oromo:**
  - The prayer names above.
  - "Qindaa'ina" for Settings.
  - Month names follow the common list (Amajjii … Muddee); please check the regional spelling.
- **Amharic:** Gregorian month names are transliterated (ጃንዩወሪ …); people in Ethiopia may prefer the Ethiopian
  calendar. That would be a feature, not a translation change.
- **Arabic:** the wording is simple Modern Standard Arabic. It was not reviewed by a native speaker.
