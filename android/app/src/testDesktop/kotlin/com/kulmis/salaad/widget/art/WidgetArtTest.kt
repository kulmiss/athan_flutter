package com.kulmis.salaad.widget.art

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import javax.imageio.ImageIO

/**
 * Horizon widget art: the maths (sun position) and the
 * drawing itself, rendered at the sizes the widgets use. PNG previews are
 * written to build/widget-previews/ for a visual check.
 */
class WidgetArtTest {
    private val out = File(System.getProperty("previewDir") ?: "build/widget-previews").apply { mkdirs() }

    private fun alpha(g: AwtGfx, x: Int, y: Int) = (g.image.getRGB(x, y) ushr 24) and 0xFF
    private fun save(g: AwtGfx, name: String) = ImageIO.write(g.image, "png", File(out, "$name.png"))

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
}
