package com.kulmis.salaad.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.kulmis.salaad.MainActivity
import com.kulmis.salaad.engine.PrayerEngine
import com.kulmis.salaad.engine.Store
import com.kulmis.salaad.engine.WaqtConfig
import com.kulmis.salaad.widget.WidgetUpdater
import java.util.Calendar

/**
 * Keeps a rolling 8-day window (today + 7) of exact alarms armed. Re-run
 * after every prayer, at midnight, on boot, on time/timezone change and on
 * settings sync, so a single dropped alarm can never break the chain, and a
 * phone left alone for a week still sounds every Athan.
 *
 * Precision:
 *  - Athan / notification prayers in alarm-clock mode (the default) use
 *    setAlarmClock: never deferred, batched or rate-limited, even in Doze.
 *  - Otherwise setExactAndAllowWhileIdle (exact, but Doze may space such
 *    alarms a few minutes apart when several fire close together).
 *  - Prayers set to "Off" only refresh widgets, so they use a non-waking
 *    exact alarm: no battery cost, no wake-up.
 * About 23 alarms per day at most (6 prayers, 5 reminders, 10 silent, 2
 * Ramadan) x 9 days (yesterday + 8) = 207, well under Android's 500-per-app
 * limit (yesterday's are mostly past, so far fewer are really armed).
 */
object AlarmScheduler {
    const val ACTION = "com.kulmis.salaad.ALARM"
    const val EXTRA_TYPE = "type"
    const val EXTRA_PRAYER = "prayer"
    const val EXTRA_AT = "at"

    const val T_PRAYER = 1
    const val T_PRE = 2
    const val T_SILENT_ON = 3
    const val T_SILENT_OFF = 4
    const val T_REFRESH = 9
    const val T_TEST = 7
    const val T_WATCHDOG = 8
    const val T_WIDGET_TICK = 6
    const val T_SUHOOR = 10
    const val T_IFTAR = 11

    /** Imsak (end of Suhoor) is this many minutes before Fajr. */
    const val IMSAK_MINUTES = 10

    /** Request-code slot for the two Ramadan alarms of a day (0 = Suhoor, 4 = Iftar). */
    private const val SLOT_RAMADAN = 5

    const val DAYS = 8

    /**
     * Days armed, relative to today: from yesterday to today + 7. In early
     * summer north of about 48° Isha comes after midnight (Paris, 21 June:
     * 01:07 on the 22nd). Re-arming at 00:01 from today alone dropped last
     * evening's Isha, so its Athan never sounded. Past alarms are skipped.
     */
    val WINDOW: IntRange = -1 until DAYS
    private const val REFRESH_CODE = 9_999
    private const val RESTORE_CODE = 9_998
    private const val TEST_CODE = 9_997
    private const val WATCHDOG_CODE = 9_996
    private const val TICK_CODE = 9_995

    /** Request code; [day] is in [WINDOW] (slot day + 1, so every code is >= 0). */
    private fun code(day: Int, type: Int, prayer: Int) = (day + 1) * 100 + type * 10 + prayer

    /** A prayer instant still to come: [day] relative to today, [prayer] 0..5. */
    data class Pending(val day: Int, val prayer: Int, val at: Long)

    /** Every prayer instant in [WINDOW] that is still ahead of [now]. Pure (tested). */
    fun pendingPrayers(now: Long, timesForDay: (Int) -> LongArray): List<Pending> =
        WINDOW.flatMap { d ->
            val t = timesForDay(d)
            (0..5).filter { t[it] != PrayerEngine.UNDEFINED && t[it] > now }.map { Pending(d, it, t[it]) }
        }

