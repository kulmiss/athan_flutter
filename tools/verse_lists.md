# Verse lists for the Ayah of the Day and Dua of the Day cards

Approved by the owner on 16 Nov 2026, to be shown to the imam/scholar.
**Edit this file to change the lists, then rebuild the app data:**

```
python3 tools/quran/fetch_verses.py           # download + bundle (needs internet)
python3 tools/quran/fetch_verses.py --verify  # re-download and compare, fails on any difference
```

Rules
- References only. The text is never typed by hand or by AI. It is downloaded
  verbatim from Tanzil (Arabic, Uthmani) and QuranEnc.com (meanings).
- One line per card: `- sura:ayah` or `- sura:from-to` (a range is one card).
- Order does not matter for the daily pick; every card is shown once before
  any card repeats.
- Dua list: only du'as that are in the Qur'an. Hadith du'as come later, from a
  licensed text the owner provides.

Meanings (QuranEnc.com)
- English: english_saheeh (Saheeh International, Noor International Center)
- Somali: somali_yacob (Abdullah Hasan Yaqoub)
- Afaan Oromo: oromo_rwwad (Rowwad Translation Center)
- Amharic: amharic_zain (Africa Academy)
- Arabic app language: Qur'an text only, no meaning line.

## Ayah of the Day

- 2:45
- 2:152
- 2:153
- 2:186
- 2:222
- 2:255
- 3:31
- 3:134
- 3:139
- 3:173
- 3:190
- 4:28
- 4:110
- 6:162
- 7:56
- 9:51
- 10:62
- 11:6
- 11:114
- 12:87
- 13:28
- 14:7
- 15:9
- 16:18
- 16:97
- 16:128
- 17:9
- 17:82
- 20:14
- 20:46
- 25:63
- 29:45
- 29:69
- 33:41
- 33:42
- 33:56
- 35:15
- 36:58
- 39:53
- 40:60
- 42:19
- 47:7
- 49:10
- 49:13
- 50:16
- 51:56
- 55:13
- 55:60
- 57:4
- 58:11
- 64:11
- 65:3
- 65:7
- 67:2
- 93:3-5
- 94:5-6
- 94:7-8
- 103:1-3
- 112:1-4

## Dua of the Day

- 1:6-7
- 2:127
- 2:128
- 2:201
- 2:250
- 2:286
- 3:8
- 3:9
- 3:16
- 3:38
- 3:53
- 3:147
- 3:193
- 3:194
- 7:23
- 7:126
- 7:151
- 10:85-86
- 11:47
- 12:101
- 14:40
- 14:41
- 17:24
- 17:80
- 18:10
- 20:25-28
- 20:114
- 21:83
- 21:87
- 21:89
- 23:29
- 23:97-98
- 23:109
- 23:118
- 25:65-66
- 25:74
- 26:83-85
- 27:19
- 28:16
- 28:24
- 46:15
- 59:10
- 66:8
- 71:28
