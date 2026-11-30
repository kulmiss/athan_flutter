package shots

import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.android.ide.common.rendering.api.SessionParams
import org.junit.Rule
import org.junit.Test

/**
 * The five art widgets (Mihrab, Tile, Calendar, Hilal, Horizon) as layouts, with their
 * built-in sample text, to check how they mirror in Arabic. Their pictures and real text
 * come from Widgets.kt at run time, so this is a layout check only.
 */
class ArtLayoutShots {
    @get:Rule val paparazzi = Paparazzi(
        deviceConfig = DeviceConfig.PIXEL_5.copy(locale = System.getProperty("shots.locale") ?: "en"),
        supportsRtl = true,
        renderingMode = SessionParams.RenderingMode.NORMAL,
    )

    private val layouts = listOf(
        "widget_mihrab_s" to (140 to 64), "widget_mihrab_m" to (290 to 140), "widget_mihrab_l" to (210 to 290),
        "widget_tile_s" to (64 to 64), "widget_tile_m" to (140 to 140), "widget_tile_l" to (290 to 140),
        "widget_tile_xl" to (290 to 290), "widget_calendar_s" to (64 to 64), "widget_calendar_m" to (140 to 140),
        "widget_calendar_w" to (290 to 140), "widget_calendar_l" to (210 to 290), "widget_horizon_s" to (64 to 64),
        "widget_horizon_t" to (140 to 64), "widget_horizon_t" to (290 to 64),
        "widget_horizon_m" to (140 to 140), "widget_horizon_w" to (290 to 140), "widget_horizon_w" to (290 to 210),
    )

    @Test fun art() {
        val ctx = paparazzi.context
        val d = ctx.resources.displayMetrics.density
        val rtl = (System.getProperty("shots.locale") ?: "en") == "ar"
        for ((name, wh) in layouts) {
            val id = ctx.resources.getIdentifier(name, "layout", ctx.packageName).takeIf { it != 0 } ?: continue
            val w = (wh.first * d).toInt(); val h = (wh.second * d).toInt()
            val frame = FrameLayout(ctx).apply { setBackgroundColor(0xFF7A8794.toInt()) }
            val v = LayoutInflater.from(ctx).inflate(id, frame, false)
            // As Widgets.kt does on the phone: the widget's direction follows the app language.
            v.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            frame.addView(v, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            val screen = FrameLayout(ctx).apply {
                layoutDirection = View.LAYOUT_DIRECTION_LTR
                setBackgroundColor(0xFFFFFFFF.toInt())
                addView(frame, FrameLayout.LayoutParams(w, h, Gravity.TOP or Gravity.LEFT))
            }
            paparazzi.snapshot(screen, "art_${name.removePrefix("widget_")}_${wh.first}x${wh.second}")
        }
    }
}
