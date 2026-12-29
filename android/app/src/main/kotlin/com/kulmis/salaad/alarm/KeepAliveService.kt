package com.kulmis.salaad.alarm

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import java.util.Calendar
import com.kulmis.salaad.engine.Hijri
import com.kulmis.salaad.engine.PrayerEngine
import com.kulmis.salaad.engine.Store

/**
 * "Keep Athan running": a lightweight native foreground service (no Flutter
 * engine, ~10 MB) with a quiet notification showing the next prayer and a
 * live countdown. A foreground process is the last thing Android and OEM
 * battery managers kill, and the service restarts itself if it is ever
 * stopped:
 *   - START_STICKY: the system recreates it after a low-memory kill.
 *   - onTaskRemoved: swiping the app from Recents re-arms it within seconds.
 *   - Watchdog: an exact alarm every 30 min re-starts it if it is missing.
 *   - Boot / app update / every prayer alarm also start it.
 * Exact alarms still do the actual Athan; this just keeps the app alive
 * on phones that kill background apps aggressively.
 */
class KeepAliveService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!enabled(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        val n = build(this)
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(Notifier.ID_KEEPALIVE, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(Notifier.ID_KEEPALIVE, n)
            }
        } catch (e: Exception) {
            // Not allowed right now (background start restriction): the watchdog retries.
            AlarmScheduler.scheduleWatchdog(this, 60_000L)
            stopSelf()
            return START_NOT_STICKY
        }
        running = true
        RadioService.rehome(this) // radio already playing? merge it into this notification
        AlarmScheduler.scheduleWatchdog(this, WATCHDOG_MS)
        AlarmScheduler.scheduleWidgetTick(this) // minute refresh of "Asr in 1h 24m"
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swiped away from Recents: come back almost immediately.
        if (enabled(this)) AlarmScheduler.scheduleWatchdog(this, 2_000L)
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        running = false
        RadioService.rehome(this) // radio moves back to its own notification
        if (enabled(this)) AlarmScheduler.scheduleWatchdog(this, 5_000L)
        super.onDestroy()
    }

    companion object {
        private const val WATCHDOG_MS = 30 * 60_000L

        @Volatile var running = false
            private set

        /** The next-prayer notification, with Quran Radio merged in while it plays. */
        fun build(ctx: Context): android.app.Notification {
            val cfg = Store.config(ctx)
            var nextIdx = -1
            var nextAt = 0L
            var today: LongArray? = null
            var hijri = ""
            if (cfg != null) {
                val (t, tomorrow) = AlarmScheduler.upcoming(cfg)
                today = t
                val now = System.currentTimeMillis()
                val i = (0..5).firstOrNull { it != 1 && t[it] != PrayerEngine.UNDEFINED && t[it] > now }
                // After midnight in early summer (north of ~48°), yesterday's Isha may still be ahead.
                val lateIsha = AlarmScheduler.yesterday(cfg)[5].takeIf { it != PrayerEngine.UNDEFINED && it > now }
                if (lateIsha != null && (i == null || lateIsha <= t[i])) {
                    nextIdx = 5; nextAt = lateIsha
                } else if (i != null) {
                    nextIdx = i; nextAt = t[i]
                } else if (tomorrow[0] != PrayerEngine.UNDEFINED) {
                    nextIdx = 0; nextAt = tomorrow[0]
                }
                val c = Calendar.getInstance()
                // "27 Jumada al-Awwal 1448 AH" style, year included.
                hijri = com.kulmis.salaad.L10n.s(ctx, com.kulmis.salaad.R.string.n_hijri, com.kulmis.salaad.L10n.hijri(ctx,
                    Hijri.fromGregorian(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH), cfg.hijriAdjust),
                ))
            }
            val radio = if (RadioService.isActive) Notifier.radioLine(ctx, RadioService.stationName, RadioService.state) else null
            return Notifier.keepAlive(ctx, nextIdx, nextAt, cfg?.use24h ?: false, cfg?.label ?: "", today, hijri, radio)
        }

        /**
         * Re-posts the notification (moves to the next prayer after one passes,
         * re-syncs the countdown). Called by the minute tick, which
         * is a non-waking alarm: it only fires while the phone is already
         * awake, so a sleeping phone costs nothing.
         */
        fun refresh(ctx: Context) {
            if (!running || !enabled(ctx)) return
            try {
                ctx.getSystemService(android.app.NotificationManager::class.java)
                    ?.notify(Notifier.ID_KEEPALIVE, build(ctx))
            } catch (e: SecurityException) {
                // Notifications turned off: nothing to update.
            }
        }

        fun enabled(ctx: Context): Boolean = Store.config(ctx)?.keepAlive ?: false

        /** Start or refresh (re-posts the next-prayer notification). Safe to call often. */
        fun start(ctx: Context) {
            if (!enabled(ctx)) return
            val i = Intent(ctx, KeepAliveService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
            } catch (e: Exception) {
                AlarmScheduler.scheduleWatchdog(ctx, 60_000L)
            }
        }

        fun stop(ctx: Context) {
            AlarmScheduler.cancelWatchdog(ctx)
            ctx.stopService(Intent(ctx, KeepAliveService::class.java))
        }
    }
}
