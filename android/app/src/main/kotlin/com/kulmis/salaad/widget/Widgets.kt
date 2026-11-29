package com.kulmis.salaad.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.graphics.Color
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.kulmis.salaad.L10n
import com.kulmis.salaad.MainActivity
import com.kulmis.salaad.R
import com.kulmis.salaad.alarm.AlarmScheduler
import com.kulmis.salaad.engine.Hijri
import com.kulmis.salaad.engine.PrayerEngine
import com.kulmis.salaad.engine.Store
import com.kulmis.salaad.engine.WaqtConfig
import com.kulmis.salaad.widget.v2.W2
import com.kulmis.salaad.widget.v2.W2Kind
import com.kulmis.salaad.widget.v2.W2Model
import com.kulmis.salaad.widget.v2.W2Variant
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

// ----------------------------------------------------------------- providers

/**
 * Base for every prayer widget: renders on update AND on resize, so every
 * size gets its own layout. What it draws comes from [WidgetUpdater.PRAYER_PROVIDERS].
 */
abstract class SalaadWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        WidgetUpdater.render(ctx, mgr, ids, javaClass)
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle?) {
        WidgetUpdater.render(ctx, mgr, intArrayOf(id), javaClass)
    }

    override fun onDeleted(ctx: Context, ids: IntArray) {
        W2Options.delete(ctx, ids)
    }
}

// The 12 widgets (v2). Class names are kept so widgets already on home screens keep working.

/** Today: next prayer and the day's times. */
class PrayerWidgetProvider : SalaadWidget()

/** Countdown: time left to the next prayer. */
class CountdownWidgetProvider : SalaadWidget()

/** Minimal: one line, next prayer and its time. */
class PillWidgetProvider : SalaadWidget()

/** Glass: Today without a card, on the wallpaper. */
class LineWidgetProvider : SalaadWidget()

/** Clock: the phone's clock and the next prayer. */
class ClockWidgetProvider : SalaadWidget()

/** Mihrab: emerald niche with a gold pointed arch framing the next prayer. */
class MihrabWidgetProvider : SalaadWidget()

/** Tile: rounded colour tile with the countdown; palette from app settings. */
class TileWidgetProvider : SalaadWidget()

/** Calendar: a tear-off page with the Hijri day and the next prayer. */
class CalendarWidgetProvider : SalaadWidget()

/** Hilal: a crescent moon that follows the Hijri day; countdown in the night sky. */
class HilalWidgetProvider : SalaadWidget()

/** Day path (Horizon): the sun's path through the day. */
class HorizonWidgetProvider : SalaadWidget()

// Merged into the 12 (hidden from the widget list on Android 9+). Kept so
// widgets placed before still work; they draw the widget they merged into.

/** Old Mosaic: now draws Today. */
class MosaicWidgetProvider : SalaadWidget()

/** Old Honeycomb: now draws Today. */
class HoneycombWidgetProvider : SalaadWidget()

/** Old Shamsa: now draws Countdown. */
class ShamsaWidgetProvider : SalaadWidget()

/** Old Lantern: now draws Mihrab. */
class LanternWidgetProvider : SalaadWidget()

/** Old Celestial: now draws Hilal. */
class CelestialWidgetProvider : SalaadWidget()

/** Old Orbit: now draws Day path. */
class OrbitWidgetProvider : SalaadWidget()

/** Resizable Daily Ayah & Dua card. */
class DailyWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        WidgetUpdater.renderDaily(ctx, mgr, ids)
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle?) {
        WidgetUpdater.renderDaily(ctx, mgr, intArrayOf(id))
    }
}

// ----------------------------------------------------------------- renderer

object WidgetUpdater {
    enum class Design { MIHRAB, TILE, CALENDAR, HILAL, HORIZON }

    /**
     * One concrete layout for one size class. Flags say which view ids exist,
     * because RemoteViews actions on a missing id make the launcher show
     * "Can't load widget".
     */
    private class Spec(
        val layout: Int,
        val minW: Float,
        val minH: Float,
        val cells: Boolean,
        val header: Boolean, // location + hijri
        val arabic: Boolean,
        val nextTime: Boolean,
        val cellBg: Int,
        val cellBgActive: Int,
        val text: Int,
        val muted: Int,
        val accent: Int,
        val namePrefix: String = "",
        val timePrefix: String = "",
        /** Tile widget: palette-driven background ("s"/"m") + HH:MM countdown. */
        val tileSize: String? = null,
        /** Compact "01:24" countdown instead of "1h 24m" (small sizes). */
        val clock: Boolean = false,
        /** Calendar: R.id.cal_day / cal_month (and cal_week unless [calendarDayOnly]). */
        val calendar: Boolean = false,
        val calendarDayOnly: Boolean = false,
        /** R.id.shape_art gets drawn art: "hilal" or "horizon". */
        val art: String? = null,
        /** Hilal: R.id.text_box padding follows the moon phase; values are base dp (lit side, dark side). */
        val moonPad: IntArray? = null,
        /** Horizon wide: R.id.sun_line ("Sunrise 5:49 · Sunset 6:03"). */
        val sunLine: Boolean = false,
    )