    @Synchronized
    fun rescheduleAll(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return
        cancelAll(ctx, am)
        val cfg = Store.config(ctx) ?: return
        val now = System.currentTimeMillis()

        for (day in WINDOW) {
            val cal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, day) }
            val times = cfg.timesFor(cal)
            for (p in 0..5) {
                val at = times[p]
                if (at == PrayerEngine.UNDEFINED) continue
                // Every prayer gets an alarm (even "off") so widgets flip highlight on time.
                val (clock, wake) = prayerAlarm(cfg.alarmClockMode, cfg.modes[p], p)
                set(ctx, am, code(day, T_PRAYER, p), T_PRAYER, p, at, now, clock, wake)
                if (p == 1) continue // sunrise: no reminder / silent window
                if (cfg.preReminder > 0 && cfg.modes[p] != "off") {
                    set(ctx, am, code(day, T_PRE, p), T_PRE, p, at - cfg.preReminder * 60_000L, now, false)
                }
                if (cfg.silentEnabled) {
                    val on = at + cfg.silentDelay * 60_000L
                    set(ctx, am, code(day, T_SILENT_ON, p), T_SILENT_ON, p, on, now, false)
                    set(ctx, am, code(day, T_SILENT_OFF, p), T_SILENT_OFF, p, on + cfg.silentDuration * 60_000L, now, false)
                }
            }

