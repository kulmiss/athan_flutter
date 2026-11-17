package com.kulmis.athan.athan.alarm

import android.content.Context
import android.os.Build
import android.os.Process
import android.os.SystemClock
import com.kulmis.athan.athan.engine.Store
import org.json.JSONArray
import org.json.JSONObject

/**
 * On-device measurements for the hidden Diagnostics screen
 * (Settings → About → tap the version 7 times):
 *  - alarm delivery delay: due time → AlarmReceiver running
 *  - Athan delay: due time → first audio sample playing
 *  - cold start: process start → first Flutter frame
 * Kept on the phone only (last 30 / 10 entries), never sent anywhere.
 */
object Diagnostics {
    private const val KEY_EVENTS = "diag_events"
    private const val KEY_STARTS = "diag_cold_starts"
    private const val MAX_EVENTS = 30
    private const val MAX_STARTS = 10

    /** [prayer] -1 = the "Test Athan" button. */
    fun recordDelivery(ctx: Context, prayer: Int, dueAt: Long, lateMs: Long) =
        add(ctx, KEY_EVENTS, MAX_EVENTS, JSONObject()
            .put("kind", "alarm").put("prayer", prayer).put("due", dueAt).put("ms", lateMs))

    fun recordAthanStart(ctx: Context, prayer: Int, dueAt: Long, lateMs: Long) =
        add(ctx, KEY_EVENTS, MAX_EVENTS, JSONObject()
            .put("kind", "sound").put("prayer", prayer).put("due", dueAt).put("ms", lateMs))

    /** Called from Flutter once the first frame is on screen. Returns the cold start in ms (or -1). */
    fun recordFirstFrame(ctx: Context): Long {
        // Only meaningful for a fresh process: if the app was already running
        // (warm start) the process is older than a few seconds before this.
        val ms = SystemClock.elapsedRealtime() - Process.getStartElapsedRealtime()
        if (ms <= 0 || ms > 20_000) return -1
        add(ctx, KEY_STARTS, MAX_STARTS, JSONObject()
            .put("at", System.currentTimeMillis()).put("ms", ms))
        return ms
    }

    fun snapshot(ctx: Context): Map<String, Any> {
        val p = Store.prefs(ctx)
        return mapOf(
            "events" to (p.getString(KEY_EVENTS, "[]") ?: "[]"),
            "coldStarts" to (p.getString(KEY_STARTS, "[]") ?: "[]"),
            "device" to "${Build.MANUFACTURER} ${Build.MODEL} · Android ${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})",
            "exactAlarms" to AlarmScheduler.canScheduleExact(ctx),
            "alarmClockMode" to (Store.config(ctx)?.alarmClockMode ?: false),
            "version" to runCatching { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "" }.getOrDefault(""),
        )
    }

    fun clear(ctx: Context) {
        Store.prefs(ctx).edit().remove(KEY_EVENTS).remove(KEY_STARTS).apply()
    }

    @Synchronized
    private fun add(ctx: Context, key: String, max: Int, e: JSONObject) {
        runCatching {
            val p = Store.prefs(ctx)
            val old = JSONArray(p.getString(key, "[]") ?: "[]")
            val out = JSONArray()
            val start = maxOf(0, old.length() - (max - 1))
            for (i in start until old.length()) out.put(old.get(i))
            out.put(e)
            p.edit().putString(key, out.toString()).apply()
        }
    }
}
