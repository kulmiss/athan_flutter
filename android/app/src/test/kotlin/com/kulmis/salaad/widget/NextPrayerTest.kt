package com.kulmis.salaad.widget

import com.kulmis.salaad.engine.PrayerEngine
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Locale
import java.util.TimeZone

class NextPrayerTest {
    private val H = 3_600_000L
    private val M = 60_000L
    private val day0 = 1_795_000_000_000L - (1_795_000_000_000L % (24 * H)) // a UTC midnight
    /** Fajr 4:52, Sunrise 6:11, Dhuhr 12:16, Asr 15:37, Maghrib 18:21, Isha 19:28 (UTC here). */
    private fun times(day: Long) = longArrayOf(
        day + 4 * H + 52 * M, day + 6 * H + 11 * M, day + 12 * H + 16 * M,
        day + 15 * H + 37 * M, day + 18 * H + 21 * M, day + 19 * H + 28 * M,
    )
    private val today = times(day0)
    private val tomorrow = times(day0 + 24 * H)

    @Test fun afterMidnightBeforeFajr() {
        val r = NextPrayer.at(today, tomorrow[0], day0 + 30 * M)
        assertEquals(-1, r.current)
        assertEquals(0, r.next)
        assertFalse(r.tomorrow)
        assertEquals(today[0], r.nextAt)
        assertEquals(today[5] - 24 * H, r.prevAt) // yesterday's Isha
    }

    @Test fun duringTheDay() {
        val r = NextPrayer.at(today, tomorrow[0], day0 + 13 * H)
        assertEquals(2, r.current)
        assertEquals(3, r.next)
        assertEquals(today[3], r.nextAt)
        assertEquals(today[2], r.prevAt)
    }

    @Test fun exactlyAtAPrayerTimeThatPrayerHasStarted() {
        val r = NextPrayer.at(today, tomorrow[0], today[3])
        assertEquals(3, r.current)
        assertEquals(4, r.next)
    }

    @Test fun afterIshaTheNextIsTomorrowsFajr() {
        val r = NextPrayer.at(today, tomorrow[0], day0 + 23 * H)
        assertEquals(5, r.current)
        assertEquals(0, r.next)
        assertTrue(r.tomorrow)
        assertEquals(tomorrow[0], r.nextAt)
        assertEquals(today[5], r.prevAt)
    }

    /** One second before and after midnight the next prayer is the same instant. */
    @Test fun acrossMidnightTheNextPrayerDoesNotJump() {
        val before = NextPrayer.at(today, tomorrow[0], day0 + 24 * H - 1000)
        val after = NextPrayer.at(tomorrow, times(day0 + 48 * H)[0], day0 + 24 * H + 1000)
        assertEquals(before.nextAt, after.nextAt)
        assertEquals(0, after.next)
        assertFalse(after.tomorrow)
    }

    @Test fun highLatitudeWithoutIsha() {
        val t = today.copyOf().also { it[5] = PrayerEngine.UNDEFINED }
        val r = NextPrayer.at(t, tomorrow[0], day0 + 22 * H)
        assertEquals(4, r.current)
        assertTrue(r.tomorrow)
        assertEquals(tomorrow[0], r.nextAt)
        val early = NextPrayer.at(t, tomorrow[0], day0 + 1 * H)
        assertEquals(t[4] - 24 * H, early.prevAt) // yesterday's Maghrib: the last prayer there was
    }

    @Test fun noTimesAtAllNeverCrashes() {
        val none = LongArray(6) { PrayerEngine.UNDEFINED }
        val r = NextPrayer.at(none, PrayerEngine.UNDEFINED, day0)
        assertEquals(PrayerEngine.UNDEFINED, r.nextAt)
        assertEquals(day0, r.prevAt)
    }

    /** Instants only: the phone's time zone cannot change the answer. */
    @Test fun timeZoneDoesNotChangeTheAnswer() {
        val old = TimeZone.getDefault()
        try {
            val answers = listOf("UTC", "Africa/Mogadishu", "America/New_York", "Asia/Tokyo", "Pacific/Kiritimati").map {
                TimeZone.setDefault(TimeZone.getTimeZone(it))
                NextPrayer.at(today, tomorrow[0], day0 + 13 * H).let { r -> listOf(r.current, r.next, r.nextAt, r.prevAt) }
            }
            assertEquals(1, answers.toSet().size)
        } finally {
            TimeZone.setDefault(old)
        }
    }

    /** Short countdown: rounded up, and Western digits whatever the phone's locale. */
    @Test fun shortCountdownDigitsDoNotFollowThePhoneLocale() {
        val old = Locale.getDefault()
        try {
            for (tag in listOf("en", "ar-EG", "fa-IR", "bn-BD")) {
                Locale.setDefault(Locale.forLanguageTag(tag))
                assertEquals(tag, "01:24", WidgetUpdater.hhmm(84 * M))
                assertEquals(tag, "00:01", WidgetUpdater.hhmm(1000))
                assertEquals(tag, "00:00", WidgetUpdater.hhmm(0))
            }
        } finally {
            Locale.setDefault(old)
        }
    }
}
