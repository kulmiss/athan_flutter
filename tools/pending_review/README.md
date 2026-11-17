# Pending review: Daily Ayah & Dua

`daily_content.AI_DRAFT_DO_NOT_SHIP.json` was drafted by an AI in an earlier session
(30 ayahs, 25 du'as, with AI-written English meanings). Religious text must not come
from AI, so it is **not shipped**: the home card, the Daily widget and the Iftar du'a
are hidden.

To turn the feature back on with **verified** text:

1. Prepare `assets/data/daily_content.json` yourself (same format: `{"ayahs": [...],
   "duas": [...]}`, each entry `{"ar": "...", "en": "...", "ref": "..."}`), checked
   against a mushaf and the hadith sources.
2. Set `DailyContent.enabled = true` in `lib/data/daily_content.dart`.
3. Re-add the `DailyWidgetProvider` receiver in `AndroidManifest.xml` (see the comment
   there).

Do not edit the draft file to "fix" it; replace it with your own verified file.
