package com.kulmis.athan.athan.widget.art

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min

/**
 * Hilal widget art: a night-blue moon disc with a golden crescent whose
 * width follows tonight's Hijri day, and two small stars. The crescent is
 * capped at a slender shape so the dark part of the disc always has room for
 * the countdown text (laid over it by the widget layout).
 */
object HilalArt {
    data class Palette(val night: Int, val earthshine: Int, val crescent: Int, val glow: Int, val star: Int)

    val DEFAULT = Palette(
        night = Argb.of(255, 0x10, 0x1B, 0x33),
        earthshine = Argb.of(255, 0x1B, 0x2A, 0x4A),
        crescent = Argb.of(255, 0xF2, 0xC9, 0x6B),
        glow = Argb.of(70, 0xF2, 0xC9, 0x6B),
        star = Argb.of(230, 0xFF, 0xF4, 0xD6),
    )

    /** Moon phase from the Hijri day (1 = new crescent, ~15 = full, 29/30 = last sliver). */
    data class Phase(
        /** Real illuminated fraction 0..1. */
        val illumination: Float,
        /** Lit side: true = right (waxing, first half of the month). */
        val litRight: Boolean,
        /** Crescent thickness used for drawing, 0.10..0.34 of the diameter. */
        val thickness: Float,
    )

    fun phase(hijriDay: Int): Phase {
        val d = hijriDay.coerceIn(1, 30)
        val angle = (d - 0.5) / 29.53 * 2 * PI // 0 = new moon
        val illum = ((1 - cos(angle)) / 2).toFloat()
        val waxing = d <= 15
        // Thin near new moon, fuller toward full moon; capped so it stays a crescent.
        val t = 0.10f + 0.24f * min(1f, illum / 0.5f)
        return Phase(illum, waxing, t.coerceIn(0.10f, 0.34f))
    }

    /** Where the text should sit: the dark side, as a fraction of the size to pad on the lit side. */
    fun textPadFraction(p: Phase): Float = 0.10f + p.thickness * 0.75f

    fun draw(g: Gfx, hijriDay: Int, pal: Palette = DEFAULT) {
        val s = min(g.width, g.height)
        val cx = g.width / 2f
        val cy = g.height / 2f
        val r = s * 0.47f
        val p = phase(hijriDay)

        // Soft glow ring, night disc, slightly lighter "earthshine" core.
        g.fill(Shp.Circle(cx, cy, r), pal.glow)
        g.fill(Shp.Circle(cx, cy, r * 0.965f), pal.night)
        g.fill(Shp.Circle(cx, cy, r * 0.80f), pal.earthshine)
        g.fill(Shp.Circle(cx, cy, r * 0.62f), pal.night)

        // Crescent: disc minus a disc shifted toward the dark side.
        val cr = r * 0.90f
        val shift = 2 * cr * p.thickness
        val dir = if (p.litRight) -1f else 1f
        val crescent = Shp.Minus(Shp.Circle(cx, cy, cr), Shp.Circle(cx + dir * shift, cy - cr * 0.06f, cr * 1.02f))
        g.fill(crescent, pal.crescent)

        // Two stars up in the dark part of the sky (opposite the lit side).
        val sx = cx + dir * cr * 0.42f
        star(g, sx, cy - cr * 0.58f, max(2f, r * 0.075f), pal.star)
        star(g, sx + dir * cr * 0.22f, cy - cr * 0.30f, max(1.5f, r * 0.04f), pal.star)
    }

    /** Five-point star centred at (x, y). */
    fun starPoints(x: Float, y: Float, outer: Float): FloatArray {
        val inner = outer * 0.45f
        val pts = FloatArray(20)
        for (i in 0 until 10) {
            val rr = if (i % 2 == 0) outer else inner
            val a = -PI / 2 + i * PI / 5
            pts[2 * i] = x + (rr * cos(a)).toFloat()
            pts[2 * i + 1] = y + (rr * kotlin.math.sin(a)).toFloat()
        }
        return pts
    }

    private fun star(g: Gfx, x: Float, y: Float, outer: Float, color: Int) =
        g.fill(Shp.Poly(starPoints(x, y, outer)), color)
}
