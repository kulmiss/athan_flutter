package com.kulmis.salaad.alarm

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * "Time for Dhuhr" shows the prayer's own time. An alarm that arrives late
 * (phone off, battery saver) used to show the time it arrived instead:
 * Dhuhr at 12:15 delivered at 12:50 said "12:50".
 */
class NotifierTimeTest {
    private val dhuhr = 1_767_000_900_000L // a prayer time (epoch ms)

    @Test fun lateAlarmShowsThePrayerTime() {
        val arrived = dhuhr + 35 * 60_000L
        assertEquals(dhuhr, Notifier.shownTime(at = dhuhr, now = arrived))
    }

    @Test fun onTimeAlarmShowsThePrayerTime() {
        assertEquals(dhuhr, Notifier.shownTime(at = dhuhr, now = dhuhr + 300))
    }

    @Test fun withoutAPrayerTimeItShowsNow() {
        assertEquals(dhuhr, Notifier.shownTime(at = 0L, now = dhuhr))
    }
}
