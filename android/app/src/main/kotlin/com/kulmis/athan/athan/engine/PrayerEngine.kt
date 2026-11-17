package com.kulmis.athan.athan.engine

import java.util.Calendar
import java.util.TimeZone
import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.roundToLong
import kotlin.math.sign
import kotlin.math.sin
import kotlin.math.tan

/**
 * Native mirror of lib/core/prayer/prayer_calculator.dart.
 * Keep the two in lock-step: alarms, widgets and the Flutter UI must agree
 * to the minute. Returns epoch millis per prayer, or [UNDEFINED].
 */
object PrayerEngine {
    const val UNDEFINED = Long.MIN_VALUE
    private const val RISE_SET = 0.833

    class Params(
        val fajrAngle: Double,
        val ishaAngle: Double,
        val ishaMinutes: Int,
        val maghribAngle: Double,
        val highLat: Int, // 0 middle of night, 1 seventh, 2 twilight angle
        val offsets: IntArray,
        val asrFactor: Int = 1, // 1 standard, 2 Hanafi
    )

    fun compute(y: Int, m: Int, d: Int, lat: Double, lng: Double, p: Params): LongArray {
        val r = computeRaw(y, m, d, lat, lng, p)
        if ((r[1] == UNDEFINED || r[4] == UNDEFINED) && abs(lat) > 65) {
            return computeRaw(y, m, d, lat.sign * 65, lng, p)
        }
        return r
    }

    private fun computeRaw(y: Int, m: Int, d: Int, lat: Double, lng: Double, p: Params): LongArray {
        val jd0 = julianDate(y, m, d)
        val shift = lng / 15.0
        var t = doubleArrayOf(5.0, 6.0, 12.0, 13.0, 18.0, 18.0, 18.0).map { it - shift }.toDoubleArray()
        var r = DoubleArray(7) { Double.NaN }

        repeat(2) {
            r = doubleArrayOf(
                angleTime(jd0, lat, lng, p.fajrAngle, t[0], true),
                angleTime(jd0, lat, lng, RISE_SET, t[1], true),
                midDay(jd0, lng, t[2]),
                asrTime(jd0, lat, lng, t[3], p.asrFactor),
                angleTime(jd0, lat, lng, RISE_SET, t[4], false),
                if (p.maghribAngle > 0) angleTime(jd0, lat, lng, p.maghribAngle, t[5], false) else Double.NaN,
                if (p.ishaMinutes > 0) Double.NaN else angleTime(jd0, lat, lng, p.ishaAngle, t[6], false),
            )
            if (p.maghribAngle <= 0) r[5] = r[4]
            if (p.ishaMinutes > 0) r[6] = r[5] + p.ishaMinutes / 60.0
            t = DoubleArray(7) { i -> if (r[i].isNaN()) t[i] else r[i] }
        }

        val sunrise = r[1]
        val sunset = r[4]
        var fajr = r[0]
        var maghrib = r[5]
        var isha = r[6]

        if (!sunrise.isNaN() && !sunset.isNaN()) {
            val night = 24 - (sunset - sunrise)
            fun portion(angle: Double) = when (p.highLat) {
                1 -> night / 7
                2 -> night * angle / 60
                else -> night / 2
            }
            val fp = portion(p.fajrAngle)
            if (fajr.isNaN() || sunrise - fajr > fp) fajr = sunrise - fp
            if (p.maghribAngle > 0) {
                val mp = portion(p.maghribAngle)
                if (maghrib.isNaN() || maghrib - sunset > mp) maghrib = sunset + mp
            }
            if (p.ishaMinutes > 0) {
                isha = maghrib + p.ishaMinutes / 60.0
            } else {
                val ip = portion(p.ishaAngle)
                if (isha.isNaN() || isha - sunset > ip) isha = sunset + ip
            }
        }

        val hours = doubleArrayOf(fajr, sunrise, r[2], r[3], maghrib, isha)
        val base = utcMidnight(y, m, d)
        return LongArray(6) { i ->
            val h = hours[i]
            if (h.isNaN()) UNDEFINED
            else base + ((h * 60).roundToLong() + p.offsets[i]) * 60_000L
        }
    }

    fun utcMidnight(y: Int, m: Int, d: Int): Long {
        val c = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
        c.clear()
        c.set(y, m - 1, d, 0, 0, 0)
        return c.timeInMillis
    }

