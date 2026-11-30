package com.kulmis.salaad.widget

import com.kulmis.salaad.widget.v2.W2Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class W2OptionsTest {
    @Test fun defaults() {
        val o = W2Options()
        assertEquals("system", o.theme)
        assertEquals(100, o.opacityFor(W2Kind.TODAY))
        assertEquals(0, o.opacityFor(W2Kind.GLASS))
        assertTrue(o.hijri && o.sunrise)
    }

    @Test fun opacityIsClampedAndConverted() {
        assertEquals(0, W2Options(opacity = -5).opacityFor(W2Kind.TODAY))
        assertEquals(100, W2Options(opacity = 150).opacityFor(W2Kind.CLOCK))
        assertEquals(40, W2Options(opacity = 40).opacityFor(W2Kind.GLASS))
        assertEquals(0, W2Options.alpha(0))
        assertEquals(128, W2Options.alpha(50))
        assertEquals(255, W2Options.alpha(100))
    }

    @Test fun themeFollowsThePhoneUnlessChosen() {
        assertTrue(W2Themes.dark("system", phoneNight = true))
        assertFalse(W2Themes.dark("system", phoneNight = false))
        assertTrue(W2Themes.dark("dark", phoneNight = false))
        assertFalse(W2Themes.dark("light", phoneNight = true))
        assertTrue(W2Themes.dark("you", phoneNight = true))
    }

    /** Glass (no card): grey and gold text would get lost on the wallpaper. */
    @Test fun onTheWallpaperEverythingUsesTheMainTextColour() {
        val glass = com.kulmis.salaad.widget.v2.W2Theme.LIGHT.withAlpha(0).forWallpaper()
        assertEquals(glass.text, glass.muted)
        assertEquals(glass.text, glass.accent)
        val card = com.kulmis.salaad.widget.v2.W2Theme.LIGHT.forWallpaper()
        assertTrue(card.muted != card.text) // with a card, the normal colours stay
    }
}
