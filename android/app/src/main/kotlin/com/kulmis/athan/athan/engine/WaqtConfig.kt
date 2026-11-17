package com.kulmis.athan.athan.engine

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Settings snapshot pushed from Flutter via the `syncConfig` channel call.
 * Everything native (alarms, boot, widgets, silent mode) runs from this alone,
 * so the Flutter engine never has to start in the background.
 */
class WaqtConfig(val json: JSONObject) {
    val lat = json.getDouble("lat")
    val lng = json.getDouble("lng")
    val label: String = json.optString("label", "")
    private val mp: JSONObject = json.getJSONObject("methodParams")
    private val ramadanIsha120 = json.optBoolean("ramadanIsha120", false)
    private val highLat = json.optInt("highLat", 0)
    private val asrFactor = json.optInt("asrFactor", 1)
    /** 0.1 to 1.0, applied on top of the alarm volume. */
    val athanVolume = json.optDouble("athanVolume", 0.8).coerceIn(0.1, 1.0).toFloat()
    val athanFadeIn = json.optBoolean("athanFadeIn", true)
    /** 0 automatic (Hijri month 9), 1 always, 2 off. */
    val ramadanMode = json.optInt("ramadanMode", 0)
    val suhoorMinutes = json.optInt("suhoorMinutes", 30)
    val iftarAlert = json.optBoolean("iftarAlert", true)
    /** Quran Radio station chosen in the app (home-screen radio widget default). */
    val radioStation: String = json.optString("radioStation", "mishary_alafasi")
    private val offsets: IntArray = intArr(json.getJSONArray("offsets"))
    val hijriAdjust = json.optInt("hijriAdjust", 0)
    val modes: Array<String> = strArr(json.getJSONArray("modes"))
    val sounds: Array<String> = strArr(json.getJSONArray("sounds"))
    val preReminder = json.optInt("preReminder", 0)
    val silentEnabled = json.optBoolean("silentEnabled", false)
    val silentDelay = json.optInt("silentDelay", 2)
    val silentDuration = json.optInt("silentDuration", 20)
    val silentMode: String = json.optString("silentMode", "vibrate")
    val athanWhenSilent = json.optBoolean("athanWhenSilent", false)
    val alarmClockMode = json.optBoolean("alarmClockMode", true)
    val travelMode = json.optBoolean("travelMode", true)
    val autoLocation = json.optBoolean("autoLocation", true)
    val use24h = json.optBoolean("use24h", false)

    /** App language chosen in Flutter (en, ar, so, om, am); see L10n. */
    val lang: String = json.optString("lang", "en")
    val arabicDigits = json.optBoolean("arabicDigits", false)
    val keepAlive = json.optBoolean("keepAlive", true)
    val tileTheme: String = json.optString("tileTheme", "midnight")
    val tileAuto = json.optBoolean("tileAuto", false)
    private val tileAutoMap: Array<String> = json.optJSONArray("tileAutoMap")?.let { a -> Array(a.length()) { a.getString(it) } }
        ?: arrayOf("plum", "sand", "ocean", "amber", "sunset", "midnight")

    /** Tile colour for the current prayer period ([current] = 0..5, -1 before Fajr). */
    fun tileThemeFor(current: Int): String {
        if (!tileAuto) return tileTheme
        val i = if (current in 0..5) current else 5 // before Fajr = Isha's night
        return tileAutoMap.getOrNull(i) ?: tileTheme
    }

    fun params(y: Int, m: Int, d: Int): PrayerEngine.Params {
        var ishaMinutes = mp.optInt("ishaMinutes", 0)
        if (ramadanIsha120 && Hijri.fromGregorian(y, m, d, hijriAdjust)[1] == 9) ishaMinutes = 120
        return PrayerEngine.Params(
            fajrAngle = mp.getDouble("fajrAngle"),
            ishaAngle = mp.getDouble("ishaAngle"),
            ishaMinutes = ishaMinutes,
            maghribAngle = mp.optDouble("maghribAngle", 0.0),
            highLat = highLat,
            offsets = offsets,
            asrFactor = asrFactor,
        )
    }

    /** Ramadan alerts active on this calendar day? */
    fun isRamadan(y: Int, m: Int, d: Int): Boolean = when (ramadanMode) {
        1 -> true
        2 -> false
        else -> Hijri.fromGregorian(y, m, d, hijriAdjust)[1] == 9
    }

    /** Prayer times for the local calendar day containing [cal]. */
    fun timesFor(cal: Calendar): LongArray {
        val y = cal.get(Calendar.YEAR)
        val m = cal.get(Calendar.MONTH) + 1
        val d = cal.get(Calendar.DAY_OF_MONTH)
        return PrayerEngine.compute(y, m, d, lat, lng, params(y, m, d))
    }

    fun withLocation(lat: Double, lng: Double, label: String): WaqtConfig {
        val copy = JSONObject(json.toString())
        copy.put("lat", lat).put("lng", lng).put("label", label)
        return WaqtConfig(copy)
    }

    companion object {
        private fun intArr(a: JSONArray) = IntArray(a.length()) { a.getInt(it) }
        private fun strArr(a: JSONArray) = Array(a.length()) { a.getString(it) }
    }
}

/** Tiny SharedPreferences wrapper shared by every native component. */
object Store {
    private const val FILE = "waqt_native"
    const val KEY_CONFIG = "config"
    const val KEY_SILENT_ACTIVE = "silent_active"
    const val KEY_SILENT_PREV = "silent_prev"
    const val KEY_SILENT_SET = "silent_set"
    const val KEY_SILENT_UNTIL = "silent_until"
    const val KEY_LOCATION_UPDATE = "location_update"

    fun prefs(ctx: Context): SharedPreferences =
        ctx.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun config(ctx: Context): WaqtConfig? {
        val raw = prefs(ctx).getString(KEY_CONFIG, null) ?: return null
        return try { WaqtConfig(JSONObject(raw)) } catch (e: Exception) { null }
    }

    fun saveConfig(ctx: Context, json: String) {
        prefs(ctx).edit().putString(KEY_CONFIG, json).apply()
    }
}
