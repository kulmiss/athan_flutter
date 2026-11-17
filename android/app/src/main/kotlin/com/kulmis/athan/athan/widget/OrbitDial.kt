package com.kulmis.athan.athan.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import com.kulmis.athan.athan.R
import com.kulmis.athan.athan.engine.PrayerEngine
import java.util.Calendar
import kotlin.math.cos
import kotlin.math.sin

/**
 * The Orbit widget's face: a round 24-hour day dial, drawn as one square
 * bitmap and shown fitCenter, so the widget is a true circle at any size.
 *
 *  - midnight at the top, noon at the bottom, the day running clockwise
 *  - a faint track ring, with each prayer as a dot on it (Sunrise smaller)
 *  - an arc from the previous prayer to "now" (the part of the wait that has
 *    passed) and a soft arc on to the next prayer
 *  - the next prayer's dot larger with a halo; "now" as a bright marker
 *
 * One bitmap per render, shared by every size in the RemoteViews size map,
 * at 320 px (≈400 KB) — well under the widget binder limit.
 */
object OrbitDial {
    const val SIZE_PX = 320

    /** Angle in degrees for a time of day: 0 = midnight (top), clockwise, 180 = noon. */
    fun angleFor(epochMs: Long, cal: Calendar = Calendar.getInstance()): Float {
        val c = (cal.clone() as Calendar).apply { timeInMillis = epochMs }
        val minutes = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE) + c.get(Calendar.SECOND) / 60f
        return minutes / 1440f * 360f
    }

    /** How far through the wait for the next prayer we are, 0..1. */
    fun progress(prevAt: Long, now: Long, nextAt: Long): Float {
        if (nextAt <= prevAt) return 0f
        return ((now - prevAt).toFloat() / (nextAt - prevAt)).coerceIn(0f, 1f)
    }

    /** Clockwise sweep in degrees from angle [from] to angle [to] (0..360). */
    fun sweep(from: Float, to: Float): Float = ((to - from) % 360f + 360f) % 360f

    fun draw(ctx: Context, times: LongArray, now: Long, prevAt: Long, nextAt: Long, next: Int): Bitmap {
        val n = SIZE_PX
        val bmp = Bitmap.createBitmap(n, n, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val cx = n / 2f
        val disc = n * 0.49f
        val r = n * 0.405f
        val stroke = n * 0.042f
        val ring = RectF(cx - r, cx - r, cx + r, cx + r)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)

        // Disc
        p.style = Paint.Style.FILL
        p.color = ctx.getColor(R.color.orbit_disc)
        c.drawCircle(cx, cx, disc, p)

        // Track
        p.style = Paint.Style.STROKE
        p.strokeWidth = stroke
        p.strokeCap = Paint.Cap.ROUND
        p.color = ctx.getColor(R.color.orbit_track)
        c.drawCircle(cx, cx, r, p)

        // Canvas angles: 0° = 3 o'clock; ours: 0° = top. Convert with -90.
        val nowA = angleFor(now)
        val hasNext = nextAt != PrayerEngine.UNDEFINED && prevAt != PrayerEngine.UNDEFINED
        if (hasNext) {
            val prevA = angleFor(prevAt)
            val nextA = angleFor(nextAt)
            // Remaining: now → next (soft)
            p.color = ctx.getColor(R.color.orbit_accent_soft)
            c.drawArc(ring, nowA - 90f, sweep(nowA, nextA), false, p)
            // Elapsed: previous prayer → now (solid)
            p.color = ctx.getColor(R.color.orbit_accent)
            val done = sweep(prevA, nowA)
            if (done > 0.5f) c.drawArc(ring, prevA - 90f, done, false, p)
        }

        // Prayer dots
        p.style = Paint.Style.FILL
        for (i in 0..5) {
            val t = times[i]
            if (t == PrayerEngine.UNDEFINED) continue
            val a = Math.toRadians((angleFor(t) - 90f).toDouble())
            val x = cx + r * cos(a).toFloat()
            val y = cx + r * sin(a).toFloat()
            val isNext = i == next
            if (isNext) {
                p.color = ctx.getColor(R.color.orbit_accent_soft)
                c.drawCircle(x, y, stroke * 1.35f, p)
            }
            p.color = ctx.getColor(if (isNext) R.color.orbit_accent else if (i == 1) R.color.orbit_gold else R.color.orbit_muted)
            c.drawCircle(x, y, if (isNext) stroke * 0.78f else if (i == 1) stroke * 0.34f else stroke * 0.46f, p)
        }

        // "Now" marker: disc-coloured dot with an accent ring.
        val na = Math.toRadians((nowA - 90f).toDouble())
        val nx = cx + r * cos(na).toFloat()
        val ny = cx + r * sin(na).toFloat()
        p.color = ctx.getColor(R.color.orbit_text)
        c.drawCircle(nx, ny, stroke * 0.62f, p)
        p.color = ctx.getColor(R.color.orbit_disc)
        c.drawCircle(nx, ny, stroke * 0.3f, p)
        return bmp
    }
}
