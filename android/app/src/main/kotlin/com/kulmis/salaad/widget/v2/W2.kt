package com.kulmis.salaad.widget.v2

import android.app.PendingIntent
import android.content.Context
import android.content.res.Resources
import android.view.View
import android.widget.RemoteViews
import com.kulmis.salaad.R

/**
 * Everything a v2 widget shows, already formatted in the app's language and
 * digits (see W2Data). Pure data: the renderer never computes a prayer time.
 */
class W2Model(
    /** The six prayer names (Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha). */
    val names: List<String>,
    /** Their clock times, formatted ("5:43", "17:43", "--:--"). */
    val times: List<String>,
    /** Index of the next prayer (0..5). */
    val next: Int,
    /** Next prayer's name, with "· tmrw" when it is tomorrow's Fajr. */
    val nextName: String,
    val nextTime: String,
    /** "1 hr 24 min" and "01:24". */
    val left: String,
    val leftShort: String,
    /** 0..1000: how far we are from the previous prayer to the next. */
    val progress: Int,
    val place: String,
    val hijri: String,
    /** "Sunday · 29 Nov". */
    val weekdayDate: String,
    val rtl: Boolean,
    val use24h: Boolean,
    val showHijri: Boolean = true,
    val showSunrise: Boolean = true,
)

/** Colours for one widget (card tint and opacity, text, accent). */
class W2Theme(
    val card: Int,
    val text: Int,
    val muted: Int,
    val accent: Int,
    /** Alpha (0..255) of the gold highlight behind the next prayer. */
    val chipAlpha: Int,
    /** Card opacity 0..255 (0 = Glass). */
    val cardAlpha: Int,
    val dark: Boolean,
) {
    fun withAlpha(a: Int) = W2Theme(card, text, muted, accent, chipAlpha, a.coerceIn(0, 255), dark)

    /**
     * On the wallpaper (little or no card) grey and gold text gets lost, so
     * everything uses the main text colour there; the highlight stays.
     */
    fun forWallpaper(): W2Theme = if (cardAlpha >= 128) this else W2Theme(card, text, text, text, chipAlpha, cardAlpha, dark)

    companion object {
        val DARK = W2Theme(0xFF121C2E.toInt(), 0xFFE8EDF5.toInt(), 0xFF97A3B8.toInt(), 0xFFE3B75C.toInt(), 56, 255, true)
        val LIGHT = W2Theme(0xFFFFFFFF.toInt(), 0xFF0F172A.toInt(), 0xFF5B6779.toInt(), 0xFF8A5E0E.toInt(), 40, 255, false)
    }
}

enum class W2Kind { TODAY, COUNTDOWN, MINIMAL, GLASS, CLOCK }

/** One layout used from (minW x minH) dp up to the next bigger one. */
class W2Variant(val minW: Float, val minH: Float, val id: String)

object W2 {
    /** Smallest first. Android 12+ gets all of them; 8–11 gets [pick]. */
    fun variants(kind: W2Kind): List<W2Variant> = when (kind) {
        W2Kind.TODAY, W2Kind.GLASS -> listOf(
            W2Variant(0f, 0f, "xs"), W2Variant(56f, 56f, "sq"), W2Variant(110f, 40f, "line"), W2Variant(180f, 40f, "line3"),
            W2Variant(110f, 90f, "hero"), W2Variant(250f, 90f, "wide"),
            W2Variant(180f, 180f, "list"), W2Variant(250f, 260f, "full"),
        )
        W2Kind.COUNTDOWN -> listOf(
            W2Variant(0f, 0f, "xs"), W2Variant(56f, 56f, "sq"), W2Variant(110f, 40f, "line"),
            W2Variant(110f, 90f, "hero"), W2Variant(250f, 90f, "wide"), W2Variant(180f, 180f, "big"),
        )
        W2Kind.MINIMAL -> listOf(W2Variant(0f, 0f, "xs"), W2Variant(56f, 56f, "sq"), W2Variant(110f, 40f, "line"), W2Variant(110f, 90f, "duo"))
        W2Kind.CLOCK -> listOf(
            W2Variant(0f, 0f, "xs"), W2Variant(56f, 56f, "sq"), W2Variant(110f, 40f, "line"),
            W2Variant(110f, 90f, "hero"), W2Variant(250f, 90f, "wide"), W2Variant(180f, 180f, "big"),
        )
    }

