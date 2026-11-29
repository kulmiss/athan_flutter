package com.kulmis.salaad

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Widgets fell back to English some minutes after a language switch. */
class L10nCacheTest {
    @Test fun reusesWhenStillTheChosenLanguage() =
        assertTrue(L10n.canReuse("so", "so", "so"))

    @Test fun rebuildsWhenAndroidResetTheCachedLocale() =
        assertFalse(L10n.canReuse("so", "en", "so"))

    @Test fun rebuildsWhenTheLanguageChanged() =
        assertFalse(L10n.canReuse("en", "en", "am"))

    @Test fun rebuildsWhenNothingCached() =
        assertFalse(L10n.canReuse(null, null, "ar"))

    @Test fun rebuildsWhenLocaleUnknown() =
        assertFalse(L10n.canReuse("om", null, "om"))
}
