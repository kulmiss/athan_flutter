package shots

import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.TextView
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.android.ide.common.rendering.api.SessionParams
import org.junit.Rule
import org.junit.Test

/**
 * The Tile widget in each of its 7 palettes, coloured the way Widgets.kt (applyTile)
 * colours it on the phone: flat rim and face, palette text colours, and the next
 * prayer's row highlighted (Maghrib, row 4).
 */
class TileShots {
    @get:Rule val paparazzi = Paparazzi(
        deviceConfig = DeviceConfig.PIXEL_5,
        supportsRtl = true,
        renderingMode = SessionParams.RenderingMode.NORMAL,
    )

    private val palettes = listOf("midnight", "plum", "ocean", "sand", "graphite", "amber", "sunset")
    private val badge = mapOf( // (rim, face), as WidgetUpdater.BADGE
        "midnight" to (0xFF3F4D7A.toInt() to 0xFF141D3B.toInt()), "plum" to (0xFF784B73.toInt() to 0xFF301834.toInt()),
        "ocean" to (0xFF3F7E95.toInt() to 0xFF0D3242.toInt()), "sand" to (0xFFDDCCAA.toInt() to 0xFFF8F1E2.toInt()),
        "graphite" to (0xFF50555D.toInt() to 0xFF1D2025.toInt()), "amber" to (0xFFA27741.toInt() to 0xFF3B2810.toInt()),
        "sunset" to (0xFFB7645A.toInt() to 0xFF3A1725.toInt()),
    )
    private val layouts = listOf("s" to (64 to 64), "m" to (140 to 140), "l" to (290 to 140), "xl" to (290 to 290))

    @Test fun tiles() {
        val ctx = paparazzi.context
        val r = ctx.resources
        val d = r.displayMetrics.density
        fun id(name: String, type: String) = r.getIdentifier(name, type, ctx.packageName)
        for (t in palettes) for ((size, wh) in layouts) {
            val v = LayoutInflater.from(ctx).inflate(id("widget_tile_$size", "layout"), FrameLayout(ctx), false)
            fun <T : View> f(name: String): T? = v.findViewById(id(name, "id"))
            // The large badge has no tile_*_x background (the badge is drawn by its two images).
            if (size != "xl") f<View>("widget_root")?.setBackgroundResource(id("tile_${t}_${if (size == "l") "w" else size}", "drawable"))
            val title = ctx.getColor(id("tile_${t}_title", "color"))
            val digits = ctx.getColor(id("tile_${t}_digits", "color"))
            val sub = ctx.getColor(id("tile_${t}_sub", "color"))
            f<TextView>("next_name")?.setTextColor(title)
            f<TextView>("countdown")?.setTextColor(digits)
            f<TextView>("next_time")?.setTextColor(sub)
            f<TextView>("tile_date")?.setTextColor(sub)
            if (size == "xl") {
                val (rim, face) = badge.getValue(t)
                f<ImageView>("badge_rim")?.setColorFilter(face)
                f<ImageView>("badge_fill")?.setColorFilter(rim)
                for (p in listOf("location", "hijri")) {
                    f<TextView>(p)?.setBackgroundResource(id("tile_${t}_face", "drawable"))
                    f<TextView>(p)?.setTextColor(title)
                }
            }
            if (size == "l" || size == "xl") {
                f<View>("tile_face")?.setBackgroundResource(id("tile_${t}_face", "drawable"))
                for (i in 0..5) {
                    f<TextView>("name_$i")?.setTextColor(title)
                    f<TextView>("time_$i")?.setTextColor(title)
                }
                f<View>("cell_4")?.setBackgroundResource(id(if (t == "sand") "tile_row_active_light" else "tile_row_active", "drawable"))
                f<TextView>("time_4")?.setTextColor(digits)
                if (t != "sand") f<TextView>("name_4")?.setTextColor(0xFFFFFFFF.toInt())
            }
            val w = (wh.first * d).toInt(); val h = (wh.second * d).toInt()
            val frame = FrameLayout(ctx).apply { setBackgroundColor(0xFF101010.toInt()) }
            frame.addView(v, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            val screen = FrameLayout(ctx).apply {
                setBackgroundColor(0xFFFFFFFF.toInt())
                addView(frame, FrameLayout.LayoutParams(w, h, Gravity.TOP or Gravity.LEFT))
            }
            paparazzi.snapshot(screen, "tile_${t}_$size")
        }
    }
}
