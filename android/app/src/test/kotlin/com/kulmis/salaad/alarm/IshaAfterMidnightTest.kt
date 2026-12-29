package com.kulmis.salaad.alarm

import com.kulmis.salaad.engine.PrayerEngine
import com.kulmis.salaad.widget.NextPrayer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * In early summer, north of about 48°, Isha comes after midnight. Paris,
 * 21 June 2027 (Muslim World League, middle-of-the-night rule): Isha is
 * 23:07 UTC = 01:07 local on 22 June; the next Fajr is 01:52.
 *
 * The alarms are re-armed at 00:01 from "today". Starting at the new date
 * dropped last evening's Isha, so its Athan never sounded; the widget also
 * showed Fajr as next. Both must still see yesterday's Isha.
 */
class IshaAfterMidnightTest {
    private val mwl = PrayerEngine.Params(fajrAngle = 18.0, ishaAngle = 17.0, ishaMinutes = 0,
        maghribAngle = 0.0, highLat = 0, offsets = IntArray(6))
    private fun paris(d: Int) = PrayerEngine.compute(2027, 6, d, 48.8566, 2.3522, mwl)

    private val june21 = paris(21)
    private val june22 = paris(22)
    private val isha = june21[5]
    /** 00:05 local (UTC+2) on 22 June. */
    private val now = PrayerEngine.utcMidnight(2027, 6, 21) + (22 * 60 + 5) * 60_000L

    @Test fun ishaReallyIsAfterMidnight() {
        assertTrue("Isha 21 June is after local midnight", isha > now)
        assertTrue("and before the next Fajr", isha < june22[0])
    }

    @Test fun reArmingAfterMidnightKeepsYesterdaysIsha() {
        // The days the scheduler arms, relative to today (22 June).
        val byDay = mapOf(-1 to june21, 0 to june22)
        val pending = AlarmScheduler.pendingPrayers(now) { d -> byDay[d] ?: LongArray(6) { PrayerEngine.UNDEFINED } }
        assertTrue("yesterday's Isha is armed", pending.any { it.day == -1 && it.prayer == 5 && it.at == isha })
        assertEquals("it is the next alarm", isha, pending.minOf { it.at })
    }

    @Test fun widgetShowsYesterdaysIshaAsNext() {
        val r = NextPrayer.at(june22, paris(23)[0], now, yesterday = june21)
        assertEquals(5, r.next)
        assertEquals(isha, r.nextAt)
        assertEquals("Maghrib's interval is in progress", 4, r.current)
        assertEquals(june21[4], r.prevAt)
        assertEquals(false, r.tomorrow)
    }

    @Test fun afterYesterdaysIshaTheDayIsNormalAgain() {
        val later = isha + 60_000L
        val r = NextPrayer.at(june22, paris(23)[0], later, yesterday = june21)
        assertEquals(0, r.next) // today's Fajr
        assertEquals(june22[0], r.nextAt)
    }

    /**
     * East of its time zone's meridian, Fajr can come before midnight: Kazan
     * (Moscow time), 22 June 2027, middle of the night: Fajr 23:45 on the 21st.
     * At 23:50 the "next" prayer was that Fajr, already past.
     */
    @Test fun fajrBeforeMidnightIsNotShownAsNext() {
        fun kazan(d: Int) = PrayerEngine.compute(2027, 6, d, 55.79, 49.12, mwl)
        val june21 = kazan(21)
        val june22 = kazan(22)
        val at2350 = PrayerEngine.utcMidnight(2027, 6, 21) + (20 * 60 + 50) * 60_000L // 23:50 UTC+3
        assertTrue("Fajr of the 22nd is before midnight, already past", june22[0] < at2350)
        val r = NextPrayer.at(june21, june22, at2350, yesterday = kazan(20))
        assertTrue("the next prayer is still ahead", r.nextAt > at2350)
        assertEquals("Sunrise of the 22nd", 1, r.next)
        assertEquals(june22[1], r.nextAt)
        assertTrue(r.tomorrow)
        assertEquals("tomorrow's Fajr has started", 0, r.current)
    }

    /** The widget list shows tomorrow's time in the next prayer's own row, not always in Fajr's. */
    @Test fun widgetListPutsTomorrowsTimeInTheRightRow() {
        fun kazan(d: Int) = PrayerEngine.compute(2027, 6, d, 55.79, 49.12, mwl)
        val june21 = kazan(21)
        val june22 = kazan(22)
        val at2350 = PrayerEngine.utcMidnight(2027, 6, 21) + (20 * 60 + 50) * 60_000L
        val r = NextPrayer.at(june21, june22, at2350, yesterday = kazan(20))
        val rows = com.kulmis.salaad.widget.WidgetUpdater.rowTimes(june21, r.next, r.nextAt, r.tomorrow)
        assertEquals("Fajr row keeps today's Fajr", june21[0], rows[0])
        assertEquals("Sunrise row shows tomorrow's", june22[1], rows[1])
        // The usual case after Isha: tomorrow's Fajr in the Fajr row.
        val afterIsha = june21[5] + 60_000L
        val r2 = NextPrayer.at(june21, longArrayOf(june21[5] + 3_600_000L, june22[1], june22[2], june22[3], june22[4], june22[5]), afterIsha, kazan(20))
        val rows2 = com.kulmis.salaad.widget.WidgetUpdater.rowTimes(june21, r2.next, r2.nextAt, r2.tomorrow)
        assertEquals(0, r2.next)
        assertEquals(june21[5] + 3_600_000L, rows2[0])
    }
}