    private fun specs(d: Design): List<Spec> = when (d) {
        Design.MIHRAB -> listOf(
            Spec(R.layout.widget_mihrab_s, 100f, 40f, false, false, true, true,
                R.drawable.mihrab_cell, R.drawable.mihrab_cell_active, R.color.mihrab_text, R.color.mihrab_muted, R.color.mihrab_gold),
            Spec(R.layout.widget_mihrab_m, 220f, 90f, true, false, true, true,
                R.drawable.mihrab_cell, R.drawable.mihrab_cell_active, R.color.mihrab_text, R.color.mihrab_muted, R.color.mihrab_gold),
            Spec(R.layout.widget_mihrab_l, 180f, 200f, true, true, true, true,
                R.drawable.mihrab_cell, R.drawable.mihrab_cell_active, R.color.mihrab_text, R.color.mihrab_muted, R.color.mihrab_gold),
        )
        Design.TILE -> listOf(
            Spec(R.layout.widget_tile_s, 40f, 40f, false, false, false, false,
                0, 0, R.color.tile_midnight_title, R.color.tile_midnight_sub, R.color.tile_midnight_digits,
                namePrefix = "To ", tileSize = "s"),
            Spec(R.layout.widget_tile_m, 110f, 110f, false, false, false, true,
                0, 0, R.color.tile_midnight_title, R.color.tile_midnight_sub, R.color.tile_midnight_digits,
                namePrefix = "To ", timePrefix = "at ", tileSize = "m"),
            // Wide (4x2 and up): countdown face + all six times, current highlighted.
            Spec(R.layout.widget_tile_l, 220f, 90f, true, false, false, true,
                R.drawable.tile_row, R.drawable.tile_row_active, R.color.tile_midnight_title, R.color.tile_midnight_title, R.color.tile_midnight_digits,
                namePrefix = "To ", timePrefix = "at ", tileSize = "w"),
            // Large (about 4x3 and up): scalloped badge with city on top and dates below.
            Spec(R.layout.widget_tile_xl, 250f, 230f, true, true, false, true,
                R.drawable.tile_row, R.drawable.tile_row_active, R.color.tile_midnight_title, R.color.tile_midnight_title, R.color.tile_midnight_digits,
                namePrefix = "To ", timePrefix = "at ", tileSize = "x"),
            // Bigger badges get proportionally bigger content (1.25x and 1.5x),
            // so a large widget isn't mostly empty ring.
            Spec(R.layout.widget_tile_xl2, 300f, 290f, true, true, false, true,
                R.drawable.tile_row, R.drawable.tile_row_active, R.color.tile_midnight_title, R.color.tile_midnight_title, R.color.tile_midnight_digits,
                namePrefix = "To ", timePrefix = "at ", tileSize = "x"),
            Spec(R.layout.widget_tile_xl3, 370f, 350f, true, true, false, true,
                R.drawable.tile_row, R.drawable.tile_row_active, R.color.tile_midnight_title, R.color.tile_midnight_title, R.color.tile_midnight_digits,
                namePrefix = "To ", timePrefix = "at ", tileSize = "x"),
        )
        // Calendar: Hijri day page; grows into the full timetable.
        Design.CALENDAR -> listOf(
            Spec(R.layout.widget_calendar_s, 40f, 40f, false, false, false, false,
                0, 0, R.color.cal_text, R.color.cal_muted, R.color.cal_accent, calendar = true, calendarDayOnly = true),
            Spec(R.layout.widget_calendar_m, 110f, 110f, false, false, false, false,
                0, 0, R.color.cal_text, R.color.cal_muted, R.color.cal_accent, calendar = true),
            Spec(R.layout.widget_calendar_w, 220f, 90f, false, false, false, true,
                0, 0, R.color.cal_text, R.color.cal_muted, R.color.cal_accent, namePrefix = "Next: ", timePrefix = "at ", calendar = true),
            Spec(R.layout.widget_calendar_l, 180f, 230f, true, false, false, false,
                R.drawable.cal_row, R.drawable.cal_row_active, R.color.cal_text, R.color.cal_muted, R.color.cal_accent, calendar = true),
        )
        // Hilal: a round moon (fitCenter); text sits in the dark part of the disc.
        Design.HILAL -> listOf(
            Spec(R.layout.widget_hilal_s, 40f, 40f, false, false, false, false,
                0, 0, R.color.hilal_text, R.color.hilal_muted, R.color.hilal_gold, clock = true, art = "hilal", moonPad = intArrayOf(10, 4)),
            Spec(R.layout.widget_hilal_m, 110f, 110f, false, false, false, true,
                0, 0, R.color.hilal_text, R.color.hilal_muted, R.color.hilal_gold, timePrefix = "at ", art = "hilal", moonPad = intArrayOf(20, 8)),
            Spec(R.layout.widget_hilal_w, 220f, 90f, false, false, false, true,
                0, 0, R.color.hilal_text, R.color.hilal_muted, R.color.hilal_gold, namePrefix = "Next: ", timePrefix = "at ",
                calendar = true, calendarDayOnly = true, art = "hilal"),
        )
        // Horizon: a 2:1 sky dome sitting on a ground base that holds the text.
        Design.HORIZON -> listOf(
            Spec(R.layout.widget_horizon_s, 40f, 40f, false, false, false, false,
                0, 0, R.color.horizon_text, R.color.horizon_muted, R.color.horizon_gold, clock = true, art = "horizon"),
            Spec(R.layout.widget_horizon_m, 110f, 110f, false, false, false, true,
                0, 0, R.color.horizon_text, R.color.horizon_muted, R.color.horizon_gold, timePrefix = "at ", art = "horizon"),
            Spec(R.layout.widget_horizon_w, 220f, 90f, false, false, false, true,
                0, 0, R.color.horizon_text, R.color.horizon_muted, R.color.horizon_gold, namePrefix = "Next: ", timePrefix = "at ",
                clock = true, art = "horizon", sunLine = true),
        )
    }

