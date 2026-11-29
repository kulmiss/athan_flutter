package com.kulmis.salaad.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** The Ayah & Dua widget must show what the app shows: same card, same language rule. */
class DailyWidgetTest {
    @Test
    fun picksTheSameCardAsTheApp() {
        // Expected values from the app's Dart formula (DailyContent.pick in lib/data/daily_content.dart).
        val cases = mapOf(
            Triple(0L, 59, 0) to 0,
            Triple(0L, 44, 17) to 19,
            Triple(0L, 1, 0) to 0,
            Triple(0L, 2, 0) to 0,
            Triple(0L, 10, 3) to 1,
            Triple(1L, 59, 0) to 36,
            Triple(1L, 44, 17) to 2,
            Triple(1L, 1, 0) to 0,
            Triple(1L, 2, 0) to 1,
            Triple(1L, 10, 3) to 8,
            Triple(7L, 59, 0) to 16,
            Triple(7L, 44, 17) to 32,
            Triple(7L, 1, 0) to 0,
            Triple(7L, 2, 0) to 1,
            Triple(7L, 10, 3) to 0,
            Triple(20409L, 59, 0) to 56,
            Triple(20409L, 44, 17) to 6,
            Triple(20409L, 1, 0) to 0,
            Triple(20409L, 2, 0) to 1,
            Triple(20409L, 10, 3) to 4,
            Triple(20410L, 59, 0) to 33,
            Triple(20410L, 44, 17) to 33,
            Triple(20410L, 1, 0) to 0,
            Triple(20410L, 2, 0) to 0,
            Triple(20410L, 10, 3) to 1,
            Triple(20774L, 59, 0) to 39,
            Triple(20774L, 44, 17) to 5,
            Triple(20774L, 1, 0) to 0,
            Triple(20774L, 2, 0) to 0,
            Triple(20774L, 10, 3) to 9,
            Triple(99999L, 59, 0) to 20,
            Triple(99999L, 44, 17) to 20,
            Triple(99999L, 1, 0) to 0,
            Triple(99999L, 2, 0) to 1,
            Triple(99999L, 10, 3) to 4,
        )
        for ((c, want) in cases) assertEquals("day=${c.first} n=${c.second} salt=${c.third}", want, DailyContent.pick(c.first, c.second, c.third))
    }

    @Test
    fun meaningLanguageFollowsTheApp() {
        val have = setOf("en", "so", "om", "am")
        assertNull("Arabic shows the Qur'an text only", DailyContent.meaningLang("ar", have))
        assertEquals("so", DailyContent.meaningLang("so", have))
        assertEquals("am", DailyContent.meaningLang("am", have))
        assertEquals("en when that language has no meaning", "en", DailyContent.meaningLang("om", setOf("en")))
    }

    @Test
    fun readsTheFileTheAppBundles() {
        assertTrue(DailyContent.ASSET.startsWith("flutter_assets/"))
        val f = File("../../" + DailyContent.ASSET.removePrefix("flutter_assets/"))
        assertTrue("missing $f", f.exists())
    }
}
