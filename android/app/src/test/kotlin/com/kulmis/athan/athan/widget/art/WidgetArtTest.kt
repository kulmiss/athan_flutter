package com.kulmis.athan.athan.widget.art

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import javax.imageio.ImageIO
import kotlin.math.abs

/**
 * Hilal and Horizon widget art: the maths (moon phase, sun position) and the
 * drawing itself, rendered at the sizes the widgets use. PNG previews are
 * written to build/widget-previews/ for a visual check.
 */
class WidgetArtTest {
    private val out = File(System.getProperty("previewDir") ?: "build/widget-previews").apply { mkdirs() }

    private fun alpha(g: AwtGfx, x: Int, y: Int) = (g.image.getRGB(x, y) ushr 24) and 0xFF
    private fun save(g: AwtGfx, name: String) = ImageIO.write(g.image, "png", File(out, "$name.png"))

    // ---------------------------------------------------------------- Hilal

    @Test
    fun moonPhaseFollowsTheHijriMonth() {
        val new = HilalArt.phase(1)
        val full = HilalArt.phase(15)
        val last = HilalArt.phase(29)
        assertTrue("day 1 is a thin sliver", new.illumination < 0.05f)
        assertTrue("day 15 is (nearly) full", full.illumination > 0.95f)
        assertTrue("day 29 is a thin sliver", last.illumination < 0.05f)
        assertTrue("waxing lit on the right", new.litRight)
        assertTrue("waning lit on the left", !last.litRight)
        // Drawn thickness grows toward mid-month and is capped (text needs room).
        assertTrue(HilalArt.phase(7).thickness > new.thickness)
        for (d in 1..30) assertTrue(HilalArt.phase(d).thickness in 0.10f..0.34f)
    }

    @Test
    fun hilalDrawsARoundMoonWithTransparentCorners() {
        for (size in listOf(96, 180, 300)) {
            for (day in listOf(2, 8, 15, 24, 29)) {
                val g = AwtGfx(size, size)
                HilalArt.draw(g, day)
                assertEquals("corner stays transparent", 0, alpha(g, 1, 1))
                assertEquals("corner stays transparent", 0, alpha(g, size - 2, size - 2))
                assertTrue("centre is painted", alpha(g, size / 2, size / 2) > 200)
                // The crescent is on the lit side: brighter pixel near that edge.
                val p = HilalArt.phase(day)
                val edgeX = if (p.litRight) (size * 0.86).toInt() else (size * 0.14).toInt()
                val farX = if (p.litRight) (size * 0.25).toInt() else (size * 0.75).toInt()
                assertTrue("crescent on the ${if (p.litRight) "right" else "left"} (day $day)",
                    brightness(g, edgeX, size / 2) > brightness(g, farX, size / 2))
                if (size == 300) save(g, "hilal_day$day")
            }
        }
    }

    // -------------------------------------------------------------- Horizon

    private val h = 3_600_000L
    private val fajr = 4 * h + 35 * 60_000L
    private val rise = 5 * h + 49 * 60_000L
    private val dhuhr = 11 * h + 57 * 60_000L
    private val asr = 15 * h + 22 * 60_000L
    private val maghrib = 18 * h + 3 * 60_000L
    private val isha = 19 * h + 14 * 60_000L
    private val times = longArrayOf(fajr, rise, dhuhr, asr, maghrib, isha)

    @Test
    fun sunMovesLeftToRightOverTheDay() {
        assertEquals(180f, HorizonArt.angle(rise, rise, maghrib), 0.01f)
        assertEquals(0f, HorizonArt.angle(maghrib, rise, maghrib), 0.01f)
        val noon = (rise + maghrib) / 2
        assertEquals(90f, HorizonArt.angle(noon, rise, maghrib), 0.01f)
        // Night: below the horizon (negative), Fajr before sunrise is near -180.
        assertTrue(HorizonArt.angle(isha, rise, maghrib) < 0f)
        assertTrue(HorizonArt.angle(fajr, rise, maghrib) < -150f)
        // Sunrise on the left horizon, top of the arc above it.
        val (xl, yl) = HorizonArt.point(180f, 100f, 100f, 80f)
        val (_, yTop) = HorizonArt.point(90f, 100f, 100f, 80f)
        assertEquals(20f, xl, 0.01f)
        assertEquals(100f, yl, 0.01f)
        assertEquals(20f, yTop, 0.01f)
    }

    @Test
    fun horizonDrawsADomeAtEverySize() {
        val noon = dhuhr + 30 * 60_000L
        val night = isha + 2 * h
        for ((w, hh) in listOf(96 to 48, 200 to 100, 320 to 160, 300 to 220)) {
            for ((label, now, next) in listOf(Triple("day", noon, 3), Triple("night", night, 0))) {
                val g = AwtGfx(w, hh)
                HorizonArt.draw(g, times, now, next)
                val rad = minOf(w.toFloat(), hh * 2f) / 2f
                val baseY = ((hh + rad) / 2f).toInt()
                // Dome: top corners transparent (round top), just above the horizon painted.
                assertEquals(0, alpha(g, 1, 1))
                assertEquals(0, alpha(g, w - 2, 1))
                assertTrue(alpha(g, w / 2, baseY - 2) > 200)
                // Nothing below the horizon: the ground is the layout's base, not the bitmap.
                if (baseY + 2 < hh) assertEquals(0, alpha(g, w / 2, baseY + 2))
                if (w == 320) save(g, "horizon_$label")
            }
        }
    }

    @Test
    fun starPointsFormAClosedFivePointStar() {
        val pts = HilalArt.starPoints(50f, 50f, 10f)
        assertEquals(20, pts.size)
        // First point straight up.
        assertEquals(50f, pts[0], 0.01f)
        assertEquals(40f, pts[1], 0.01f)
        // Outer points are 10 from the centre, inner points closer.
        for (i in 0 until 10) {
            val d = Math.hypot((pts[2 * i] - 50f).toDouble(), (pts[2 * i + 1] - 50f).toDouble())
            if (i % 2 == 0) assertEquals(10.0, d, 0.01) else assertTrue(abs(d - 4.5) < 0.01)
        }
    }

    private fun brightness(g: AwtGfx, x: Int, y: Int): Int {
        val c = g.image.getRGB(x, y)
        return ((c shr 16) and 0xFF) + ((c shr 8) and 0xFF) + (c and 0xFF)
    }
}
