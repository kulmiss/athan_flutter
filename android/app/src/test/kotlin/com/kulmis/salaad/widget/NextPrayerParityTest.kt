package com.kulmis.salaad.widget

import com.kulmis.salaad.engine.PrayerEngine
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * Same cases as test/next_prayer_parity_test.dart (the app's PrayerMoment.at):
 * the widgets and the notification must pick the same next prayer at the same
 * instant. The two copies cannot drift apart.
 */
class NextPrayerParityTest {
    /** Muslim World League, middle of the night, as in the Dart test. */
    private val mwl = PrayerEngine.Params(18.0, 17.0, 0, 0.0, 0, intArrayOf(0, 0, 1, 0, 0, 0))

    @Test fun sameNextPrayerAsTheApp() {
        val f = listOf("../../test/fixtures/next_prayer_cases.json", "test/fixtures/next_prayer_cases.json")
            .map(::File).first { it.exists() }
        fun str(o: String, k: String) = Regex("\"$k\":\"([^\"]*)\"").find(o)!!.groupValues[1]
        fun num(o: String, k: String) = Regex("\"$k\":(-?[0-9.]+)").find(o)!!.groupValues[1]
        val cases = f.readLines().filter { it.startsWith("{") }
        assertTrue(cases.size > 1000)
        val cache = HashMap<String, LongArray>()
        fun day(lat: Double, lng: Double, y: Int, m: Int, d: Int) =
            cache.getOrPut("$lat,$lng,$y-$m-$d") { PrayerEngine.compute(y, m, d, lat, lng, mwl) }
        for (o in cases) {
            val lat = num(o, "lat").toDouble()
            val lng = num(o, "lng").toDouble()
            val (y, m, d) = str(o, "date").split("-").map { it.toInt() }
            val now = num(o, "nowUtcMin").toLong() * 60_000L
            val r = NextPrayer.at(day(lat, lng, y, m, d), day(lat, lng, y, m, d + 1), now, day(lat, lng, y, m, d - 1))
            val where = "${str(o, "city")} ${str(o, "date")} at ${num(o, "nowUtcMin")}"
            val none = r.nextAt == PrayerEngine.UNDEFINED
            assertEquals(where, num(o, "next").toInt(), if (none) -1 else r.next)
            assertEquals(where, num(o, "nextUtcMin").toLong(), if (none) -1L else r.nextAt / 60_000L)
            assertEquals(where, o.contains("\"tomorrow\":true"), r.tomorrow)
        }
    }
}
