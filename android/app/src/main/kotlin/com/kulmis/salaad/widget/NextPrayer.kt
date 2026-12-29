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

    /** One prayer instant on the timeline: [day] -1 yesterday, 0 today, 1 tomorrow; [prayer] 0..5. */
    data class Entry(val day: Int, val prayer: Int, val at: Long)

    /**
     * Yesterday's, today's and tomorrow's prayers in time order. One timeline
     * covers every case: Isha after midnight in early summer (Paris, 21 June:
     * 01:07 on the 22nd), Fajr before midnight east of a time-zone meridian
     * (Kazan, June: 23:45 the evening before), and missing times near the poles.
     */
    fun timeline(yesterday: LongArray, today: LongArray, tomorrow: LongArray): List<Entry> {
        val u = PrayerEngine.UNDEFINED
        return listOf(-1 to yesterday, 0 to today, 1 to tomorrow)
            .flatMap { (d, t) -> (0..5).filter { t[it] != u }.map { Entry(d, it, t[it]) } }
            .sortedWith(compareBy<Entry>({ it.at }, { it.day }, { it.prayer }))
    }

    /**
     * Current and next prayer at [now]. [yesterday] null: approximated as
     * today minus a day (enough for the interval before Fajr).
     */
    fun at(today: LongArray, tomorrow: LongArray, now: Long, yesterday: LongArray? = null): Result {
        val u = PrayerEngine.UNDEFINED
        val y = yesterday ?: LongArray(6) { if (today[it] == u) u else today[it] - 86_400_000L }
        val line = timeline(y, today, tomorrow)
        val i = line.indexOfFirst { it.at > now }
        val next = line.getOrNull(i)
        val cur = if (i < 0) line.lastOrNull() else line.getOrNull(i - 1)
        // Before today's Fajr no prayer of today is in progress (-1), except while
        // yesterday's Isha is still ahead: then yesterday's Maghrib is.
        val current = when {
            cur == null -> -1
            cur.day == -1 && next?.day != -1 -> -1
            else -> cur.prayer
        }
        return Result(
            current = current,
            next = next?.prayer ?: 0,
            nextAt = next?.at ?: u,
            tomorrow = next == null || next.day == 1,
            prevAt = cur?.at ?: now,
        )
    }

    /** As [at], when only tomorrow's Fajr is known. */
    fun at(today: LongArray, tomorrowFajr: Long, now: Long, yesterday: LongArray? = null): Result =
        at(today, LongArray(6) { if (it == 0) tomorrowFajr else PrayerEngine.UNDEFINED }, now, yesterday)
}
