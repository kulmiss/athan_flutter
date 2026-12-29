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
}