    private val arabic = arrayOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
    private val cellIds = intArrayOf(R.id.cell_0, R.id.cell_1, R.id.cell_2, R.id.cell_3, R.id.cell_4, R.id.cell_5)
    private val nameIds = intArrayOf(R.id.name_0, R.id.name_1, R.id.name_2, R.id.name_3, R.id.name_4, R.id.name_5)
    private val timeIds = intArrayOf(R.id.time_0, R.id.time_1, R.id.time_2, R.id.time_3, R.id.time_4, R.id.time_5)

    private class Snapshot(
        val times: LongArray,
        val current: Int,
        val next: Int,
        val nextAt: Long,
        val tomorrow: Boolean,
        val use24h: Boolean,
        val label: String,
        val hijri: String,
        val tileTheme: String,
        /** Start of the current interval (previous prayer), for the progress bar. */
        val prevAt: Long,
        /** Day of the Hijri month (1..30), for the Hilal moon. */
        val hijriDay: Int = 1,
    ) {
        private var hilalBmp: android.graphics.Bitmap? = null
        private var horizonBmp: android.graphics.Bitmap? = null

        /** Hilal moon, drawn once per render and shared by every size. */
        fun hilal(): android.graphics.Bitmap = hilalBmp ?: android.graphics.Bitmap
            .createBitmap(ART_PX, ART_PX, android.graphics.Bitmap.Config.ARGB_8888)
            .also { com.kulmis.salaad.widget.art.HilalArt.draw(com.kulmis.salaad.widget.art.AndroidGfx(it), hijriDay); hilalBmp = it }

        /** Horizon sky dome (2:1), drawn once per render and shared by every size. */
        fun horizon(): android.graphics.Bitmap = horizonBmp ?: android.graphics.Bitmap
            .createBitmap(ART_PX, ART_PX / 2, android.graphics.Bitmap.Config.ARGB_8888)
            .also {
                com.kulmis.salaad.widget.art.HorizonArt.draw(
                    com.kulmis.salaad.widget.art.AndroidGfx(it), times, System.currentTimeMillis(), next)
                horizonBmp = it
            }
    }

    /** Drawn art is 360 px across: sharp up to ~4 cells, ~0.5 MB per bitmap. */
    private const val ART_PX = 360

    /** What a prayer widget draws: a v2 design or one of the existing art designs. */
    sealed class Look {
        data class New(val kind: W2Kind) : Look()
        data class Old(val design: Design) : Look()
    }

    /**
     * Every prayer-widget provider and what it draws. The single list for
     * rendering, for updates and for the minute tick (before, the tick check
     * missed Hilal, Horizon and Honeycomb, which froze their countdown).
     */
    val PRAYER_PROVIDERS: Map<Class<out AppWidgetProvider>, Look> = linkedMapOf(
        PrayerWidgetProvider::class.java to Look.New(W2Kind.TODAY),
        CountdownWidgetProvider::class.java to Look.New(W2Kind.COUNTDOWN),
        PillWidgetProvider::class.java to Look.New(W2Kind.MINIMAL),
        LineWidgetProvider::class.java to Look.New(W2Kind.GLASS),
        ClockWidgetProvider::class.java to Look.New(W2Kind.CLOCK),
        MihrabWidgetProvider::class.java to Look.Old(Design.MIHRAB),
        TileWidgetProvider::class.java to Look.Old(Design.TILE),
        CalendarWidgetProvider::class.java to Look.Old(Design.CALENDAR),
        HilalWidgetProvider::class.java to Look.Old(Design.HILAL),
        HorizonWidgetProvider::class.java to Look.Old(Design.HORIZON),
        // merged ones
        MosaicWidgetProvider::class.java to Look.New(W2Kind.TODAY),
        HoneycombWidgetProvider::class.java to Look.New(W2Kind.TODAY),
        ShamsaWidgetProvider::class.java to Look.New(W2Kind.COUNTDOWN),
        LanternWidgetProvider::class.java to Look.Old(Design.MIHRAB),
        CelestialWidgetProvider::class.java to Look.Old(Design.HILAL),
        OrbitWidgetProvider::class.java to Look.Old(Design.HORIZON),
    )

