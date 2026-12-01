package shots

import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.android.ide.common.rendering.api.SessionParams
import com.kulmis.salaad.widget.v2.W2
import com.kulmis.salaad.widget.v2.W2Kind
import com.kulmis.salaad.widget.v2.W2Theme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * A launcher updates a widget that is already on screen by re-applying the new
 * RemoteViews onto the old views (RemoteViews.reapply). Pieces added with
 * addView must not pile up: after 3 updates the widget must have exactly as
 * many views as when it was first drawn. (Bug seen on a Samsung A16, Nov 2026:
 * every minute added another copy of the prayer list.)
 */
class W2ReapplyTest {
    @get:Rule val paparazzi = Paparazzi(
        deviceConfig = DeviceConfig.PIXEL_5,
        theme = "WidgetSettings",
        supportsRtl = true,
        renderingMode = SessionParams.RenderingMode.NORMAL,
    )

    private fun count(v: View): Int =
        if (v is ViewGroup) 1 + (0 until v.childCount).sumOf { count(v.getChildAt(it)) } else 1

    @Test fun updatesDoNotStack() {
        val ctx = paparazzi.context
        val res = ctx.resources
        val bad = mutableListOf<String>()
        var checked = 0
        for (kind in W2Kind.values()) for (v in W2.variants(kind)) for (noLoc in listOf(false, true)) {
            fun rv() = W2.build(ctx, res, kind, v, if (noLoc) null else sampleModel(res, false), W2Theme.DARK, false, null)
            val view = rv().apply(ctx, FrameLayout(ctx))
            val fresh = count(view)
            repeat(3) { rv().reapply(ctx, view) }
            val after = count(view)
            checked++
            if (after != fresh) bad += "$kind/${v.id}${if (noLoc) "/no-location" else ""}: $fresh views, $after after 3 updates"
        }
        println("W2ReapplyTest: checked $checked layouts, ${bad.size} stacked")
        bad.forEach { println("  STACKED $it") }
        assertTrue("Widget pieces pile up on update:\n" + bad.joinToString("\n"), bad.isEmpty())
    }
}
