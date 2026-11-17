package com.kulmis.athan.athan.engine

import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import kotlin.math.abs

/**
 * The native engine (used by alarms and widgets) against the same `adhan`
 * reference fixture as the Dart engine (test/reference_times_test.dart), with
 * the same tolerances. If this passes, the Athan fires at the time the app
 * shows. Run: cd android && ./gradlew :app:testDebugUnitTest
 */
class PrayerEngineReferenceTest {
    private data class Case(
        val city: String, val lat: Double, val lng: Double, val method: String,
        val hanafi: Boolean, val y: Int, val m: Int, val d: Int, val ref: IntArray,
    )

    private fun load(): List<Case> {
        // Gradle runs unit tests from android/app; the fixture lives in the Flutter test folder.
        val f = listOf("../../test/fixtures/reference_times.json", "test/fixtures/reference_times.json")
            .map(::File).first { it.exists() }
        val obj = Regex("\\{[^{}]*\\}")
        fun str(o: String, k: String) = Regex("\"$k\":\\s*\"([^\"]*)\"").find(o)!!.groupValues[1]
        fun num(o: String, k: String) = Regex("\"$k\":\\s*(-?[0-9.]+)").find(o)!!.groupValues[1].toDouble()
        return obj.findAll(f.readText()).map { mo ->
            val o = mo.value
            val date = str(o, "date").split("-").map { it.toInt() }
            val ref = Regex("\"utcMinutes\":\\s*\\[([^\\]]*)\\]").find(o)!!.groupValues[1]
                .split(",").map { it.trim().toInt() }.toIntArray()
            Case(str(o, "city"), num(o, "lat"), num(o, "lng"), str(o, "method"),
                str(o, "madhab") == "HANAFI", date[0], date[1], date[2], ref)
        }.toList()
    }

    /** Same angles and built-in adjustments as lib/core/prayer/calculation_method.dart. */
    private fun params(method: String, hanafi: Boolean): PrayerEngine.Params {
        val asr = if (hanafi) 2 else 1
        return when (method) {
            "MUSLIM_WORLD_LEAGUE" -> PrayerEngine.Params(18.0, 17.0, 0, 0.0, 0, intArrayOf(0, 0, 1, 0, 0, 0), asr)
            "EGYPTIAN" -> PrayerEngine.Params(19.5, 17.5, 0, 0.0, 0, intArrayOf(0, 0, 1, 0, 0, 0), asr)
            "UMM_AL_QURA" -> PrayerEngine.Params(18.5, 0.0, 90, 0.0, 0, intArrayOf(0, 0, 0, 0, 0, 0), asr)
            "NORTH_AMERICA" -> PrayerEngine.Params(15.0, 15.0, 0, 0.0, 0, intArrayOf(0, 0, 1, 0, 0, 0), asr)
            else -> error(method)
        }
    }

    @Test
    fun nativeEngineMatchesReference() {
        val cases = load()
        assertTrue("fixture loaded", cases.size >= 100)
        val failures = mutableListOf<String>()
        val names = arrayOf("Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha")
        for (c in cases) {
            val t = PrayerEngine.compute(c.y, c.m, c.d, c.lat, c.lng, params(c.method, c.hanafi))
            val base = PrayerEngine.utcMidnight(c.y, c.m, c.d)
            val high = abs(c.lat) > 48
            val mid = abs(c.lat) > 40
            for (i in 0..5) {
                if (t[i] == PrayerEngine.UNDEFINED) { failures += "${c.city} ${names[i]} missing"; continue }
                val got = ((t[i] - base) / 60_000L).toInt()
                val slow = i == 0 || i == 3 || i == 5
                val tol = if (high && slow) 3 else if (mid && i == 3) 2 else 1
                if (abs(got - c.ref[i]) > tol) {
                    failures += "${c.city} ${c.y}-${c.m}-${c.d} ${names[i]}: native $got, reference ${c.ref[i]}"
                }
            }
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }
}
