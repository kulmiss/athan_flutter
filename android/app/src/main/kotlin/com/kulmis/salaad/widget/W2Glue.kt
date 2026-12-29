package com.kulmis.salaad.widget

import android.content.Context
import android.content.res.Configuration
import android.os.Build
import com.kulmis.salaad.engine.Store
import com.kulmis.salaad.widget.v2.W2Kind
import com.kulmis.salaad.widget.v2.W2Theme

/**
 * One widget's own settings (chosen when it is placed, changeable later).
 * Stored per appWidgetId in the app's native prefs.
 */
data class W2Options(
    /** "system" (follow the phone), "light", "dark" or "you" (Material You, Android 12+). */
    val theme: String = "system",
    /** Card opacity in percent, 0..100. Null = the widget's default (Glass 0, others 100). */
    val opacity: Int? = null,
    val hijri: Boolean = true,
    val sunrise: Boolean = true,
) {
    fun opacityFor(kind: W2Kind): Int = (opacity ?: if (kind == W2Kind.GLASS) 0 else 100).coerceIn(0, 100)

    companion object {
        val THEMES = listOf("system", "light", "dark", "you")
        private fun key(id: Int, k: String) = "w2.$id.$k"

        fun read(ctx: Context, id: Int): W2Options {
            val p = Store.prefs(ctx)
            return W2Options(
                theme = p.getString(key(id, "theme"), null)?.takeIf { it in THEMES } ?: "system",
                opacity = if (p.contains(key(id, "opacity"))) p.getInt(key(id, "opacity"), 100) else null,
                hijri = p.getBoolean(key(id, "hijri"), true),
                sunrise = p.getBoolean(key(id, "sunrise"), true),
            )
        }

        fun write(ctx: Context, id: Int, o: W2Options) {
            val e = Store.prefs(ctx).edit()
                .putString(key(id, "theme"), o.theme)
                .putBoolean(key(id, "hijri"), o.hijri)
                .putBoolean(key(id, "sunrise"), o.sunrise)
            if (o.opacity == null) e.remove(key(id, "opacity")) else e.putInt(key(id, "opacity"), o.opacity.coerceIn(0, 100))
            e.apply()
        }

        fun delete(ctx: Context, ids: IntArray) {
            val e = Store.prefs(ctx).edit()
            for (id in ids) for (k in listOf("theme", "opacity", "hijri", "sunrise")) e.remove(key(id, k))
            e.apply()
        }

        /** Percent (0..100) to alpha (0..255). Pure, tested. */
        fun alpha(percent: Int): Int = (percent.coerceIn(0, 100) * 255 + 50) / 100
    }
}

/** Colours for a widget from its options and the phone's dark mode. */
object W2Themes {
    fun isNight(ctx: Context): Boolean =
        (ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

    /** Pure rule (tested): dark colours or light ones. */
    fun dark(theme: String, phoneNight: Boolean): Boolean = when (theme) {
        "light" -> false
        "dark" -> true
        else -> phoneNight // "system", and "you" follows the phone's dark mode too
    }

    fun resolve(ctx: Context, o: W2Options, kind: W2Kind): W2Theme {
        val night = isNight(ctx)
        val dark = dark(o.theme, night)
        val base = if (o.theme == "you" && Build.VERSION.SDK_INT >= 31) dynamic(ctx, dark) else if (dark) W2Theme.DARK else W2Theme.LIGHT
        return base.withAlpha(W2Options.alpha(o.opacityFor(kind))).forWallpaper()
    }

    /** Material You: the wallpaper-based system palette (Android 12+; callers check). */
    @android.annotation.TargetApi(31)
    private fun dynamic(ctx: Context, dark: Boolean): W2Theme {
        fun c(id: Int) = ctx.getColor(id)
        return if (dark) W2Theme(
            c(android.R.color.system_neutral1_900), c(android.R.color.system_neutral1_50),
            c(android.R.color.system_neutral2_300), c(android.R.color.system_accent1_200), 60, 255, true,
        ) else W2Theme(
            c(android.R.color.system_neutral1_10), c(android.R.color.system_neutral1_900),
            c(android.R.color.system_neutral2_600), c(android.R.color.system_accent1_600), 40, 255, false,
        )
    }
}