    fun render(ctx: Context, mgr: AppWidgetManager, ids: IntArray, cls: Class<*>) {
        when (val look = PRAYER_PROVIDERS[cls]) {
            is Look.New -> renderV2(ctx, mgr, ids, look.kind)
            is Look.Old -> renderPrayers(ctx, mgr, ids, look.design)
            null -> Unit
        }
    }

    fun updateAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx) ?: return
        for (cls in PRAYER_PROVIDERS.keys) render(ctx, mgr, ids(ctx, mgr, cls), cls)
        renderDaily(ctx, mgr, ids(ctx, mgr, DailyWidgetProvider::class.java))
        RadioWidget.update(ctx)
    }

    private fun ids(ctx: Context, mgr: AppWidgetManager, cls: Class<*>) =
        mgr.getAppWidgetIds(ComponentName(ctx, cls))

    fun renderPrayers(ctx: Context, mgr: AppWidgetManager, ids: IntArray, design: Design) {
        if (ids.isEmpty()) return
        val cfg = Store.config(ctx)
        val snap = cfg?.let { snapshot(ctx, it) }
        val all = specs(design)
        AlarmScheduler.scheduleWidgetTick(ctx)
        for (id in ids) {
            val rv = if (Build.VERSION.SDK_INT >= 31) {
                // Android 12+: hand the launcher every size; it swaps layouts live while resizing.
                RemoteViews(all.associate { SizeF(it.minW, it.minH) to build(ctx, it, snap) })
            } else {
                build(ctx, pick(all, mgr.getAppWidgetOptions(id)), snap)
            }
            mgr.updateAppWidget(id, rv)
        }
    }

    /** Pre-Android 12: choose by the reported size (portrait: min width, max height). */
    private fun pick(all: List<Spec>, o: Bundle?): Spec {
        val w = o?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
        val h = o?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) ?: 0
        if (w == 0 || h == 0) return all[1]
        return all.lastOrNull { w >= it.minW && h >= it.minH } ?: all[0]
    }

    private fun snapshot(ctx: Context, cfg: WaqtConfig): Snapshot {
        val (today, tomorrow) = AlarmScheduler.upcoming(cfg)
        val now = System.currentTimeMillis()
        val np = NextPrayer.at(today, tomorrow[0], now)
        val c = Calendar.getInstance()
        val h = Hijri.fromGregorian(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH), cfg.hijriAdjust)
        return Snapshot(
            times = today,
            current = np.current,
            next = np.next,
            nextAt = np.nextAt,
            tomorrow = np.tomorrow,
            use24h = cfg.use24h,
            label = cfg.label.substringBefore(',').ifEmpty { L10n.s(ctx, R.string.w_here) },
            tileTheme = cfg.tileThemeFor(np.current),
            prevAt = np.prevAt,
            hijri = L10n.hijri(ctx, h),
            hijriDay = h[2],
        )
    }

    private fun build(ctx: Context, spec: Spec, snap: Snapshot?): RemoteViews {
        val rv = RemoteViews(ctx.packageName, spec.layout)
        rv.setOnClickPendingIntent(R.id.widget_root, openApp(ctx))
        rv.setInt(R.id.widget_root, "setLayoutDirection", L10n.layoutDirection(ctx))
        if (snap == null) {
            rv.setTextViewText(R.id.next_name, L10n.s(ctx, R.string.w_open))
            return rv
        }
        val names = L10n.prayers(ctx)
        val named = when (spec.namePrefix) {
            "To " -> L10n.s(ctx, R.string.w_to, names[snap.next])
            "Next: " -> L10n.s(ctx, R.string.w_next, names[snap.next])
            else -> names[snap.next]
        }
        val nextLabel = if (snap.tomorrow) L10n.s(ctx, R.string.w_tomorrow, named) else named
        rv.setTextViewText(R.id.next_name, nextLabel)
        // The Arabic name sits under the translated one; in Arabic it would repeat.
        if (spec.arabic) rv.setTextViewText(R.id.next_ar, if (L10n.lang(ctx) == "ar") "" else arabic[snap.next])
        if (spec.nextTime) rv.setTextViewText(R.id.next_time,
            if (spec.timePrefix.isEmpty()) format(ctx, snap.nextAt, snap.use24h) else L10n.s(ctx, R.string.w_at, format(ctx, snap.nextAt, snap.use24h)))
        if (spec.header) {
            rv.setTextViewText(R.id.location, snap.label)
            rv.setTextViewText(R.id.hijri, if (spec.tileSize == "x") "${gregorian(ctx)}\n${L10n.s(ctx, R.string.n_hijri, snap.hijri)}" else snap.hijri)
        }
        if (snap.nextAt != PrayerEngine.UNDEFINED) {
            // Minute-level countdown ("1h 24m"). A per-second Chronometer made
            // the launcher redraw every second, which lags budget phones.
            val ms = snap.nextAt - System.currentTimeMillis()
            rv.setTextViewText(R.id.countdown, if (spec.tileSize != null || spec.clock) L10n.digits(ctx, hhmm(ms)) else left(ctx, ms))
        }
        when (spec.art) {
            "hilal" -> {
                rv.setImageViewBitmap(R.id.shape_art, snap.hilal())
                spec.moonPad?.let { (lit, dark) ->
                    // Keep the text in the dark part of the moon: more padding on the lit side.
                    val ph = com.kulmis.salaad.widget.art.HilalArt.phase(snap.hijriDay)
                    val d = ctx.resources.displayMetrics.density
                    val litPx = ((lit + lit * 3f * ph.thickness) * d).toInt() // clears the crescent
                    val darkPx = (dark * d).toInt()
                    val v = (dark * 1.5f * d).toInt()
                    if (ph.litRight) rv.setViewPadding(R.id.text_box, darkPx, v, litPx, v)
                    else rv.setViewPadding(R.id.text_box, litPx, v, darkPx, v)
                }
            }
            "horizon" -> rv.setImageViewBitmap(R.id.shape_art, snap.horizon())
        }
        if (spec.sunLine) {
            rv.setTextViewText(R.id.sun_line,
                L10n.s(ctx, R.string.w_sun_line, format(ctx, snap.times[1], snap.use24h), format(ctx, snap.times[4], snap.use24h)))
        }
        if (spec.calendar) {
            // "5 Jumada al-Akhirah 1448" -> day "5", month line "Jumada al-Akhirah 1448".
            val parts = snap.hijri.split(' ')
            rv.setTextViewText(R.id.cal_day, parts.firstOrNull() ?: "")
            rv.setTextViewText(R.id.cal_month, parts.drop(1).joinToString(" "))
            if (!spec.calendarDayOnly) rv.setTextViewText(R.id.cal_week, weekdayDate(ctx))
        }
        if (spec.cells) {
            for (i in 0..5) {
                val active = i == snap.current
                rv.setTextViewText(nameIds[i], names[i])
                rv.setTextViewText(timeIds[i], format(ctx, snap.times[i], snap.use24h))
                rv.setInt(cellIds[i], "setBackgroundResource", if (active) spec.cellBgActive else spec.cellBg)
                rv.setTextColor(timeIds[i], ctx.getColor(if (active) spec.accent else spec.text))
                rv.setTextColor(nameIds[i], ctx.getColor(if (active) spec.accent else spec.muted))
            }
        }
        // 2x2 and wide tiles: one short date line ("11 Nov · 2 Jumada al-Akhirah").
        if (spec.tileSize == "m" || spec.tileSize == "w") {
            rv.setTextViewText(R.id.tile_date, "${gregorianShort(ctx)} · ${snap.hijri.substringBeforeLast(' ')}")
        }
        // After the cells loop so palette colours win.
        if (spec.tileSize != null) applyTile(ctx, rv, spec.tileSize, snap.tileTheme, spec.nextTime, if (spec.cells) snap.current else -2)
        return rv
    }

    /** The v2 widgets: one layout per size (Android 12+: all sizes at once). */
    fun renderV2(ctx: Context, mgr: AppWidgetManager, ids: IntArray, kind: W2Kind) {
        if (ids.isEmpty()) return
        val cfg = Store.config(ctx)
        val snap = cfg?.let { snapshot(ctx, it) }
        val res = L10n.res(ctx)
        val rtl = L10n.isRtl(L10n.lang(ctx))
        val fontScale = ctx.resources.configuration.fontScale
        val all = W2.variants(kind)
        AlarmScheduler.scheduleWidgetTick(ctx)
        for (id in ids) {
            val o = W2Options.read(ctx, id)
            val theme = W2Themes.resolve(ctx, o, kind)
            val m = snap?.let { v2Model(ctx, it, o) }
            fun one(v: W2Variant) = W2.build(ctx, res, kind, v, m, theme, rtl, openApp(ctx))
            val rv = if (Build.VERSION.SDK_INT >= 31) {
                RemoteViews(all.associate { v -> W2.startSize(v, fontScale).let { (w, h) -> SizeF(w, h) } to one(v) })
            } else {
                val opts = mgr.getAppWidgetOptions(id)
                val w = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
                val h = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) ?: 0
                // Size not reported yet: a medium layout until the launcher tells us.
                one(if (w == 0 || h == 0) W2.pick(all, 180f, 110f, fontScale) else W2.pick(all, w.toFloat(), h.toFloat(), fontScale))
            }
            mgr.updateAppWidget(id, rv)
        }
    }

    /** The provider class of a placed widget, if it is one of ours. */
    fun providerOf(ctx: Context, id: Int): Class<out AppWidgetProvider>? {
        val name = AppWidgetManager.getInstance(ctx)?.getAppWidgetInfo(id)?.provider?.className ?: return null
        return PRAYER_PROVIDERS.keys.firstOrNull { it.name == name }
    }

    /** Today's real data for the settings preview (null: no location yet). */
    fun previewModel(ctx: Context, o: W2Options): W2Model? =
        Store.config(ctx)?.let { v2Model(ctx, snapshot(ctx, it), o) }

    private fun v2Model(ctx: Context, s: Snapshot, o: W2Options): W2Model {
        val now = System.currentTimeMillis()
        val names = L10n.prayers(ctx).toList()
        val times = (0..5).map { format(ctx, s.times[it], s.use24h) }.toMutableList()
        // After Isha the next prayer is tomorrow's Fajr: show its time in the list too.
        if (s.tomorrow) times[0] = format(ctx, s.nextAt, s.use24h)
        val known = s.nextAt != PrayerEngine.UNDEFINED
        val ms = if (known) s.nextAt - now else 0L
        val span = if (known) s.nextAt - s.prevAt else 0L
        return W2Model(
            names = names,
            times = times,
            next = s.next,
            nextName = if (s.tomorrow) L10n.s(ctx, R.string.w_tomorrow, names[s.next]) else names[s.next],
            nextTime = if (s.nextAt == PrayerEngine.UNDEFINED) "--:--" else com.kulmis.salaad.alarm.Notifier.clock(ctx, s.nextAt, s.use24h),
            // No time for the next prayer (high latitudes): dashes, never a wrong "now".
            left = if (known) left(ctx, ms) else "--",
            leftShort = if (known) L10n.digits(ctx, hhmm(ms)) else "--:--",
            progress = if (span > 0) (((now - s.prevAt) * 1000) / span).toInt().coerceIn(0, 1000) else 0,
            place = s.label,
            hijri = s.hijri,
            weekdayDate = weekdayDate(ctx),
            rtl = L10n.isRtl(L10n.lang(ctx)),
            use24h = s.use24h,
            showHijri = o.hijri,
            showSunrise = o.sunrise,
        )
    }

    fun renderDaily(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        if (ids.isEmpty()) return
        val content = DailyContent.today(ctx)
        fun card(rv: RemoteViews, c: DailyContent.Card, ar: Int, meaning: Int, ref: Int) {
            rv.setTextViewText(ar, c.arabic)
            // Arabic: the Qur'an text alone, as in the app.
            rv.setViewVisibility(meaning, if (c.meaning == null) View.GONE else View.VISIBLE)
            rv.setTextViewText(meaning, c.meaning ?: "")
            rv.setTextViewText(ref, c.ref)
        }
        fun build(layout: Int, withDua: Boolean): RemoteViews {
            val rv = RemoteViews(ctx.packageName, layout)
            rv.setOnClickPendingIntent(R.id.daily_root, openApp(ctx))
            rv.setInt(R.id.daily_root, "setLayoutDirection", L10n.layoutDirection(ctx))
            rv.setTextViewText(R.id.daily_ayah_title, L10n.s(ctx, R.string.w_daily_ayah))
            if (withDua) rv.setTextViewText(R.id.daily_dua_title, L10n.s(ctx, R.string.w_daily_dua))
            if (content != null) {
                card(rv, content.ayah, R.id.ayah_ar, R.id.ayah_en, R.id.ayah_ref)
                if (withDua) card(rv, content.dua, R.id.dua_ar, R.id.dua_en, R.id.dua_ref)
            }
            return rv
        }
        for (id in ids) {
            val rv = if (Build.VERSION.SDK_INT >= 31) {
                RemoteViews(mapOf(SizeF(180f, 100f) to build(R.layout.widget_daily_s, false), SizeF(200f, 220f) to build(R.layout.widget_daily, true)))
            } else {
                val h = mgr.getAppWidgetOptions(id)?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) ?: 0
                if (h in 1..219) build(R.layout.widget_daily_s, false) else build(R.layout.widget_daily, true)
            }
            mgr.updateAppWidget(id, rv)
        }
    }

    /** "1h 24m", "24 min", "<1 min". Rounded up so it never shows 0 early. */
    private fun left(ctx: Context, ms: Long): String {
        if (ms <= 0) return L10n.s(ctx, R.string.w_now)
        val mins = ((ms + 59_999) / 60_000).toInt()
        if (mins < 1) return L10n.s(ctx, R.string.w_lt1)
        return L10n.duration(ctx, mins.toLong())
    }

    /**
     * "01:06" = hours:minutes left, rounded up (matches what people expect).
     * Always Western digits here (Locale.ROOT); L10n.digits switches to
     * Arabic-Indic only when the user chose them. Before, the phone's own
     * locale could turn them into Arabic-Indic or Persian digits.
     */
    internal fun hhmm(ms: Long): String {
        if (ms <= 0) return "00:00"
        val mins = ((ms + 59_999) / 60_000).toInt()
        return "%02d:%02d".format(java.util.Locale.ROOT, mins / 60, mins % 60)
    }

    /** [current] = highlighted row for the wide layout, or -2 when there is no list. */
    private fun applyTile(ctx: Context, rv: RemoteViews, size: String, theme: String, hasTime: Boolean, current: Int) {
        val t = if (theme in TILE_THEMES) theme else "midnight"
        val res = ctx.resources
        val pkg = ctx.packageName
        val bg = res.getIdentifier("tile_${t}_$size", "drawable", pkg)
        if (bg != 0) rv.setInt(R.id.widget_root, "setBackgroundResource", bg)
        fun color(name: String) = res.getIdentifier("tile_${t}_$name", "color", pkg).let { if (it != 0) ctx.getColor(it) else null }
        val title = color("title")
        val digits = color("digits")
        title?.let { rv.setTextColor(R.id.next_name, it) }
        digits?.let { rv.setTextColor(R.id.countdown, it) }
        if (hasTime) color("sub")?.let { rv.setTextColor(R.id.next_time, it) }
        if (size == "m" || size == "w") color("sub")?.let { rv.setTextColor(R.id.tile_date, it) }
        if (size == "x") {
            // Badge colours from the palette: a deep rim and a lighter face.
            val (top, bottom) = BADGE[t] ?: BADGE.getValue("midnight")
            rv.setInt(R.id.badge_rim, "setColorFilter", shade(bottom, 0.55f))
            rv.setInt(R.id.badge_fill, "setColorFilter", mix(top, bottom, 0.55f))
        }
        if (size == "w" || size == "x") {
            val face = res.getIdentifier("tile_${t}_face", "drawable", pkg)
            if (face != 0) rv.setInt(R.id.tile_face, "setBackgroundResource", face)
            // Names and times on the rim use the title colour; the current row's time
            // glows in the palette accent. Sand (light rim) gets a light cream pill.
            for (i in 0..5) {
                title?.let { rv.setTextColor(nameIds[i], it); rv.setTextColor(timeIds[i], it) }
                if (i == current) {
                    digits?.let { rv.setTextColor(timeIds[i], it) }
                    if (t == "sand") {
                        rv.setInt(cellIds[i], "setBackgroundResource", R.drawable.tile_row_active_light)
                    } else {
                        rv.setTextColor(nameIds[i], 0xFFFFFFFF.toInt())
                    }
                }
            }
        }
    }

    private val TILE_THEMES = setOf("midnight", "plum", "ocean", "sand", "graphite", "amber", "sunset")

    /** Palette gradient (top, bottom) colours, as in res/drawable/tile_*_w.xml. */
    private val BADGE = mapOf(
        "midnight" to (0xFF56679B.toInt() to 0xFF2A3558.toInt()),
        "plum" to (0xFF9A6796.toInt() to 0xFF55304F.toInt()),
        "ocean" to (0xFF55A0B8.toInt() to 0xFF2A5D72.toInt()),
        "sand" to (0xFFF1E6D0.toInt() to 0xFFC9B48C.toInt()),
        "graphite" to (0xFF6B7079.toInt() to 0xFF353940.toInt()),
        "amber" to (0xFFC99A5A.toInt() to 0xFF7A5427.toInt()),
        "sunset" to (0xFFE08A6A.toInt() to 0xFF8E3E4A.toInt()),
    )

    private fun shade(c: Int, f: Float): Int = Color.rgb(
        (Color.red(c) * f).toInt(), (Color.green(c) * f).toInt(), (Color.blue(c) * f).toInt(),
    )

    private fun mix(a: Int, b: Int, t: Float): Int = Color.rgb(
        (Color.red(a) + (Color.red(b) - Color.red(a)) * t).toInt(),
        (Color.green(a) + (Color.green(b) - Color.green(a)) * t).toInt(),
        (Color.blue(a) + (Color.blue(b) - Color.blue(a)) * t).toInt(),
    )

    /** "11 Nov" */
    private fun gregorianShort(ctx: Context): String {
        val c = Calendar.getInstance()
        return "${L10n.num(ctx, c.get(Calendar.DAY_OF_MONTH))} ${L10n.monthShort(ctx, c.get(Calendar.MONTH))}"
    }

    /** "Monday · 16 Nov" */
    private fun weekdayDate(ctx: Context): String {
        val c = Calendar.getInstance()
        return "${L10n.weekday(ctx, c.get(Calendar.DAY_OF_WEEK))} · ${gregorianShort(ctx)}"
    }

    /** "11 November 2026" */
    private fun gregorian(ctx: Context): String {
        val c = Calendar.getInstance()
        return "${L10n.num(ctx, c.get(Calendar.DAY_OF_MONTH))} ${L10n.month(ctx, c.get(Calendar.MONTH))} ${L10n.num(ctx, c.get(Calendar.YEAR))}"
    }

    /** True if any prayer widget (not the daily card) is on the home screen. */
    fun hasPrayerWidgets(ctx: Context): Boolean {
        val mgr = AppWidgetManager.getInstance(ctx) ?: return false
        return PRAYER_PROVIDERS.keys.any { mgr.getAppWidgetIds(ComponentName(ctx, it)).isNotEmpty() }
    }

    private fun format(ctx: Context, t: Long, use24h: Boolean): String {
        if (t == PrayerEngine.UNDEFINED) return "--:--"
        val c = Calendar.getInstance().apply { timeInMillis = t }
        val h = c.get(Calendar.HOUR_OF_DAY)
        val m = c.get(Calendar.MINUTE)
        if (use24h) return L10n.digits(ctx, "%02d:%02d".format(java.util.Locale.ROOT, h, m))
        val h12 = if (h % 12 == 0) 12 else h % 12
        return L10n.digits(ctx, "%d:%02d".format(java.util.Locale.ROOT, h12, m))
    }

    fun openApp(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx, 2, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
}

