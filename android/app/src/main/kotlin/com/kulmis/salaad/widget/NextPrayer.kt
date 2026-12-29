package com.kulmis.salaad.widget

import com.kulmis.salaad.engine.PrayerEngine

/**
 * Which prayer is current and which is next at a moment. Pure (instants only,
 * so the phone's time zone cannot change the answer); tested across midnight.
 */
object NextPrayer {
    class Result(
        /** Prayer in progress (0..5), or -1 before today's Fajr. */
        val current: Int,
        /** Next prayer (0..5); 0 with [tomorrow] after the last prayer of the day. */
        val next: Int,
        /** When the next prayer starts, or [PrayerEngine.UNDEFINED]. */
        val nextAt: Long,
        val tomorrow: Boolean,
        /** When the current interval started (for the progress bar). */
        val prevAt: Long,
    )

    /**
     * [today]: six instants (some may be UNDEFINED at high latitudes); [tomorrowFajr]: tomorrow's Fajr.
     * [yesterday]: yesterday's six instants. In early summer north of about 48° its Isha comes after
     * midnight (Paris, 21 June: 01:07 on the 22nd); until then it is the next prayer, not today's Fajr.
     */
    fun at(today: LongArray, tomorrowFajr: Long, now: Long, yesterday: LongArray? = null): Result {
        val u = PrayerEngine.UNDEFINED
        var current = -1
        for (i in 0..5) if (today[i] != u && today[i] <= now) current = i
        val upcoming = (0..5).firstOrNull { today[it] != u && today[it] > now }
        val lateIsha = yesterday?.get(5)?.takeIf { it != u && it > now }
        if (lateIsha != null && (upcoming == null || lateIsha <= today[upcoming])) {
            val maghrib = yesterday[4]
            return Result(4, 5, lateIsha, false, if (maghrib != u) maghrib else now)
        }
        val tomorrow = upcoming == null
        val next = upcoming ?: 0
        // Before Fajr the interval started at yesterday's Isha (about today's minus a day).
        val lastToday = (5 downTo 0).firstOrNull { today[it] != u }
        val prevAt = when {
            current >= 0 -> today[current]
            lastToday != null -> today[lastToday] - 86_400_000L
            else -> now
        }
        return Result(current, next, if (tomorrow) tomorrowFajr else today[next], tomorrow, prevAt)
    }
}
