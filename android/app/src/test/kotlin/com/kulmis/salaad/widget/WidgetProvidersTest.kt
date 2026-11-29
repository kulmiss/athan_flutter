package com.kulmis.salaad.widget

import com.kulmis.salaad.L10n
import com.kulmis.salaad.widget.WidgetUpdater.Look
import com.kulmis.salaad.widget.v2.W2Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetProvidersTest {
    private val p = WidgetUpdater.PRAYER_PROVIDERS

    /** One list drives rendering and the minute tick: every placed widget keeps its countdown fresh. */
    @Test fun everyPrayerWidgetIsInTheList() {
        val all = listOf(
            PrayerWidgetProvider::class.java, CountdownWidgetProvider::class.java, PillWidgetProvider::class.java,
            LineWidgetProvider::class.java, ClockWidgetProvider::class.java, MihrabWidgetProvider::class.java,
            TileWidgetProvider::class.java, CalendarWidgetProvider::class.java, HilalWidgetProvider::class.java,
            HorizonWidgetProvider::class.java, MosaicWidgetProvider::class.java, HoneycombWidgetProvider::class.java,
            ShamsaWidgetProvider::class.java, LanternWidgetProvider::class.java, CelestialWidgetProvider::class.java,
            OrbitWidgetProvider::class.java,
        )
        assertEquals(all.toSet(), p.keys)
    }

    /** The 6 merged widgets draw the widget they merged into (placed ones keep working). */
    @Test fun mergedWidgetsDrawTheirReplacement() {
        assertEquals(Look.New(W2Kind.TODAY), p[MosaicWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.TODAY), p[HoneycombWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.COUNTDOWN), p[ShamsaWidgetProvider::class.java])
        assertEquals(p[MihrabWidgetProvider::class.java], p[LanternWidgetProvider::class.java])
        assertEquals(p[HilalWidgetProvider::class.java], p[CelestialWidgetProvider::class.java])
        assertEquals(p[HorizonWidgetProvider::class.java], p[OrbitWidgetProvider::class.java])
    }

    @Test fun theNewDesigns() {
        assertEquals(Look.New(W2Kind.TODAY), p[PrayerWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.COUNTDOWN), p[CountdownWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.MINIMAL), p[PillWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.GLASS), p[LineWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.CLOCK), p[ClockWidgetProvider::class.java])
        // 12 widgets in the picker = 10 prayer designs here + Ayah & Dua + Quran Radio.
        assertEquals(10, p.size - 6)
    }

    /** Widgets mirror for the app language, whatever the phone language is. */
    @Test fun onlyArabicIsRightToLeft() {
        assertTrue(L10n.isRtl("ar"))
        for (l in listOf("en", "so", "am", "om")) assertFalse(l, L10n.isRtl(l))
    }
}
