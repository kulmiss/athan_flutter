package com.kulmis.salaad.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import com.kulmis.salaad.engine.Store
import com.kulmis.salaad.widget.WidgetUpdater

/** Fired by every exact alarm. Does its work in milliseconds and exits. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val type = intent.getIntExtra(AlarmScheduler.EXTRA_TYPE, 0)
        val prayer = intent.getIntExtra(AlarmScheduler.EXTRA_PRAYER, 0)
        val at = intent.getLongExtra(AlarmScheduler.EXTRA_AT, 0L)
        val late = System.currentTimeMillis() - at
        val cfg = Store.config(ctx)

        when (type) {
            AlarmScheduler.T_PRAYER -> {
                if (cfg != null) {
                    Diagnostics.recordDelivery(ctx, prayer, at, late)
                    when {
                        // On time (normally < 1 s late): play the Athan / notify.
                        late < 10 * 60_000L -> onPrayer(ctx, prayer, at, cfg.modes[prayer], cfg.sounds[prayer], cfg.athanWhenSilent)
                        // Very late (phone was off, or a battery saver held the alarm):
                        // no loud Athan at the wrong time, but don't hide that the
                        // prayer time came. Ignore alarms from hours ago (after reboot).
                        late < 2 * 60 * 60_000L && cfg.modes[prayer] != "off" && prayer != 1 ->
                            Notifier.prayerTime(ctx, prayer, withSound = false, at = at)
                    }
                }
                TravelMonitor.check(ctx)
                AlarmScheduler.rescheduleAll(ctx)
                WidgetUpdater.updateAll(ctx)
                KeepAliveService.start(ctx) // refresh "next prayer" + make sure it's alive
            }
            AlarmScheduler.T_WATCHDOG -> KeepAliveService.start(ctx)
            AlarmScheduler.T_WIDGET_TICK -> {
                WidgetUpdater.updateAll(ctx)
                KeepAliveService.refresh(ctx)
                AlarmScheduler.scheduleWidgetTick(ctx) // next minute (non-waking)
            }
            AlarmScheduler.T_PRE ->
                if (cfg != null && late < 5 * 60_000L) Notifier.preReminder(ctx, prayer, cfg.preReminder)
            AlarmScheduler.T_SILENT_ON ->
                if (cfg != null && late < cfg.silentDuration * 60_000L) SilentController.engage(ctx, cfg)
            AlarmScheduler.T_SILENT_OFF -> SilentController.restore(ctx)
            AlarmScheduler.T_SUHOOR ->
                if (cfg != null && late < 15 * 60_000L) {
                    Notifier.suhoor(ctx, at + cfg.suhoorMinutes * 60_000L, cfg.suhoorMinutes, cfg.use24h)
                }
            AlarmScheduler.T_IFTAR ->
                if (late < 15 * 60_000L) Notifier.iftar(ctx)
            AlarmScheduler.T_TEST -> {
                val sound = cfg?.sounds?.getOrNull(2) ?: "default"
                Diagnostics.recordDelivery(ctx, -1, at, late)
                if (!AthanService.start(ctx, 2, sound, preview = true, test = true, scheduledAt = at)) {
                    Notifier.prayerTime(ctx, 2, withSound = true, at = at)
                }
            }
            AlarmScheduler.T_REFRESH -> {
                SilentController.restoreIfExpired(ctx)
                TravelMonitor.check(ctx)
                AlarmScheduler.rescheduleAll(ctx)
                WidgetUpdater.updateAll(ctx)
                KeepAliveService.start(ctx)
            }
        }
    }

    private fun onPrayer(ctx: Context, prayer: Int, at: Long, mode: String, sound: String, athanWhenSilent: Boolean) {
        when (mode) {
            "athan" -> {
                val am = ctx.getSystemService(AudioManager::class.java)
                val quiet = am != null && am.ringerMode != AudioManager.RINGER_MODE_NORMAL
                if (quiet && !athanWhenSilent) {
                    Notifier.prayerTime(ctx, prayer, withSound = false, at = at)
                } else if (!AthanService.start(ctx, prayer, sound, scheduledAt = at)) {
                    // Foreground-service start refused (e.g. inexact alarm on Android 12+).
                    Notifier.prayerTime(ctx, prayer, withSound = true, at = at)
                }
            }
            "notify" -> Notifier.prayerTime(ctx, prayer, withSound = true, at = at)
            else -> Unit
        }
    }
}

/**
 * Boot, app update, clock and timezone changes: re-arm everything.
 * Exported (system broadcasts need it), so only the expected system actions
 * are accepted: another app can't make it do work by sending a fake intent.
 */
class SystemEventReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        if (intent.action !in ACTIONS) return
        // Phone language changed: the launcher re-inflates widgets; redraw them
        // at once in the app's language and direction. Nothing else to re-arm.
        if (intent.action == Intent.ACTION_LOCALE_CHANGED) {
            WidgetUpdater.updateAll(ctx)
            return
        }
        SilentController.restoreIfExpired(ctx)
        if (intent.action == Intent.ACTION_TIMEZONE_CHANGED) TravelMonitor.check(ctx, force = true)
        AlarmScheduler.rescheduleAll(ctx)
        WidgetUpdater.updateAll(ctx)
        KeepAliveService.start(ctx) // back after reboot / update
    }

    companion object {
        val ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED, // "android.intent.action.TIME_SET"
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED",
            Intent.ACTION_LOCALE_CHANGED, // allowed for manifest receivers on Android 8+
        )
    }
}