    fun julianDate(year: Int, month: Int, d: Int): Double {
        var y = year
        var m = month
        if (m <= 2) { y -= 1; m += 12 }
        val a = floor(y / 100.0)
        val b = 2 - a + floor(a / 4.0)
        return floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + d + b - 1524.5
    }

    /** [declination deg, equation of time hours] */
    private fun sun(jd: Double): DoubleArray {
        val dd = jd - 2451545.0
        val g = fixAngle(357.529 + 0.98560028 * dd)
        val q = fixAngle(280.459 + 0.98564736 * dd)
        val l = fixAngle(q + 1.915 * dsin(g) + 0.020 * dsin(2 * g))
        val e = 23.439 - 0.00000036 * dd
        val ra = fixHour(datan2(dcos(e) * dsin(l), dcos(l)) / 15.0)
        var eqt = q / 15.0 - ra
        eqt -= 24 * Math.round(eqt / 24).toDouble()
        val decl = dasin(dsin(e) * dsin(l))
        return doubleArrayOf(decl, eqt)
    }

    private fun midDay(jd0: Double, lng: Double, t: Double): Double = 12 - sun(jd0 + t / 24)[1] - lng / 15.0

    private fun angleTime(jd0: Double, lat: Double, lng: Double, angle: Double, t: Double, ccw: Boolean): Double {
        val decl = sun(jd0 + t / 24)[0]
        val noon = midDay(jd0, lng, t)
        val cosH = (-dsin(angle) - dsin(decl) * dsin(lat)) / (dcos(decl) * dcos(lat))
        if (cosH.isNaN() || cosH < -1 || cosH > 1) return Double.NaN
        val h = dacos(cosH) / 15.0
        return if (ccw) noon - h else noon + h
    }

    /** Asr: shadow = factor x object height + noon shadow (1 standard, 2 Hanafi). */
    private fun asrTime(jd0: Double, lat: Double, lng: Double, t: Double, factor: Int = 1): Double {
        val decl = sun(jd0 + t / 24)[0]
        val altitude = dacot(factor + dtan(abs(lat - decl)))
        return angleTime(jd0, lat, lng, -altitude, t, false)
    }

    private const val D2R = Math.PI / 180.0
    private fun dsin(d: Double) = sin(d * D2R)
    private fun dcos(d: Double) = cos(d * D2R)
    private fun dtan(d: Double) = tan(d * D2R)
    private fun dasin(x: Double) = asin(x) / D2R
    private fun dacos(x: Double) = acos(x) / D2R
    private fun datan2(y: Double, x: Double) = atan2(y, x) / D2R
    private fun dacot(x: Double) = atan(1 / x) / D2R
    private fun fixAngle(a: Double) = a - 360.0 * floor(a / 360.0)
    private fun fixHour(a: Double) = a - 24.0 * floor(a / 24.0)
}

/** Mirror of lib/core/prayer/hijri.dart (tabular Kuwaiti algorithm). */
object Hijri {
    private val months = arrayOf(
        "Muharram", "Safar", "Rabi' al-Awwal", "Rabi' al-Thani", "Jumada al-Ula",
        "Jumada al-Akhirah", "Rajab", "Sha'ban", "Ramadan", "Shawwal", "Dhu al-Qi'dah", "Dhu al-Hijjah",
    )

    /** Returns [year, month, day]. */
    fun fromGregorian(y: Int, m: Int, d: Int, adjustDays: Int): IntArray {
        val jd = julianDayNumber(y, m, d) + adjustDays
        val l0 = jd - 1948440 + 10632
        val n = (l0 - 1) / 10631
        var l = l0 - 10631 * n + 354
        val j = ((10985 - l) / 5316) * ((50 * l) / 17719) + (l / 5670) * ((43 * l) / 15238)
        l = l - ((30 - j) / 15) * ((17719 * j) / 50) - (j / 16) * ((15238 * j) / 43) + 29
        val month = (24 * l) / 709
        val day = l - (709 * month) / 24
        return intArrayOf(30 * n + j - 30, month, day)
    }

    fun format(h: IntArray) = "${h[2]} ${months[h[1] - 1]} ${h[0]}"

    fun julianDayNumber(y: Int, m: Int, d: Int): Int {
        val a = (14 - m) / 12
        val yy = y + 4800 - a
        val mm = m + 12 * a - 3
        return d + (153 * mm + 2) / 5 + 365 * yy + yy / 4 - yy / 100 + yy / 400 - 32045
    }
}
