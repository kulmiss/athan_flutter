package com.kulmis.athan.athan.alarm

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.media.AudioManager
import com.kulmis.athan.athan.engine.Store
import com.kulmis.athan.athan.engine.WaqtConfig

/**
 * Quiets the phone for the prayer window and restores the user's own ringer
 * mode afterwards. Never overrides a ringer mode the user changed meanwhile.
 */
object SilentController {
    fun engage(ctx: Context, cfg: WaqtConfig) {
        val prefs = Store.prefs(ctx)
        if (prefs.getBoolean(Store.KEY_SILENT_ACTIVE, false)) return
        val am = ctx.getSystemService(AudioManager::class.java) ?: return
        val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
        val previous = am.ringerMode
        if (previous != AudioManager.RINGER_MODE_NORMAL) return // already quiet: leave it alone

        val canSilence = nm.isNotificationPolicyAccessGranted
        val target = if (cfg.silentMode == "silent" && canSilence) AudioManager.RINGER_MODE_SILENT
        else AudioManager.RINGER_MODE_VIBRATE
        try {
            am.ringerMode = target
        } catch (e: SecurityException) {
            return
        }
        val until = System.currentTimeMillis() + cfg.silentDuration * 60_000L
        prefs.edit()
            .putBoolean(Store.KEY_SILENT_ACTIVE, true)
            .putInt(Store.KEY_SILENT_PREV, previous)
            .putInt(Store.KEY_SILENT_SET, am.ringerMode)
            .putLong(Store.KEY_SILENT_UNTIL, until)
            .commit()
        Notifier.silentActive(ctx, until)
    }

    fun restore(ctx: Context) {
        val prefs = Store.prefs(ctx)
        if (!prefs.getBoolean(Store.KEY_SILENT_ACTIVE, false)) return
        val am = ctx.getSystemService(AudioManager::class.java)
        val set = prefs.getInt(Store.KEY_SILENT_SET, -1)
        val prev = prefs.getInt(Store.KEY_SILENT_PREV, AudioManager.RINGER_MODE_NORMAL)
        if (am != null && am.ringerMode == set) {
            try { am.ringerMode = prev } catch (e: SecurityException) { }
        }
        prefs.edit().putBoolean(Store.KEY_SILENT_ACTIVE, false).commit()
        Notifier.cancel(ctx, Notifier.ID_SILENT)
    }

    fun restoreIfExpired(ctx: Context) {
        val prefs = Store.prefs(ctx)
        if (prefs.getBoolean(Store.KEY_SILENT_ACTIVE, false) &&
            System.currentTimeMillis() > prefs.getLong(Store.KEY_SILENT_UNTIL, 0L)
        ) restore(ctx)
    }

    fun hasPolicyAccess(ctx: Context): Boolean =
        ctx.getSystemService(NotificationManager::class.java)?.isNotificationPolicyAccessGranted == true
}

/**
 * Zero-power travel detection: reads the OS's cached last-known location
 * (filled by any app or the network provider) a few times a day. No GPS
 * polling, no location service of our own.
 */
object TravelMonitor {
    private const val MIN_DISTANCE_M = 25_000f
    private const val MAX_FIX_AGE_MS = 12 * 60 * 60_000L

    fun check(ctx: Context, force: Boolean = false) {
        val cfg = Store.config(ctx) ?: return
        if (!cfg.autoLocation || (!cfg.travelMode && !force)) return
        val granted = ctx.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) return
        val lm = ctx.getSystemService(LocationManager::class.java) ?: return
        val providers = listOf(LocationManager.PASSIVE_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)
        val best: Location = providers.mapNotNull {
            try { lm.getLastKnownLocation(it) } catch (e: Exception) { null }
        }.maxByOrNull { it.time } ?: return
        if (System.currentTimeMillis() - best.time > MAX_FIX_AGE_MS) return

        val dist = FloatArray(1)
        Location.distanceBetween(cfg.lat, cfg.lng, best.latitude, best.longitude, dist)
        if (dist[0] < MIN_DISTANCE_M) return

        val updated = cfg.withLocation(best.latitude, best.longitude, "")
        Store.prefs(ctx).edit()
            .putString(Store.KEY_CONFIG, updated.json.toString())
            .putString(Store.KEY_LOCATION_UPDATE, "${best.latitude},${best.longitude}")
            .commit()
        Notifier.locationUpdated(ctx)
    }
}