    /**
     * Android 8–11: the layout for the widget's real size (dp). The last
     * variant that fits wins; if none fits, the smallest. With larger text
     * ([fontScale] > 1) every layout needs that much more room, so a big font
     * gets a simpler layout instead of cut text.
     */
    fun pick(all: List<W2Variant>, widthDp: Float, heightDp: Float, fontScale: Float = 1f): W2Variant {
        val s = fontScale.coerceAtLeast(1f)
        return all.lastOrNull { widthDp >= it.minW * s && heightDp >= it.minH * s } ?: all.first()
    }

    /** Android 12+: the size each layout starts at, scaled like [pick]. */
    fun startSize(v: W2Variant, fontScale: Float): Pair<Float, Float> {
        val s = fontScale.coerceAtLeast(1f)
        return v.minW * s to v.minH * s
    }

    /**
     * Builds one size's layout. [res] must be in the app's language (L10n.res);
     * [m] null means no location yet.
     */
    fun build(
        ctx: Context, res: Resources, kind: W2Kind, v: W2Variant, m: W2Model?, t: W2Theme,
        rtl: Boolean, tap: PendingIntent?,
    ): RemoteViews {
        val b = Blocks(ctx, res, t)
        val rv = RemoteViews(ctx.packageName, R.layout.w2_root)
        rv.setInt(R.id.w2_bg, "setColorFilter", t.card)
        rv.setInt(R.id.w2_bg, "setImageAlpha", t.cardAlpha)
        rv.setInt(android.R.id.background, "setLayoutDirection", if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR)
        tap?.let { rv.setOnClickPendingIntent(android.R.id.background, it) }
        val small = v.minW < 110f || v.minH < 90f
        val p = ctx.dp(if (small) 8 else 14)
        rv.setViewPadding(R.id.w2_body, p, ctx.dp(if (small) 6 else 12), p, ctx.dp(if (small) 6 else 12))
        // Launchers update a placed widget by re-applying these actions onto the views it
        // already shows, so every addView below would add one more copy each update.
        // Empty the containers first (W2ReapplyTest).
        rv.removeAllViews(R.id.w2_body)
        if (m == null) {
            // The tiniest size gets a location icon; TalkBack still reads the sentence.
            rv.addView(R.id.w2_body, if (v.id == "xs") b.icon() else b.msg(res.getString(R.string.w2_set_location)))
            rv.setContentDescription(android.R.id.background, res.getString(R.string.w2_set_location))
            return rv
        }
        rv.setContentDescription(android.R.id.background, res.getString(R.string.w2_a11y, m.nextName, m.nextTime, m.left))
        if (v.id == "xs") {
            when (kind) {
                W2Kind.CLOCK -> rv.addView(R.id.w2_body, b.clock(m.use24h))
                W2Kind.COUNTDOWN -> rv.addView(R.id.w2_body, b.solo(m.leftShort, t.accent))
                else -> rv.addView(R.id.w2_body, b.solo(m.nextName, t.text))
            }
            return rv
        }
        val inLeft = res.getString(R.string.w2_in, m.left)
        val body = R.id.w2_body
        fun add(x: RemoteViews) = rv.addView(body, x)
        when (kind) {
            W2Kind.TODAY, W2Kind.GLASS -> when (v.id) {
                "sq" -> add(b.hero(null, m.nextName, m.nextTime, t.text))
                "line" -> add(b.line(m.nextName, m.nextTime))
                "line3" -> add(b.line(m.nextName, "${m.nextTime} · ${m.left}"))
                "hero" -> {
                    if (m.showHijri) add(b.header(m.hijri, null))
                    add(b.hero(null, m.nextName, "${m.nextTime} · $inLeft", t.text))
                }
                "wide" -> {
                    add(b.header(m.place, if (m.showHijri) m.hijri else null))
                    add(b.line(m.nextName, "${m.nextTime} · $inLeft"))
                    add(b.cells(m))
                }
                "list" -> {
                    add(b.header(m.place, if (m.showHijri) m.hijri else null))
                    add(b.line(m.nextName, inLeft))
                    add(b.rows(m))
                }
                else -> { // full
                    add(b.header(m.place, if (m.showHijri) m.hijri else null))
                    add(b.header(m.weekdayDate, null))
                    add(b.hero(res.getString(R.string.w2_next_prayer), m.nextName, "${m.nextTime} · $inLeft", t.text))
                    add(b.rows(m))
                }
            }
            W2Kind.COUNTDOWN -> {
                val to = res.getString(R.string.w_to, m.nextName)
                val at = res.getString(R.string.w_at, m.nextTime)
                when (v.id) {
                    "sq" -> add(b.hero(m.nextName, m.leftShort, null, t.accent))
                    "line" -> add(b.line(m.nextName, m.left))
                    "hero" -> add(b.hero(to, m.left, at, t.accent))
                    "wide" -> {
                        add(b.header(m.place, if (m.showHijri) m.hijri else null))
                        add(b.hero(to, m.left, at, t.accent))
                        add(b.bar(m))
                    }
                    else -> { // big
                        add(b.header(m.place, if (m.showHijri) m.hijri else null))
                        add(b.hero(to, m.left, at, t.accent))
                        add(b.bar(m))
                        add(b.cells(m))
                    }
                }
            }
            W2Kind.MINIMAL -> when (v.id) {
                "sq" -> add(b.hero(null, m.nextName, m.nextTime, t.text))
                "line" -> add(b.line(m.nextName, m.nextTime))
                else -> add(b.hero(null, m.nextName, "${m.nextTime} · $inLeft", t.text))
            }
            W2Kind.CLOCK -> when (v.id) {
                "sq" -> {
                    add(b.clock(m.use24h))
                    add(b.line(m.nextName, ""))
                }
                "line" -> add(b.split(listOf(b.clock(m.use24h)), listOf(b.hero(null, m.nextName, m.nextTime, t.text))))
                "hero" -> {
                    add(b.header(m.weekdayDate, null))
                    add(b.clock(m.use24h))
                    add(b.line(m.nextName, m.nextTime))
                }
                "wide" -> add(b.split(
                    listOf(b.clock(m.use24h), b.header(m.weekdayDate, null)),
                    listOf(b.hero(res.getString(R.string.w2_next_prayer), m.nextName, "${m.nextTime} · $inLeft", t.text)),
                ))
                else -> { // big
                    add(b.header(m.weekdayDate, if (m.showHijri) m.hijri else null))
                    add(b.clock(m.use24h))
                    add(b.line(m.nextName, "${m.nextTime} · ${m.left}"))
                    add(b.cells(m))
                }
            }
        }
        return rv
    }

