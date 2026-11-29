package com.kulmis.salaad.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.kulmis.salaad.L10n
import com.kulmis.salaad.MainActivity
import com.kulmis.salaad.R
import com.kulmis.salaad.alarm.RadioService
import com.kulmis.salaad.alarm.RadioStations
import com.kulmis.salaad.engine.Store

/**
 * Quran Radio on the home screen: the reciter, live status, and play/stop
 * (plus previous/next when wide). The buttons start or stop RadioService
 * directly, so it works without opening the app. Updated by RadioService on
 * every state change (connecting, playing, paused for the Athan, stopped).
 *
 * Sizes: 1x1 round play button · 2x1 button + reciter · 4x1 and up adds the
 * Arabic name, ◀ ▶ to change reciter and a live dot.
 */
class RadioWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = RadioWidget.render(ctx, mgr, ids)

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle?) =
        RadioWidget.render(ctx, mgr, intArrayOf(id))
}

object RadioWidget {
    /** Station shown when nothing plays: the last one played, else the app's choice. */
    private const val KEY_LAST = "radio_last"

    /** What the widget shows for a RadioService state. */
    /** [status] is a string resource (translated at draw time, see L10n). */
    data class Look(val status: Int, val active: Boolean, val busy: Boolean, val live: Boolean)

    fun look(state: String): Look = when (state) {
        RadioService.STATE_PLAYING -> Look(R.string.rw_live, active = true, busy = false, live = true)
        RadioService.STATE_BUFFERING -> Look(R.string.rw_connecting, active = true, busy = true, live = false)
        RadioService.STATE_PAUSED_ATHAN -> Look(R.string.rw_paused, active = true, busy = false, live = false)
        RadioService.STATE_ERROR -> Look(R.string.rw_offline, active = false, busy = false, live = false)
        else -> Look(R.string.rw_idle, active = false, busy = false, live = false)
    }

    /** Reciter names are proper names; in Arabic their Arabic spelling is shown. */
    fun stationName(ctx: Context, st: RadioStations.Station): String = when {
        L10n.lang(ctx) == "ar" -> st.arabic
        st.id == "mix" -> L10n.res(ctx).getString(R.string.radio_main)
        else -> st.name
    }

    fun rememberLast(ctx: Context, id: String) = Store.prefs(ctx).edit().putString(KEY_LAST, id).apply()

    /** The station on screen: what's playing, else the last played, else the app setting. */
    fun shownStation(ctx: Context): RadioStations.Station {
        val active = RadioService.stationId
        if (active != null && RadioService.isActive) return RadioStations.byId(active)
        val last = Store.prefs(ctx).getString(KEY_LAST, null)
        return RadioStations.byId(last ?: Store.config(ctx)?.radioStation ?: RadioStations.FEATURED)
    }

    fun update(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx) ?: return
        val ids = mgr.getAppWidgetIds(ComponentName(ctx, RadioWidgetProvider::class.java))
        if (ids.isNotEmpty()) render(ctx, mgr, ids)
    }

    private class Size(val layout: Int, val minW: Float, val minH: Float, val wide: Boolean)

    private val sizes = listOf(
        Size(R.layout.widget_radio_s, 40f, 40f, false),
        Size(R.layout.widget_radio_m, 110f, 40f, false),
        Size(R.layout.widget_radio_w, 220f, 40f, true),
    )

    fun render(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val station = shownStation(ctx)
        val look = look(RadioService.state)
        for (id in ids) {
            val rv = if (Build.VERSION.SDK_INT >= 31) {
                RemoteViews(sizes.associate { SizeF(it.minW, it.minH) to build(ctx, it, station, look) })
            } else {
                val w = mgr.getAppWidgetOptions(id)?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
                build(ctx, sizes.lastOrNull { w >= it.minW } ?: sizes[1], station, look)
            }
            mgr.updateAppWidget(id, rv)
        }
    }

    private fun build(ctx: Context, size: Size, st: RadioStations.Station, look: Look): RemoteViews {
        val rv = RemoteViews(ctx.packageName, size.layout)
        rv.setOnClickPendingIntent(R.id.radio_root, openApp(ctx))
        rv.setInt(R.id.radio_root, "setLayoutDirection", L10n.layoutDirection(ctx))
        rv.setTextViewText(R.id.radio_station, stationName(ctx, st))
        rv.setTextViewText(R.id.radio_status, L10n.s(ctx, look.status))
        rv.setImageViewResource(R.id.radio_play, if (look.active) R.drawable.ic_radio_stop else R.drawable.ic_radio_play)
        rv.setContentDescription(R.id.radio_play, if (look.active) L10n.s(ctx, R.string.rw_stop_desc) else L10n.s(ctx, R.string.rw_play_desc, stationName(ctx, st)))
        rv.setViewVisibility(R.id.radio_progress, if (look.busy) View.VISIBLE else View.GONE)
        rv.setViewVisibility(R.id.radio_live, if (look.live) View.VISIBLE else View.GONE)
        rv.setOnClickPendingIntent(R.id.radio_play, if (look.active) stopIntent(ctx) else playIntent(ctx, st, 1))
        if (size.wide) {
            rv.setTextViewText(R.id.radio_arabic, if (L10n.lang(ctx) == "ar") L10n.radioStyle(ctx, st.style) else "${st.arabic} · ${L10n.radioStyle(ctx, st.style)}")
            rv.setOnClickPendingIntent(R.id.radio_prev, playIntent(ctx, RadioStations.step(st.id, -1), 2))
            rv.setOnClickPendingIntent(R.id.radio_next, playIntent(ctx, RadioStations.step(st.id, 1), 3))
        }
        return rv
    }

    /** Starts RadioService on [st]. A widget tap may start a foreground service (Android allows it). */
    private fun playIntent(ctx: Context, st: RadioStations.Station, code: Int): PendingIntent {
        val i = RadioService.playIntent(ctx, st.id, stationName(ctx, st), st.urls)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return if (Build.VERSION.SDK_INT >= 26) PendingIntent.getForegroundService(ctx, 7400 + code, i, flags)
        else PendingIntent.getService(ctx, 7400 + code, i, flags)
    }

    private fun stopIntent(ctx: Context): PendingIntent = PendingIntent.getService(
        ctx, 7409, Intent(ctx, RadioService::class.java).setAction(RadioService.ACTION_STOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun openApp(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx, 7410, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