            // Ramadan: Suhoor reminder before Imsak, and an Iftar alert at Maghrib.
            val y = cal.get(Calendar.YEAR)
            val m = cal.get(Calendar.MONTH) + 1
            val d = cal.get(Calendar.DAY_OF_MONTH)
            if (cfg.isRamadan(y, m, d)) {
                val fajr = times[0]
                if (cfg.suhoorMinutes > 0 && fajr != PrayerEngine.UNDEFINED) {
                    val imsak = fajr - IMSAK_MINUTES * 60_000L
                    set(ctx, am, code(day, SLOT_RAMADAN, 0), T_SUHOOR, 0, imsak - cfg.suhoorMinutes * 60_000L, now, false)
                }
                val maghrib = times[4]
                if (cfg.iftarAlert && maghrib != PrayerEngine.UNDEFINED) {
                    set(ctx, am, code(day, SLOT_RAMADAN, 4), T_IFTAR, 4, maghrib, now, false)
                }
            }
        }

        val refresh = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 1)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        set(ctx, am, REFRESH_CODE, T_REFRESH, 0, refresh, now, false)

        // If the phone is currently quieted, always keep a restore alarm armed,
        // even if this window started yesterday or auto-silent was just turned off.
        val prefs = Store.prefs(ctx)
        if (prefs.getBoolean(Store.KEY_SILENT_ACTIVE, false)) {
            if (!cfg.silentEnabled) {
                SilentController.restore(ctx)
            } else {
                val until = prefs.getLong(Store.KEY_SILENT_UNTIL, now)
                if (until <= now + 1_000) SilentController.restore(ctx)
                else set(ctx, am, RESTORE_CODE, T_SILENT_OFF, 0, until, now, false)
            }
        }
    }

    /**
     * Real end-to-end test: fires through exactly the same alarm path as a
     * prayer (in alarm-clock mode, the most robust one), so if the user locks
     * the phone and hears it, real prayers will work too.
     */
    fun scheduleTest(ctx: Context, seconds: Int): Long {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return 0L
        val at = System.currentTimeMillis() + seconds * 1000L
        set(ctx, am, TEST_CODE, T_TEST, Notifier.TEST_PRAYER, at, 0L, alarmClock = true)
        return at
    }

    /** Re-start KeepAliveService after [delayMs] (exact, so it may start a foreground service). */
    fun scheduleWatchdog(ctx: Context, delayMs: Long) {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return
        set(ctx, am, WATCHDOG_CODE, T_WATCHDOG, 0, System.currentTimeMillis() + delayMs, 0L, false)
    }

    /**
     * Refresh widget countdowns at the next minute boundary. Uses a NON-wakeup
     * RTC alarm: while the screen is off it simply waits, so it costs nothing
     * in deep sleep, and fires the moment the phone wakes so the widget is
     * fresh when you look at it.
     */
    fun scheduleWidgetTick(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return
        val pi = PendingIntent.getBroadcast(
            ctx, TICK_CODE, intent(ctx, T_WIDGET_TICK, 0, 0L),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (!WidgetUpdater.hasPrayerWidgets(ctx) && !(KeepAliveService.running && KeepAliveService.enabled(ctx))) {
            am.cancel(pi)
            return
        }
        val now = System.currentTimeMillis()
        val at = now - (now % 60_000L) + 60_000L + 500L
        try {
            if (canScheduleExact(ctx)) am.setExact(AlarmManager.RTC, at, pi) else am.set(AlarmManager.RTC, at, pi)
        } catch (e: SecurityException) {
            am.set(AlarmManager.RTC, at, pi)
        }
    }

    fun cancelWatchdog(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return
        val pi = PendingIntent.getBroadcast(
            ctx, WATCHDOG_CODE, Intent(ctx, AlarmReceiver::class.java).setAction(ACTION),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        am.cancel(pi)
        pi.cancel()
    }

    /** Next upcoming prayer instant (for the widget). */
    fun upcoming(cfg: WaqtConfig): Pair<LongArray, LongArray> {
        val today = cfg.timesFor(Calendar.getInstance())
        val tomorrow = cfg.timesFor(Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, 1) })
        return today to tomorrow
    }

    /** Yesterday's times: after midnight its Isha can still be ahead (see [WINDOW]). */
    fun yesterday(cfg: WaqtConfig): LongArray =
        cfg.timesFor(Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -1) })

    fun canScheduleExact(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < 31) return true
        return ctx.getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() == true
    }

    private fun intent(ctx: Context, type: Int, prayer: Int, at: Long) =
        Intent(ctx, AlarmReceiver::class.java).apply {
            action = ACTION
            putExtra(EXTRA_TYPE, type)
            putExtra(EXTRA_PRAYER, prayer)
            putExtra(EXTRA_AT, at)
        }

    private fun set(
        ctx: Context, am: AlarmManager, code: Int, type: Int, prayer: Int,
        at: Long, now: Long, alarmClock: Boolean, wake: Boolean = true,
    ) {
        if (at <= now + 1_000) return
        val pi = PendingIntent.getBroadcast(
            ctx, code, intent(ctx, type, prayer, at),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        try {
            when (kind(canScheduleExact(ctx), alarmClock, wake)) {
                Kind.CLOCK -> am.setAlarmClock(AlarmManager.AlarmClockInfo(at, showIntent(ctx)), pi)
                Kind.EXACT_QUIET -> am.setExact(AlarmManager.RTC, at, pi) // fires when the phone is awake
                Kind.QUIET -> am.set(AlarmManager.RTC, at, pi)
                Kind.EXACT_WAKE -> am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                Kind.WAKE -> am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (e: SecurityException) {
            // Exact-alarm permission revoked between check and call.
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    /** How an alarm is handed to AlarmManager. */
    enum class Kind { CLOCK, EXACT_WAKE, WAKE, EXACT_QUIET, QUIET }

    /**
     * Prayer alarm flavour: (alarm clock?, wake the phone?). Sunrise and
     * prayers set to "off" only refresh widgets: quiet, never alarm-clock.
     */
    fun prayerAlarm(alarmClockMode: Boolean, mode: String, prayer: Int): Pair<Boolean, Boolean> {
        val off = mode == "off" || prayer == 1
        return Pair(alarmClockMode && !off, !off)
    }

    /** Without the exact-alarm permission Android only allows inexact alarms. */
    fun kind(exact: Boolean, alarmClock: Boolean, wake: Boolean): Kind = when {
        exact && alarmClock -> Kind.CLOCK
        !wake && exact -> Kind.EXACT_QUIET
        !wake -> Kind.QUIET
        exact -> Kind.EXACT_WAKE
        else -> Kind.WAKE
    }

    private fun cancelAll(ctx: Context, am: AlarmManager) {
        val codes = buildList {
            // One extra slot: codes from before the window started at yesterday.
            for (d in -1..DAYS) for (t in T_PRAYER..SLOT_RAMADAN) for (p in 0..5) add(code(d, t, p))
            add(REFRESH_CODE)
            add(RESTORE_CODE)
        }
        for (c in codes) {
            val pi = PendingIntent.getBroadcast(
                ctx, c, Intent(ctx, AlarmReceiver::class.java).setAction(ACTION),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ) ?: continue
            am.cancel(pi)
            pi.cancel()
        }
    }

    private fun showIntent(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx, 0, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE,
    )
}
