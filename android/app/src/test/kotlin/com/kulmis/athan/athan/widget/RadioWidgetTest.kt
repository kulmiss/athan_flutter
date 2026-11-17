package com.kulmis.athan.athan.widget

import com.kulmis.athan.athan.R
import com.kulmis.athan.athan.alarm.RadioService
import com.kulmis.athan.athan.alarm.RadioStations
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Quran Radio widget: what each state shows, and stepping through reciters. */
class RadioWidgetTest {
    @Test
    fun eachStateShowsTheRightButtonAndStatus() {
        val playing = RadioWidget.look(RadioService.STATE_PLAYING)
        assertTrue(playing.active && playing.live && !playing.busy)
        assertEquals(R.string.rw_live, playing.status)

        val connecting = RadioWidget.look(RadioService.STATE_BUFFERING)
        assertTrue("stop button while connecting", connecting.active)
        assertTrue("spinner while connecting", connecting.busy)
        assertFalse(connecting.live)

        val athan = RadioWidget.look(RadioService.STATE_PAUSED_ATHAN)
        assertTrue("stop button while paused for the Athan", athan.active)
        assertEquals(R.string.rw_paused, athan.status)

        val idle = RadioWidget.look(RadioService.STATE_IDLE)
        assertFalse("play button when stopped", idle.active)
        assertFalse(idle.live || idle.busy)

        val error = RadioWidget.look(RadioService.STATE_ERROR)
        assertFalse(error.active)
        assertEquals(R.string.rw_offline, error.status)
    }

    @Test
    fun nextAndPreviousWrapAroundTheList() {
        val first = RadioStations.all.first()
        val last = RadioStations.all.last()
        assertEquals(RadioStations.all[1].id, RadioStations.step(first.id, 1).id)
        assertEquals(last.id, RadioStations.step(first.id, -1).id)
        assertEquals(first.id, RadioStations.step(last.id, 1).id)
        // Unknown id behaves like the first station.
        assertEquals(RadioStations.all[1].id, RadioStations.step("nope", 1).id)
    }

    @Test
    fun stationsHaveBothServersAndAFeaturedDefault() {
        assertEquals(RadioStations.FEATURED, RadioStations.byId(null).id)
        assertEquals(RadioStations.FEATURED, RadioStations.byId("unknown").id)
        for (s in RadioStations.all) {
            assertEquals(listOf("https://backup.qurango.net/radio/${s.id}", "https://qurango.net/radio/${s.id}"), s.urls)
            assertTrue(s.urls.all { it.startsWith("https://") })
        }
        assertEquals(RadioStations.all.size, RadioStations.all.map { it.id }.toSet().size)
    }
}
