package com.kulmis.athan.athan.widget.art

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

/**
 * Horizon widget art: the sky as a dome (half circle, the horizon is its flat
 * bottom edge) with the sun's path from sunrise (left) to sunset (right). The
 * sun travels the arc by day; at night a small moon crosses the same sky.
 * Prayer marks: Sunrise and Maghrib on the horizon, Dhuhr at the top, Asr on
 * the way down, Fajr and Isha on the horizon line outside them (before dawn /
 * after dusk). The widget layout puts this dome on a green "ground" base that
 * holds the text, so the whole widget reads like a mosque dome.
 */
object HorizonArt {
    data class Palette(
        val daySky: Int, val nightSky: Int, val path: Int,
        val sun: Int, val sunGlow: Int, val moon: Int, val mark: Int, val markNext: Int,
    )

    val DEFAULT = Palette(
        daySky = Argb.of(255, 0x2A, 0x7F, 0x9E),
        nightSky = Argb.of(255, 0x12, 0x1E, 0x38),
        path = Argb.of(120, 0xFF, 0xFF, 0xFF),
        sun = Argb.of(255, 0xF6, 0xC3, 0x4F),
        sunGlow = Argb.of(90, 0xF6, 0xC3, 0x4F),
        moon = Argb.of(255, 0xEE, 0xF2, 0xF7),
        mark = Argb.of(170, 0xFF, 0xFF, 0xFF),
        markNext = Argb.of(255, 0xF6, 0xC3, 0x4F),
    )

    /** Width : height of the art (a half circle). */
    const val ASPECT = 2f

    /**
     * Sun position for time [t] given sunrise [rise] and sunset [set] (epoch
     * ms): degrees, 180 = left horizon, 90 = top, 0 = right horizon. Night
     * gives negative values, -0 just after sunset down to -180 before sunrise.
     */
    fun angle(t: Long, rise: Long, set: Long): Float {
        if (set <= rise) return 90f
        if (t in rise..set) return 180f - 180f * (t - rise).toFloat() / (set - rise)
        val day = 86_400_000L
        val night = day - (set - rise)
        val since = if (t > set) t - set else t + day - set
        return -180f * (since.toFloat() / night).coerceIn(0f, 1f)
    }

    /** Point on an arc of radius [r] around ([cx], [baseY]) for an angle in 0..180. */
    fun point(angleDeg: Float, cx: Float, baseY: Float, r: Float): Pair<Float, Float> {
        val a = angleDeg * PI / 180
        return Pair(cx + (r * cos(a)).toFloat(), baseY - (r * sin(a)).toFloat())
    }

    /**
     * [times] = Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha (epoch ms, today).
     * [next] = index of the next prayer (highlighted mark).
     */
    fun draw(g: Gfx, times: LongArray, now: Long, next: Int, pal: Palette = DEFAULT) {
        val w = g.width
        val h = g.height
        val dw = min(w, h * ASPECT)
        val rad = dw / 2f
        val cx = w / 2f
        val baseY = (h + rad) / 2f // half circle centred vertically
        val rise = times[1]
        val set = times[4]
        val isDay = now in rise..set

        g.fill(Shp.Dome(cx - rad, baseY - rad, cx + rad, baseY, 0f), if (isDay) pal.daySky else pal.nightSky)

        val r = rad * 0.78f
        val line = rad * 0.02f
        g.stroke(Shp.Arc(cx, baseY, r, 180f, 180f), pal.path, line)

        // Prayer marks: day prayers on the arc, Fajr / Isha on the horizon outside it.
        for (i in 0..5) {
            val at = times[i]
            if (at <= 0) continue
            val (x, y) = when (i) {
                0 -> Pair(cx - rad * 0.90f, baseY - rad * 0.075f)
                5 -> Pair(cx + rad * 0.90f, baseY - rad * 0.075f)
                else -> point(angle(at, rise, set).coerceIn(0f, 180f), cx, baseY, r)
            }
            val active = i == next
            g.fill(Shp.Circle(x, y, rad * if (active) 0.06f else 0.04f), if (active) pal.markNext else pal.mark)
        }

        // Sun by day; by night the moon crosses the sky on a slightly lower arc.
        val a = angle(now, rise, set)
        if (isDay) {
            val (x, y) = point(a, cx, baseY, r)
            g.fill(Shp.Circle(x, y, rad * 0.17f), pal.sunGlow)
            g.fill(Shp.Circle(x, y, rad * 0.10f), pal.sun)
        } else {
            val (x, y) = point(180f + a, cx, baseY, r * 0.85f)
            val mr = rad * 0.09f
            g.fill(Shp.Minus(Shp.Circle(x, y, mr), Shp.Circle(x + mr * 0.55f, y - mr * 0.25f, mr)), pal.moon)
        }
    }
}
