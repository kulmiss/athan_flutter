package com.kulmis.salaad.alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import com.kulmis.salaad.L10n
import com.kulmis.salaad.MainActivity
import com.kulmis.salaad.R
import com.kulmis.salaad.engine.PrayerEngine
import com.kulmis.salaad.engine.Store
import java.text.DateFormat
import java.util.Date

object Notifier {
    const val ID_ATHAN = 1001
    const val ID_PRAYER = 1002
    const val ID_REMINDER = 1003
    const val ID_SILENT = 1004
    const val ID_LOCATION = 1005
    const val TEST_PRAYER = 2
    const val ID_KEEPALIVE = 1006
    const val ID_RADIO = 1007
    /** v2: default importance (silent) so it shows in the status bar and the main list, not "Silent". */
    private const val CH_RADIO = "quran_radio_v2"
    /** v2: default importance (silent) so it sits near the top, not in "Silent". */
    const val CH_KEEPALIVE = "next_prayer_v2"
    private const val CH_KEEPALIVE_OLD = "keep_alive"

    private const val CH_ATHAN = "athan"
    private const val CH_PRAYER = "prayer_time"
    private const val CH_REMINDER = "reminder"
    private const val CH_RAMADAN = "ramadan"
    private const val ID_RAMADAN = 7_301
    private const val CH_STATUS = "status"
    /** Firebase Cloud Messaging announcements (AndroidManifest default_notification_channel_id). */
    const val CH_NEWS = "announcements"

