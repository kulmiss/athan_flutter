package com.kulmis.athan.athan.widget.art

import java.awt.BasicStroke
import java.awt.Color
import java.awt.RenderingHints
import java.awt.Shape
import java.awt.geom.Arc2D
import java.awt.geom.Area
import java.awt.geom.Ellipse2D
import java.awt.geom.Path2D
import java.awt.geom.RoundRectangle2D
import java.awt.image.BufferedImage

/** The same Gfx on a java.awt image, for unit tests and PNG previews. */
class AwtGfx(w: Int, h: Int) : Gfx {
    val image = BufferedImage(w, h, BufferedImage.TYPE_INT_ARGB)
    private val g2 = image.createGraphics().apply {
        setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON)
        setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE)
    }
    override val width = w.toFloat()
    override val height = h.toFloat()

    override fun fill(shape: Shp, argb: Int) {
        if (shape is Shp.Arc) return
        g2.color = Color(argb, true)
        g2.fill(awt(shape))
    }

    override fun stroke(shape: Shp, argb: Int, width: Float) {
        g2.color = Color(argb, true)
        g2.stroke = BasicStroke(width, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND)
        g2.draw(awt(shape))
    }

    private fun awt(s: Shp): Shape = when (s) {
        is Shp.Circle -> Ellipse2D.Float(s.cx - s.r, s.cy - s.r, 2 * s.r, 2 * s.r)
        is Shp.Poly -> Path2D.Float().apply {
            moveTo(s.pts[0], s.pts[1])
            var i = 2
            while (i + 1 < s.pts.size) { lineTo(s.pts[i], s.pts[i + 1]); i += 2 }
            if (s.closed) closePath()
        }
        // AWT angles run counter-clockwise; Android's run clockwise.
        is Shp.Arc -> Arc2D.Float(s.cx - s.r, s.cy - s.r, 2 * s.r, 2 * s.r, -s.startDeg, -s.sweepDeg, Arc2D.OPEN)
        is Shp.RoundRect -> RoundRectangle2D.Float(s.l, s.t, s.r - s.l, s.b - s.t, 2 * s.radius, 2 * s.radius)
        is Shp.Dome -> {
            val rad = (s.r - s.l) / 2f
            val a = Area(Ellipse2D.Float(s.l, s.t, 2 * rad, 2 * rad))
            val br = s.bottomRadius
            a.add(Area(RoundRectangle2D.Float(s.l, s.t + rad, s.r - s.l, s.b - s.t - rad, 2 * br, 2 * br)))
            a.add(Area(java.awt.geom.Rectangle2D.Float(s.l, s.t + rad, s.r - s.l, (s.b - s.t - rad) / 2)))
            // Same outline as Android's path: nothing below the bottom edge.
            a.intersect(Area(java.awt.geom.Rectangle2D.Float(s.l, s.t, s.r - s.l, s.b - s.t)))
            a
        }
        is Shp.Minus -> Area(awt(s.a)).apply { subtract(Area(awt(s.b))) }
    }
}
