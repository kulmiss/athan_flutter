package com.kulmis.salaad.widget.v2

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Which layout each home-screen size gets (Android 8–11 path; 12+ uses the same start sizes). */
class W2SizeTest {
    private fun id(kind: W2Kind, w: Int, h: Int, font: Float = 1f) =
        W2.pick(W2.variants(kind), w.toFloat(), h.toFloat(), font).id

    @Test fun todayGrowsWithTheWidget() {
        assertEquals("sq", id(W2Kind.TODAY, 64, 64))
        assertEquals("line", id(W2Kind.TODAY, 140, 64))
        assertEquals("line3", id(W2Kind.TODAY, 290, 64))
        assertEquals("hero", id(W2Kind.TODAY, 140, 140))
        assertEquals("wide", id(W2Kind.TODAY, 290, 140))
        assertEquals("list", id(W2Kind.TODAY, 210, 210))
        assertEquals("list", id(W2Kind.TODAY, 290, 210))
        assertEquals("full", id(W2Kind.TODAY, 290, 290))
    }

    @Test fun tooSmallFallsBackToTheSmallestLayout() {
        assertEquals("xs", id(W2Kind.TODAY, 30, 30))
        assertEquals("xs", id(W2Kind.CLOCK, 0, 0))
    }

    @Test fun largerTextGetsASimplerLayout() {
        assertEquals("wide", id(W2Kind.TODAY, 290, 140, 1f))
        assertEquals("line", id(W2Kind.TODAY, 290, 140, 2f))
        assertEquals("xs", id(W2Kind.TODAY, 64, 64, 1.3f))
        assertEquals("sq", id(W2Kind.TODAY, 64, 64, 0.85f)) // smaller text never needs less room than 1.0
    }

    @Test fun everyKindStartsWithXsAndGrows() {
        for (k in W2Kind.values()) {
            val v = W2.variants(k)
            assertEquals("xs", v.first().id)
            assertTrue("$k: at most 16 layouts (Android 12 limit)", v.size <= 16)
            assertEquals("$k: ids unique", v.size, v.map { it.id }.toSet().size)
        }
    }

    @Test fun startSizesScaleWithFont() {
        val wide = W2.variants(W2Kind.TODAY).first { it.id == "wide" }
        assertEquals(250f to 90f, W2.startSize(wide, 1f))
        assertEquals(500f to 180f, W2.startSize(wide, 2f))
        assertEquals(250f to 90f, W2.startSize(wide, 0.85f))
    }
}