/**
 * Ayah and Dua of the Day for the widget: the same file, the same card and the
 * same language rule as the app (lib/data/daily_content.dart), read straight
 * from the APK so the widget works without the Flutter engine. Text is used
 * exactly as bundled (Tanzil Arabic, QuranEnc meanings); nothing is written here.
 */
object DailyContent {
    /** The Flutter asset (assets/data/daily_verses.json) inside the APK. */
    const val ASSET = "flutter_assets/assets/data/daily_verses.json"

    /** [meaning] is null in Arabic (the Qur'an text is shown alone). */
    class Card(val arabic: String, val meaning: String?, val ref: String)
    class Entry(val ayah: Card, val dua: Card)

    @Volatile private var cache: JSONObject? = null

    fun today(ctx: Context): Entry? = try {
        val root = cache ?: ctx.assets.open(ASSET).bufferedReader().use { JSONObject(it.readText()) }.also { cache = it }
        val ayahs = root.getJSONArray("ayah")
        val duas = root.getJSONArray("dua")
        val surahs = root.getJSONArray("surahs")
        val day = epochDay()
        Entry(
            card(ctx, ayahs.getJSONObject(pick(day, ayahs.length())), surahs),
            card(ctx, duas.getJSONObject(pick(day, duas.length(), salt = 17)), surahs),
        )
    } catch (e: Exception) {
        null
    }

