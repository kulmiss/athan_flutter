package shots

import android.view.ViewGroup
import android.widget.FrameLayout
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.android.ide.common.rendering.api.SessionParams
import com.kulmis.salaad.widget.v2.W2
import com.kulmis.salaad.widget.v2.W2Kind
import com.kulmis.salaad.widget.v2.W2Theme
import org.junit.Rule
import org.junit.Test

/**
 * Full-resolution widget-list previews (English, dark). Its own class: shrink mode, which
 * gives sharp crops, only works with right-to-left off. previews.py turns them into PNGs.
 */
class W2PreviewShots {
    @get:Rule val paparazzi = Paparazzi(
        deviceConfig = DeviceConfig.PIXEL_5.copy(locale = "en", nightMode = com.android.resources.NightMode.NIGHT),
        renderingMode = SessionParams.RenderingMode.SHRINK,
    )

    @Test fun previews() {
        val ctx = paparazzi.context
        val d = ctx.resources.displayMetrics.density
        for ((kind, wh) in listOf(W2Kind.TODAY to (290 to 140), W2Kind.COUNTDOWN to (140 to 140), W2Kind.MINIMAL to (210 to 64),
            W2Kind.GLASS to (290 to 140), W2Kind.CLOCK to (290 to 140))) {
            val t = if (kind == W2Kind.GLASS) W2Theme.DARK.withAlpha(0).forWallpaper() else W2Theme.DARK
            val v = W2.pick(W2.variants(kind), wh.first.toFloat(), wh.second.toFloat())
            val frame = FrameLayout(ctx).apply {
                layoutParams = ViewGroup.LayoutParams((wh.first * d).toInt(), (wh.second * d).toInt())
                setBackgroundColor(if (kind == W2Kind.GLASS) 0xFF3B6E8F.toInt() else 0x00000000)
            }
            frame.addView(W2.build(ctx, ctx.resources, kind, v, sampleModel(ctx.resources, false), t, false, null).apply(ctx, frame),
                FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            paparazzi.snapshot(frame, "preview_${kind.name.lowercase()}")
        }
    }
}