    private fun Context.dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    /** Small RemoteViews pieces, coloured for one theme. */
    private class Blocks(val ctx: Context, val res: Resources, val t: W2Theme) {
        private val pkg = ctx.packageName

        fun header(start: String?, end: String?): RemoteViews = RemoteViews(pkg, R.layout.w2_header).apply {
            text(this, R.id.w2_h_start, start, t.muted)
            text(this, R.id.w2_h_end, end, t.accent)
        }

        fun hero(top: String?, big: String, sub: String?, bigColor: Int): RemoteViews =
            RemoteViews(pkg, R.layout.w2_hero).apply {
                text(this, R.id.w2_hero_top, top, t.muted)
                text(this, R.id.w2_hero_big, big, bigColor)
                text(this, R.id.w2_hero_sub, sub, t.muted)
            }

        fun icon(): RemoteViews = RemoteViews(pkg, R.layout.w2_icon).apply {
            setInt(R.id.w2_icon, "setColorFilter", t.accent)
        }

        fun msg(s: String): RemoteViews = RemoteViews(pkg, R.layout.w2_msg).apply {
            text(this, R.id.w2_msg, s, t.text)
        }

        fun solo(s: String, color: Int): RemoteViews = RemoteViews(pkg, R.layout.w2_solo).apply {
            text(this, R.id.w2_solo, s, color)
        }