    private fun card(ctx: Context, j: JSONObject, surahs: org.json.JSONArray): Card {
        val lang = L10n.lang(ctx)
        val sura = j.getInt("sura")
        val from = j.getInt("from")
        val to = j.getInt("to")
        val ar = j.getJSONArray("ar")
        val arabic = (0 until ar.length()).joinToString(" ") { ar.getString(it) }
        val tr = j.getJSONObject("tr")
        val have = tr.keys().asSequence().toSet()
        val meaning = meaningLang(lang, have)?.let { ml ->
            val list = tr.getJSONArray(ml)
            (0 until list.length()).joinToString(" ") { list.getJSONObject(it).optString("text") }
        }
        val name = if (sura in 1..surahs.length()) surahs.getJSONObject(sura - 1).optString(if (lang == "ar") "ar" else "tr") else "$sura"
        val ref = L10n.digits(ctx, "$sura:$from" + if (to != from) "-$to" else "")
        return Card(arabic, meaning, L10n.s(ctx, R.string.w_daily_ref, name, ref))
    }

    /** Meaning language, as in the app: none in Arabic; English when the language has none. */
    fun meaningLang(lang: String, available: Set<String>): String? = when {
        lang == "ar" -> null
        lang in available -> lang
        else -> "en"
    }

    /**
     * Same card for everyone on a given day (DailyContent.pick in Dart): steps
     * through the list with a stride coprime with its length.
     */
    fun pick(day: Long, n: Int, salt: Int = 0): Int {
        if (n <= 1) return 0
        var k = Math.round(n * 0.618).toInt().coerceIn(1, n - 1)
        while (gcd(k, n) != 1) k = if (k + 1 >= n) 1 else k + 1
        return (((day + salt) % n).toInt() * k) % n
    }

    private tailrec fun gcd(a: Int, b: Int): Int = if (b == 0) a else gcd(b, a % b)

    /** Days since 1970-01-01 for the *local* calendar date. */
    private fun epochDay(): Long {
        val c = Calendar.getInstance()
        val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            clear(); set(c.get(Calendar.YEAR), c.get(Calendar.MONTH), c.get(Calendar.DAY_OF_MONTH))
        }
        return utc.timeInMillis / 86_400_000L
    }
}
