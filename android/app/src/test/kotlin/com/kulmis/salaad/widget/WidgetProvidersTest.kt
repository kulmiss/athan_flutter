package com.kulmis.salaad.widget

import com.kulmis.salaad.L10n
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetProvidersTest {
    /** The minute tick was cancelled when only Hilal, Horizon or Honeycomb was placed. */
    @Test fun everyDesignHasOneProviderInTheTickList() {
        for (d in WidgetUpdater.Design.values()) {
            assertTrue("$d missing", WidgetUpdater.PRAYER_PROVIDERS.containsKey(d))
        }
        assertEquals(WidgetUpdater.Design.values().size, WidgetUpdater.PRAYER_PROVIDERS.values.toSet().size)
        assertTrue(HilalWidgetProvider::class.java in WidgetUpdater.PRAYER_PROVIDERS.values)
        assertTrue(HorizonWidgetProvider::class.java in WidgetUpdater.PRAYER_PROVIDERS.values)
        assertTrue(HoneycombWidgetProvider::class.java in WidgetUpdater.PRAYER_PROVIDERS.values)
    }

    /** Widgets mirror for the app language, whatever the phone language is. */
    @Test fun onlyArabicIsRightToLeft() {
        assertTrue(L10n.isRtl("ar"))
        for (l in listOf("en", "so", "am", "om")) assertFalse(l, L10n.isRtl(l))
    }
}