        fun line(name: String, end: String): RemoteViews = RemoteViews(pkg, R.layout.w2_line).apply {
            text(this, R.id.w2_l_name, name, t.text)
            text(this, R.id.w2_l_end, end, t.accent)
        }

        /**
         * The five prayers in a row; the next one on a gold chip. Sunrise is
         * left out here (not a prayer, and its name is long in some languages);
         * the full lists ([rows]) show it.
         */
        fun cells(m: W2Model): RemoteViews = RemoteViews(pkg, R.layout.w2_cells).apply {
            removeAllViews(R.id.w2_cells)
            for (i in 0..5) {
                if (i == 1) continue
                val c = RemoteViews(pkg, R.layout.w2_cell)
                val on = i == m.next
                c.setInt(R.id.w2_c_bg, "setColorFilter", t.accent)
                c.setInt(R.id.w2_c_bg, "setImageAlpha", if (on) t.chipAlpha else 0)
                text(c, R.id.w2_c_name, m.names[i], if (on) t.text else t.muted)
                text(c, R.id.w2_c_time, m.times[i], if (on) t.accent else t.text)
                addView(R.id.w2_cells, c)
            }
        }

        fun rows(m: W2Model): RemoteViews = RemoteViews(pkg, R.layout.w2_rows).apply {
            removeAllViews(R.id.w2_rows)
            for (i in 0..5) {
                if (i == 1 && !m.showSunrise) continue
                val r = RemoteViews(pkg, R.layout.w2_row)
                val on = i == m.next
                r.setInt(R.id.w2_r_bg, "setColorFilter", t.accent)
                r.setInt(R.id.w2_r_bg, "setImageAlpha", if (on) t.chipAlpha else 0)
                text(r, R.id.w2_r_name, m.names[i], if (on) t.text else t.muted)
                text(r, R.id.w2_r_time, m.times[i], if (on) t.accent else t.text)
                addView(R.id.w2_rows, r)
            }
        }

        /** The phone's clock, in the app's 12/24-hour choice. */
        fun clock(use24h: Boolean): RemoteViews = RemoteViews(pkg, R.layout.w2_clock).apply {
            val f = if (use24h) "HH:mm" else "h:mm"
            setCharSequence(R.id.w2_clock, "setFormat12Hour", f)
            setCharSequence(R.id.w2_clock, "setFormat24Hour", f)
            setTextColor(R.id.w2_clock, t.text)
        }

        fun bar(m: W2Model): RemoteViews =
            RemoteViews(pkg, if (t.dark) R.layout.w2_bar_dark else R.layout.w2_bar_light).apply {
                setProgressBar(R.id.w2_bar, 1000, m.progress.coerceIn(0, 1000), false)
            }

        fun split(left: List<RemoteViews>, right: List<RemoteViews>): RemoteViews = RemoteViews(pkg, R.layout.w2_split).apply {
            removeAllViews(R.id.w2_left)
            removeAllViews(R.id.w2_right)
            left.forEach { addView(R.id.w2_left, it) }
            right.forEach { addView(R.id.w2_right, it) }
        }

        private fun text(rv: RemoteViews, id: Int, s: String?, color: Int) {
            if (s.isNullOrEmpty()) {
                rv.setViewVisibility(id, View.GONE)
            } else {
                rv.setTextViewText(id, s)
                rv.setTextColor(id, color)
            }
        }
    }
}
