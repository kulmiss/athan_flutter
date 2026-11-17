package com.kulmis.athan.athan.widget.art

/**
 * Tiny drawing surface for widget art. Production draws with Android's Canvas
 * (AndroidGfx); unit tests draw the very same art with java.awt into PNGs
 * (AwtGfx in src/test), so the shapes can be checked without a phone.
 * Angles: degrees, clockwise, 0 = 3 o'clock (Android's convention).
 */
interface Gfx {
    val width: Float
    val height: Float
    fun fill(shape: Shp, argb: Int)
    fun stroke(shape: Shp, argb: Int, width: Float)
}

sealed class Shp {
    data class Circle(val cx: Float, val cy: Float, val r: Float) : Shp()
    /** Polygon or polyline through the points (x0, y0, x1, y1, …). */
    class Poly(val pts: FloatArray, val closed: Boolean = true) : Shp()
    data class Arc(val cx: Float, val cy: Float, val r: Float, val startDeg: Float, val sweepDeg: Float) : Shp()
    data class RoundRect(val l: Float, val t: Float, val r: Float, val b: Float, val radius: Float) : Shp()
    /** Rectangle with a half-circle top: the Horizon dome. */
    data class Dome(val l: Float, val t: Float, val r: Float, val b: Float, val bottomRadius: Float) : Shp()
    /** [a] with [b] cut out (crescent = disc minus a shifted disc). */
    data class Minus(val a: Shp, val b: Shp) : Shp()
}

/** ARGB helpers. */
object Argb {
    fun of(a: Int, r: Int, g: Int, b: Int) = (a shl 24) or (r shl 16) or (g shl 8) or b
    fun alpha(c: Int, a: Float) = ((a.coerceIn(0f, 1f) * 255).toInt() shl 24) or (c and 0xFFFFFF)
}
