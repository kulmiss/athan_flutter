package com.kulmis.athan.athan

import android.content.Context
import android.content.res.Configuration
import android.content.res.Resources
import com.kulmis.athan.athan.engine.Store
import java.util.Locale

/**
 * Native text in the language chosen inside the app (not the phone's).
 *
 * Flutter sends the language with every config sync ("lang" in WaqtConfig).
 * Notifications, channels, the foreground service and widgets read their
 * strings through [res], so a language change applies the moment the config
 * arrives, and every notification built later (alarms included) uses it.
 *
 * Numbers are formatted here, not by the locale, so Arabic shows Western
 * digits unless the user chose Arabic-Indic digits.
 */
object L10n {
    val LANGS = setOf("en", "ar", "so", "om", "am")

    @Volatile private var cache: Pair<String, Resources>? = null

    fun lang(ctx: Context): String = Store.config(ctx)?.lang?.takeIf { it in LANGS } ?: "en"

    fun res(ctx: Context): Resources {
        val lang = lang(ctx)
        cache?.let { (l, r) -> if (l == lang) return r }
        val base = ctx.applicationContext ?: ctx
        val conf = Configuration(base.resources.configuration)
        val locale = Locale(lang)
        conf.setLocale(locale)
        conf.setLayoutDirection(locale)
        val r = base.createConfigurationContext(conf).resources
        cache = lang to r
        return r
    }

    fun s(ctx: Context, id: Int, vararg args: Any): String =
        if (args.isEmpty()) res(ctx).getString(id) else res(ctx).getString(id, *args)

    fun plural(ctx: Context, id: Int, n: Int, vararg args: Any): String =
        res(ctx).getQuantityString(id, n, num(ctx, n), *args)

    fun prayer(ctx: Context, i: Int): String = res(ctx).getStringArray(R.array.prayer_names)[i]

    fun prayers(ctx: Context): Array<String> = res(ctx).getStringArray(R.array.prayer_names)

    /** [m] 1-12. */
    fun hijriMonth(ctx: Context, m: Int): String = res(ctx).getStringArray(R.array.hijri_months)[m - 1]

    /** "14 Jumada al-Ula 1448" from [year, month, day]. */
    fun hijri(ctx: Context, h: IntArray): String = "${num(ctx, h[2])} ${hijriMonth(ctx, h[1])} ${num(ctx, h[0])}"

    /** Calendar.DAY_OF_WEEK (1 = Sunday). */
    fun weekday(ctx: Context, calendarDay: Int): String =
        res(ctx).getStringArray(R.array.weekdays_mon)[(calendarDay + 5) % 7]

    fun month(ctx: Context, m0: Int): String = res(ctx).getStringArray(R.array.months)[m0]
    fun monthShort(ctx: Context, m0: Int): String = res(ctx).getStringArray(R.array.months_short)[m0]

    fun ampm(ctx: Context, hour: Int): String = res(ctx).getStringArray(R.array.ampm)[if (hour < 12) 0 else 1]

    fun radioStyle(ctx: Context, style: String): String {
        val i = when (style) {
            "Hafs · Murattal" -> 0
            "Al-Soosi from Abu Amr" -> 1
            "Khalaf from Hamzah" -> 2
            "Many reciters" -> 3
            else -> return style
        }
        return res(ctx).getStringArray(R.array.radio_styles)[i]
    }

    fun num(ctx: Context, n: Int): String = digits(ctx, n.toString())
    fun num(ctx: Context, n: Long): String = digits(ctx, n.toString())

    /** Western → Arabic-Indic digits when the user chose them (Arabic only). */
    fun digits(ctx: Context, s: String): String {
        val cfg = Store.config(ctx) ?: return s
        if (cfg.lang != "ar" || !cfg.arabicDigits) return s
        val b = StringBuilder(s.length)
        for (c in s) b.append(if (c in '0'..'9') '\u0660' + (c - '0') else c)
        return b.toString()
    }

    /** "1 hr 24 min", "28 min". */
    fun duration(ctx: Context, mins: Long): String {
        val h = mins / 60
        val m = mins % 60
        return when {
            h == 0L -> s(ctx, R.string.n_dur_m, num(ctx, m))
            m == 0L -> s(ctx, R.string.n_dur_h, num(ctx, h))
            else -> s(ctx, R.string.n_dur_hm, num(ctx, h), num(ctx, m))
        }
    }
}
