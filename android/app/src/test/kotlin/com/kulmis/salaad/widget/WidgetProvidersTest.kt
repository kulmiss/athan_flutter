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

    /** The merged widgets draw the widget they merged into (placed ones keep working). */
    @Test fun mergedWidgetsDrawTheirReplacement() {
        assertEquals(Look.New(W2Kind.TODAY), p[MosaicWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.TODAY), p[HoneycombWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.COUNTDOWN), p[ShamsaWidgetProvider::class.java])
        assertEquals(p[MihrabWidgetProvider::class.java], p[LanternWidgetProvider::class.java])
        // Hilal's design was removed; placed Hilal / Celestial widgets show Today.
        assertEquals(Look.New(W2Kind.TODAY), p[HilalWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.TODAY), p[CelestialWidgetProvider::class.java])
        assertFalse(WidgetUpdater.Design.values().any { it.name == "HILAL" })
        assertEquals(p[HorizonWidgetProvider::class.java], p[OrbitWidgetProvider::class.java])
    }

    @Test fun theNewDesigns() {
        assertEquals(Look.New(W2Kind.TODAY), p[PrayerWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.COUNTDOWN), p[CountdownWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.MINIMAL), p[PillWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.GLASS), p[LineWidgetProvider::class.java])
        assertEquals(Look.New(W2Kind.CLOCK), p[ClockWidgetProvider::class.java])
        // 16 prayer-widget classes stay registered so placed widgets keep working. Only 5 are in
        // the widget list (Today, Countdown, Clock, Calendar, Tile); the exact list is checked in
        // test/widget_resources_test.dart.
        assertEquals(16, p.size)
    }

    /** Tile highlights the prayer its countdown points to; the other art widgets the current one. */
    @Test fun tileHighlightsTheNextPrayer() {
        // 4:00 PM: current Asr (3), next Maghrib (4).
        assertEquals(4, WidgetUpdater.highlightRow(tile = true, current = 3, next = 4))
        assertEquals(3, WidgetUpdater.highlightRow(tile = false, current = 3, next = 4))
        // After Isha: the countdown is to tomorrow's Fajr, so Fajr is highlighted.
        assertEquals(0, WidgetUpdater.highlightRow(tile = true, current = 5, next = 0))
    }

    /**
     * Before a location is set, art widgets (Tile, Calendar, Mihrab, Horizon)
     * showed their layouts' sample texts: fake prayer times like "Fajr 04:52".
     * They show the "Open Salaad to set your location" card instead.
     */
    @Test fun artWidgetsWithoutALocationShowTheSetLocationCard() {
        for (d in WidgetUpdater.Design.values()) {
            assertEquals(d.name, Look.New(W2Kind.TODAY), WidgetUpdater.lookFor(Look.Old(d), hasLocation = false))
            assertEquals(d.name, Look.Old(d), WidgetUpdater.lookFor(Look.Old(d), hasLocation = true))
        }
        assertEquals(Look.New(W2Kind.CLOCK), WidgetUpdater.lookFor(Look.New(W2Kind.CLOCK), hasLocation = false))
    }

    /** Widgets mirror for the app language, whatever the phone language is. */
    @Test fun onlyArabicIsRightToLeft() {
        assertTrue(L10n.isRtl("ar"))
        for (l in listOf("en", "so", "am", "om")) assertFalse(l, L10n.isRtl(l))
    }
}