    private const val ACCENT = 0xFFE3B75C.toInt()

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
        // Names follow the app language; re-creating a channel with the same id only
        // renames it (sound and importance chosen by the user are kept).
        fun t(id: Int) = L10n.s(ctx, id)
        val athan = NotificationChannel(CH_ATHAN, t(R.string.n_ch_athan), NotificationManager.IMPORTANCE_HIGH).apply {
            description = t(R.string.n_ch_athan_desc)
            setSound(null, null) // the service plays the audio itself
            setShowBadge(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        val prayer = NotificationChannel(CH_PRAYER, t(R.string.n_ch_prayer), NotificationManager.IMPORTANCE_HIGH).apply {
            description = t(R.string.n_ch_prayer_desc)
            setSound(
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT).build(),
            )
            enableVibration(true)
        }
        val reminder = NotificationChannel(CH_REMINDER, t(R.string.n_ch_reminder), NotificationManager.IMPORTANCE_DEFAULT)
            .apply { description = t(R.string.n_ch_reminder_desc) }
        val status = NotificationChannel(CH_STATUS, t(R.string.n_ch_status), NotificationManager.IMPORTANCE_LOW)
            .apply { description = t(R.string.n_ch_status_desc); setShowBadge(false) }
        // Default importance ranks it with normal notifications (near the top)
        // instead of the collapsed "Silent" group, but with no sound,
        // vibration or pop-up.
        val keep = NotificationChannel(CH_KEEPALIVE, t(R.string.n_ch_next), NotificationManager.IMPORTANCE_DEFAULT)
            .apply {
                description = t(R.string.n_ch_next_desc)
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
                enableLights(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
        val ramadan = NotificationChannel(CH_RAMADAN, t(R.string.n_ch_ramadan), NotificationManager.IMPORTANCE_HIGH)
            .apply { description = t(R.string.n_ch_ramadan_desc) }
        nm.createNotificationChannels(listOf(athan, prayer, reminder, status, keep, ramadan))
        val radio = NotificationChannel(CH_RADIO, t(R.string.n_ch_radio), NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = t(R.string.n_ch_radio_desc)
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        nm.createNotificationChannel(radio)
        // Announcements sent from the Firebase console (Eid, Ramadan, updates).
        nm.createNotificationChannel(
            NotificationChannel(CH_NEWS, t(R.string.n_ch_news), NotificationManager.IMPORTANCE_DEFAULT)
                .apply { description = t(R.string.n_ch_news_desc) }
        )
        nm.deleteNotificationChannel(CH_KEEPALIVE_OLD)
        nm.deleteNotificationChannel("quran_radio") // v1 was low importance (hidden in "Silent")
    }

    private fun builder(ctx: Context, channel: String): Notification.Builder {
        ensureChannels(ctx)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, channel)
        else @Suppress("DEPRECATION") Notification.Builder(ctx)
        return b.setSmallIcon(R.drawable.ic_stat_waqt)
            .setColor(ACCENT)
            .setContentIntent(openApp(ctx))
            .setShowWhen(true)
    }

    private fun openApp(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx, 0,
        Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE,
    )

    private fun stopPending(ctx: Context): PendingIntent = PendingIntent.getService(
        ctx, 1, Intent(ctx, AthanService::class.java).setAction(AthanService.ACTION_STOP),
        PendingIntent.FLAG_IMMUTABLE,
    )

    /** "▶ Now playing: Mishary Alafasy · Live" for the merged next-prayer notification. */
    fun radioLine(ctx: Context, station: String, state: String): String = when (state) {
        RadioService.STATE_BUFFERING -> L10n.s(ctx, R.string.n_radio_connecting_to, station)
        RadioService.STATE_PAUSED_ATHAN -> L10n.s(ctx, R.string.n_radio_paused_line, station)
        else -> L10n.s(ctx, R.string.n_radio_playing_line, station)
    }

    /** Collapsed form of [radioLine]: "▶ Mishary Alafasy" while playing. */
    private fun radioShort(ctx: Context, line: String, station: String): String =
        if (line == L10n.s(ctx, R.string.n_radio_playing_line, station)) "▶ $station" else line

    private fun radioStopAction(ctx: Context): Notification.Action {
        val stop = PendingIntent.getService(
            ctx, 7, Intent(ctx, RadioService::class.java).setAction(RadioService.ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Action.Builder(
            Icon.createWithResource(ctx, android.R.drawable.ic_menu_close_clear_cancel), L10n.s(ctx, R.string.n_radio_stop), stop,
        ).build()
    }

    /** Media-style notification while Quran Radio streams and the sticky notification is off (one Stop button). */
    fun radio(ctx: Context, station: String, state: String, session: android.media.session.MediaSession.Token? = null): Notification {
        val stop = PendingIntent.getService(
            ctx, 7, Intent(ctx, RadioService::class.java).setAction(RadioService.ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val text = when (state) {
            RadioService.STATE_BUFFERING -> L10n.s(ctx, R.string.n_radio_connecting)
            RadioService.STATE_PAUSED_ATHAN -> L10n.s(ctx, R.string.n_radio_paused)
            else -> L10n.s(ctx, R.string.n_radio_live)
        }
        val action = Notification.Action.Builder(
            Icon.createWithResource(ctx, android.R.drawable.ic_menu_close_clear_cancel), L10n.s(ctx, R.string.n_stop), stop,
        ).build()
        return builder(ctx, CH_RADIO)
            .setContentTitle(station)
            .setContentText(text)
            .setSubText(L10n.s(ctx, R.string.n_ch_radio))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_TRANSPORT)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(action)
            .setStyle(Notification.MediaStyle().setShowActionsInCompactView(0).also { st -> session?.let { st.setMediaSession(it) } })
            .build()
    }

    fun athanPlaying(ctx: Context, prayer: Int, preview: Boolean, test: Boolean = false): Notification {
        val title = when {
            test -> L10n.s(ctx, R.string.n_test_passed)
            preview -> L10n.s(ctx, R.string.n_preview)
            else -> L10n.s(ctx, R.string.n_time_for, L10n.prayer(ctx, prayer))
        }
        val text = when {
            test -> L10n.s(ctx, R.string.n_test_text)
            preview -> L10n.s(ctx, R.string.n_preview_text)
            else -> L10n.s(ctx, R.string.n_stop_hint)
        }
        val b = builder(ctx, CH_ATHAN)
            .setContentTitle(title)
            .setContentText(text)
            .setCategory(Notification.CATEGORY_ALARM)
            .setOngoing(true)
            .setDeleteIntent(stopPending(ctx))
            .addAction(Notification.Action.Builder(null, L10n.s(ctx, R.string.n_stop), stopPending(ctx)).build())
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION") b.setPriority(Notification.PRIORITY_MAX)
        }
        return b.build()
    }

    /**
     * The time a "Time for …" notification shows: the prayer's own time [at],
     * not when the alarm arrived (a late alarm showed the wrong time).
     * [at] = 0: no prayer time known, show now.
     */
    internal fun shownTime(at: Long, now: Long): Long = if (at > 0) at else now

    fun prayerTime(ctx: Context, prayer: Int, withSound: Boolean, at: Long = 0L) {
        val channel = if (withSound) CH_PRAYER else CH_STATUS
        val b = builder(ctx, channel)
            .setContentTitle(L10n.s(ctx, R.string.n_time_for, L10n.prayer(ctx, prayer)))
            .setContentText(clock(ctx, shownTime(at, System.currentTimeMillis()), Store.config(ctx)?.use24h ?: false))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
        if (Build.VERSION.SDK_INT < 26 && withSound) {
            @Suppress("DEPRECATION") b.setDefaults(Notification.DEFAULT_ALL).setPriority(Notification.PRIORITY_HIGH)
        }
        notify(ctx, ID_PRAYER, b.build())
    }

    fun preReminder(ctx: Context, prayer: Int, minutes: Int) {
        notify(
            ctx, ID_REMINDER,
            builder(ctx, CH_REMINDER)
                .setContentTitle(L10n.plural(ctx, R.plurals.n_reminder_title, minutes, L10n.prayer(ctx, prayer)))
                .setContentText(L10n.s(ctx, R.string.n_reminder_text))
                .setTimeoutAfterCompat(minutes * 60_000L)
                .setAutoCancel(true)
                .build(),
        )
    }

    /** Suhoor reminder: "Suhoor ends at 4:47 AM (in 30 min)". */
    fun suhoor(ctx: Context, imsak: Long, minutes: Int, use24h: Boolean) {
        notify(
            ctx, ID_RAMADAN,
            builder(ctx, CH_RAMADAN)
                .setContentTitle(L10n.plural(ctx, R.plurals.n_suhoor_title, minutes))
                .setContentText(L10n.s(ctx, R.string.n_suhoor_text, clock(ctx, imsak, use24h)))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setTimeoutAfterCompat(minutes * 60_000L + 30 * 60_000L)
                .setAutoCancel(true)
                .build(),
        )
    }

    /**
     * Iftar at Maghrib. No du'a text here: religious text must come from the
     * owner, not be written into the app (an AI-drafted du'a was removed).
     */
    fun iftar(ctx: Context) {
        notify(
            ctx, ID_RAMADAN,
            builder(ctx, CH_RAMADAN)
                .setContentTitle(L10n.s(ctx, R.string.n_iftar_title))
                .setContentText(L10n.s(ctx, R.string.n_iftar_text))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setTimeoutAfterCompat(60 * 60_000L)
                .setAutoCancel(true)
                .build(),
        )
    }

    fun silentActive(ctx: Context, until: Long) {
        notify(
            ctx, ID_SILENT,
            builder(ctx, CH_STATUS)
                .setContentTitle(L10n.s(ctx, R.string.n_silent_title))
                .setContentText(L10n.s(ctx, R.string.n_silent_text, clock(ctx, until, Store.config(ctx)?.use24h ?: false)))
                .setOngoing(false)
                .setTimeoutAfterCompat(until - System.currentTimeMillis())
                .build(),
        )
    }

    /**
     * Pinned "next prayer" notification.
     *   Collapsed (standard Android layout):
     *     line 1: city · "Maghrib 6:02 PM" · live countdown (system-drawn)
     *     line 2: "28 min left" (refreshed once a minute while awake)
     *   Expanded (custom panel under the same header):
     *     Hijri date · "To Maghrib" + live countdown
     *     the six prayers in columns, the current one in amber.
     */
    fun keepAlive(
        ctx: Context,
        next: Int,
        at: Long,
        use24h: Boolean,
        city: String,
        today: LongArray?,
        hijri: String,
        radioLine: String? = null,
    ): Notification {
        val title = city.split(',').first().trim().ifEmpty { "Salaad" }
        val now = System.currentTimeMillis()
        val hasNext = next >= 0 && at > now
        val left = if (hasNext) L10n.s(ctx, R.string.n_left, remaining(ctx, at)) else L10n.s(ctx, R.string.n_athan_active)
        val b = builder(ctx, CH_KEEPALIVE)
            .setContentTitle(title)
            // Collapsed: "28 min left · ▶ Mishary Alafasy" while the radio plays.
            .setContentText(if (radioLine != null) "$left · ${radioShort(ctx, radioLine, RadioService.stationName)}" else left)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (hasNext) {
            // Status-bar icon: mosque with the minutes left under an hour, else an outlined crescent.
            val mins = Math.ceil((at - now) / 60_000.0).toInt()
            if (mins in 1..59) b.setSmallIcon(minutesIcon(ctx, mins)) else b.setSmallIcon(R.drawable.ic_stat_crescent)
            b.setSubText("${L10n.prayer(ctx, next)} ${clock(ctx, at, use24h)}")
                .setWhen(at).setShowWhen(true).setUsesChronometer(true).setChronometerCountDown(true)
        } else {
            b.setShowWhen(false).setSmallIcon(R.drawable.ic_stat_crescent)
        }

        if (today != null) {
            val rv = RemoteViews(ctx.packageName, R.layout.notif_next_expanded)
            rv.setTextViewText(R.id.n_hijri, hijri)
            if (hasNext) {
                rv.setTextViewText(R.id.n_to, L10n.s(ctx, R.string.n_to, L10n.prayer(ctx, next)))
                rv.setChronometer(R.id.n_count, SystemClock.elapsedRealtime() + (at - now), null, true)
                rv.setChronometerCountDown(R.id.n_count, true)
            } else {
                rv.setViewVisibility(R.id.n_to, View.GONE)
                rv.setViewVisibility(R.id.n_count, View.GONE)
            }
            // Current prayer = the last one that has started (before Fajr: Isha).
            val current = (5 downTo 0).firstOrNull { today[it] != PrayerEngine.UNDEFINED && today[it] <= now } ?: 5
            // Current prayer in orange that stands out on the shade: bright on a
            // dark shade, deep on a light one.
            val night = (ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES
            val currentColour = if (night) 0xFFFFA726.toInt() else 0xFFE65100.toInt()
            val nameIds = intArrayOf(R.id.n_name0, R.id.n_name1, R.id.n_name2, R.id.n_name3, R.id.n_name4, R.id.n_name5)
            val timeIds = intArrayOf(R.id.n_time0, R.id.n_time1, R.id.n_time2, R.id.n_time3, R.id.n_time4, R.id.n_time5)
            val names = L10n.prayers(ctx)
            for (i in 0..5) {
                val t = today[i]
                rv.setTextViewText(nameIds[i], names[i])
                rv.setTextViewText(timeIds[i], if (t == PrayerEngine.UNDEFINED) "--:--" else clockShort(ctx, t, use24h))
                if (i == current) {
                    rv.setTextColor(nameIds[i], currentColour)
                    rv.setTextColor(timeIds[i], currentColour)
                }
            }
            if (radioLine != null) {
                rv.setViewVisibility(R.id.n_radio, View.VISIBLE)
                rv.setTextViewText(R.id.n_radio, radioLine)
            }
            b.setStyle(Notification.DecoratedCustomViewStyle()).setCustomBigContentView(rv)
        }
        if (radioLine != null) b.addAction(radioStopAction(ctx))

        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION") b.setPriority(Notification.PRIORITY_DEFAULT)
        }
        return b.build()
    }


    /**
     * Status-bar countdown icon: a solid mosque (two thin minarets, a low dome,
     * a wide body) with the minutes left cut out of the body ("55", "09"),
     * filling it edge to edge. Android draws status-bar icons as a one-colour
     * silhouette, so the cut-out digits show in the status-bar colour.
     * Drawn on a 24-unit grid.
     */
    private fun minutesIcon(ctx: Context, mins: Int): Icon {
        val px = (24 * ctx.resources.displayMetrics.density).toInt().coerceAtLeast(24)
        val u = px / 24f
        val bmp = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }

        val mosque = Path().apply {
            // Minarets: thin shafts with pointed tips at both edges.
            for (x0 in floatArrayOf(0.6f, 21.4f)) {
                addRect(x0 * u, 4f * u, (x0 + 2f) * u, 24f * u, Path.Direction.CW)
                moveTo(x0 * u, 4.2f * u)
                lineTo((x0 + 1f) * u, 0.4f * u)
                lineTo((x0 + 2f) * u, 4.2f * u)
                close()
            }
            // Body.
            addRect(2.2f * u, 9.2f * u, 21.8f * u, 24f * u, Path.Direction.CW)
            // Low dome and its finial.
            moveTo(3.5f * u, 9.6f * u)
            quadTo(12f * u, -3f * u, 20.5f * u, 9.6f * u)
            close()
            addRect(11.6f * u, 1.2f * u, 12.4f * u, 3.6f * u, Path.Direction.CW)
        }
        canvas.drawPath(mosque, fill)

        // Regular-weight digits cut out of the body, scaled to fill it.
        val text = "%02d".format(mins)
        val cut = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR)
            typeface = Typeface.create("sans-serif", Typeface.NORMAL)
            textSize = px.toFloat()
        }
        val r = android.graphics.Rect()
        cut.getTextBounds(text, 0, text.length, r)
        cut.textSize *= minOf(17f * u / r.width(), 12.4f * u / r.height())
        cut.getTextBounds(text, 0, text.length, r)
        canvas.drawText(text, 12f * u - r.width() / 2f - r.left, 17f * u - r.height() / 2f - r.top, cut)
        return Icon.createWithBitmap(bmp)
    }

    /** "1 hr 24 min", "28 min", "1 min". Rounds up so it never shows 0 early. */
    private fun remaining(ctx: Context, at: Long): String =
        L10n.duration(ctx, Math.ceil((at - System.currentTimeMillis()) / 60_000.0).toLong().coerceAtLeast(1))

    /** Column times: "3:30" (12-hour, no AM/PM, to fit six columns) or "15:30". */
    private fun clockShort(ctx: Context, t: Long, use24h: Boolean): String {
        val c = java.util.Calendar.getInstance().apply { timeInMillis = t }
        val h = c.get(java.util.Calendar.HOUR_OF_DAY)
        val m = c.get(java.util.Calendar.MINUTE)
        return L10n.digits(ctx, if (use24h) "%02d:%02d".format(java.util.Locale.ROOT, h, m) else "%d:%02d".format(java.util.Locale.ROOT, if (h % 12 == 0) 12 else h % 12, m))
    }

    /** "5:30 PM" / "17:30" in the app language. */
    fun clock(ctx: Context, t: Long, use24h: Boolean): String {
        val c = java.util.Calendar.getInstance().apply { timeInMillis = t }
        val h = c.get(java.util.Calendar.HOUR_OF_DAY)
        if (use24h) return clockShort(ctx, t, true)
        return "${clockShort(ctx, t, false)} ${L10n.ampm(ctx, h)}"
    }

    fun locationUpdated(ctx: Context) {
        notify(
            ctx, ID_LOCATION,
            builder(ctx, CH_STATUS)
                .setContentTitle(L10n.s(ctx, R.string.n_loc_title))
                .setContentText(L10n.s(ctx, R.string.n_loc_text))
                .setAutoCancel(true)
                .build(),
        )
    }

    fun cancel(ctx: Context, id: Int) {
        ctx.getSystemService(NotificationManager::class.java)?.cancel(id)
    }

    private fun notify(ctx: Context, id: Int, n: Notification) {
        try {
            ctx.getSystemService(NotificationManager::class.java)?.notify(id, n)
        } catch (e: SecurityException) {
            // POST_NOTIFICATIONS not granted (Android 13+): nothing to show.
        }
    }

    private fun Notification.Builder.setTimeoutAfterCompat(ms: Long): Notification.Builder =
        if (Build.VERSION.SDK_INT >= 26 && ms > 0) setTimeoutAfter(ms) else this
}
