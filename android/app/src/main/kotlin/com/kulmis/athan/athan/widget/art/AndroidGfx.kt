package com.kulmis.athan.athan.widget.art

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF

/** Gfx on an Android bitmap. */
class AndroidGfx(val bitmap: Bitmap) : Gfx {
    private val canvas = Canvas(bitmap)
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND }
    override val width get() = bitmap.width.toFloat()
    override val height get() = bitmap.height.toFloat()

    override fun fill(shape: Shp, argb: Int) {
        paint.style = Paint.Style.FILL
        paint.color = argb
        if (shape is Shp.Arc) return
        canvas.drawPath(path(shape), paint)
    }

    override fun stroke(shape: Shp, argb: Int, width: Float) {
        paint.style = Paint.Style.STROKE
        paint.color = argb
        paint.strokeWidth = width
        if (shape is Shp.Arc) {
            canvas.drawArc(RectF(shape.cx - shape.r, shape.cy - shape.r, shape.cx + shape.r, shape.cy + shape.r),
                shape.startDeg, shape.sweepDeg, false, paint)
            return
        }
        canvas.drawPath(path(shape), paint)
    }

    private fun path(s: Shp): Path = when (s) {
        is Shp.Circle -> Path().apply { addCircle(s.cx, s.cy, s.r, Path.Direction.CW) }
        is Shp.Poly -> Path().apply {
            moveTo(s.pts[0], s.pts[1])
            var i = 2
            while (i + 1 < s.pts.size) { lineTo(s.pts[i], s.pts[i + 1]); i += 2 }
            if (s.closed) close()
        }
        is Shp.RoundRect -> Path().apply { addRoundRect(RectF(s.l, s.t, s.r, s.b), s.radius, s.radius, Path.Direction.CW) }
        is Shp.Dome -> Path().apply {
            val rad = (s.r - s.l) / 2f
            val br = s.bottomRadius
            moveTo(s.l, s.t + rad)
            arcTo(RectF(s.l, s.t, s.r, s.t + 2 * rad), 180f, 180f, false)
            lineTo(s.r, s.b - br)
            arcTo(RectF(s.r - 2 * br, s.b - 2 * br, s.r, s.b), 0f, 90f, false)
            lineTo(s.l + br, s.b)
            arcTo(RectF(s.l, s.b - 2 * br, s.l + 2 * br, s.b), 90f, 90f, false)
            close()
        }
        is Shp.Arc -> Path()
        is Shp.Minus -> Path(path(s.a)).apply { op(path(s.b), Path.Op.DIFFERENCE) }
    }
}
