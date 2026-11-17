package com.kulmis.athan.athan.alarm

import com.kulmis.athan.athan.alarm.AlarmScheduler.Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Scheduling rules that decide whether the Athan can be late. */
class AlarmSchedulerRulesTest {
    @Test
    fun athanAndNotifyPrayersUseAlarmClockByDefault() {
        for (p in listOf(0, 2, 3, 4, 5)) {
            for (mode in listOf("athan", "notify")) {
                val (clock, wake) = AlarmScheduler.prayerAlarm(alarmClockMode = true, mode = mode, prayer = p)
                assertEquals(Kind.CLOCK, AlarmScheduler.kind(exact = true, alarmClock = clock, wake = wake))
            }
        }
    }

    @Test
    fun offPrayersAndSunriseNeverWakeThePhone() {
        val (c1, w1) = AlarmScheduler.prayerAlarm(true, "off", 2)
        assertEquals(Kind.EXACT_QUIET, AlarmScheduler.kind(true, c1, w1))
        val (c2, w2) = AlarmScheduler.prayerAlarm(true, "athan", 1) // sunrise
        assertEquals(Kind.EXACT_QUIET, AlarmScheduler.kind(true, c2, w2))
    }

    @Test
    fun alarmClockModeOffStillExactAndWakes() {
        val (c, w) = AlarmScheduler.prayerAlarm(false, "athan", 0)
        assertEquals(Kind.EXACT_WAKE, AlarmScheduler.kind(true, c, w))
    }

    @Test
    fun withoutExactPermissionFallsBackToInexact() {
        val (c, w) = AlarmScheduler.prayerAlarm(true, "athan", 4)
        assertEquals(Kind.WAKE, AlarmScheduler.kind(false, c, w))
    }

    @Test
    fun windowIsAWeekAhead() {
        assertTrue(AlarmScheduler.DAYS >= 8)
    }
}
