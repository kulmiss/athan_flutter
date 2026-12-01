package shots

import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import java.io.File
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.android.ide.common.rendering.api.SessionParams
import com.kulmis.salaad.R
import com.kulmis.salaad.widget.v2.W2
import com.kulmis.salaad.widget.v2.W2Kind
import com.kulmis.salaad.widget.v2.W2Model
import com.kulmis.salaad.widget.v2.W2Theme
import org.junit.Rule
import org.junit.Test

class W2Shots {
    private val device = DeviceConfig.PIXEL_5.copy(
            locale = System.getProperty("shots.locale") ?: "en",
            fontScale = (System.getProperty("shots.fontScale") ?: "1.0").toFloat(),
            nightMode = if ((System.getProperty("shots.theme") ?: "dark") == "dark") com.android.resources.NightMode.NIGHT
            else com.android.resources.NightMode.NOTNIGHT,
        )

    @get:Rule val paparazzi = Paparazzi(
        deviceConfig = device,
        theme = "WidgetSettings",
        supportsRtl = true, // as android:supportsRtl in the app manifest
        // Full phone screen; each widget sits at the top-left and the picture is cropped to it
        // afterwards (crop.py). Shrink mode crops right-to-left views wrongly.
        renderingMode = SessionParams.RenderingMode.NORMAL,
    )

    internal fun model(rtl: Boolean): W2Model = sampleModel(paparazzi.context.resources, rtl)

    /** Real home-screen sizes (dp) for 1x1 … 5x2. */
    private val sizes = listOf("1x1" to (64 to 64), "2x1" to (140 to 64), "3x1" to (210 to 64), "4x1" to (290 to 64),
        "2x2" to (140 to 140), "4x2" to (290 to 140), "5x2" to (360 to 140), "3x3" to (210 to 210),
        "4x3" to (290 to 210), "4x4" to (290 to 290))

    private fun shoot(kind: W2Kind, noLocation: Boolean = false) {
        val dark = (System.getProperty("shots.theme") ?: "dark") == "dark"
        val rtl = (System.getProperty("shots.locale") ?: "en") == "ar"
        val ctx = paparazzi.context
        val d = ctx.resources.displayMetrics.density
        val t = (if (dark) W2Theme.DARK else W2Theme.LIGHT).let { if (kind == W2Kind.GLASS) it.withAlpha(0) else it }.forWallpaper()
        for ((name, wh) in sizes) {
            val v = W2.pick(W2.variants(kind), wh.first.toFloat(), wh.second.toFloat(), ctx.resources.configuration.fontScale)
            val rv = W2.build(ctx, ctx.resources, kind, v, if (noLocation) null else model(rtl), t, rtl, null)
            val frame = FrameLayout(ctx).apply {
                layoutParams = ViewGroup.LayoutParams((wh.first * d).toInt(), (wh.second * d).toInt())
                setBackgroundColor(if (kind == W2Kind.GLASS) 0xFF3B6E8F.toInt() else 0xFF7A8794.toInt())
                // The test frame stays left-to-right; the widget inside sets its own
                // direction from the app language, as on a phone.
                layoutDirection = View.LAYOUT_DIRECTION_LTR
            }
            val view = rv.apply(ctx, frame)
            frame.addView(view, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            val wPx = (wh.first * d).toInt(); val hPx = (wh.second * d).toInt()
            frame.measure(View.MeasureSpec.makeMeasureSpec(wPx, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(hPx, View.MeasureSpec.EXACTLY))
            frame.layout(0, 0, wPx, hPx)
            val bad = mutableListOf<String>()
            check(frame, bad)
            bad.forEach { problems += "${kind.name.lowercase()}${if (noLocation) "-noloc" else ""} $name ${v.id}: $it" }
            val screen = FrameLayout(ctx).apply {
                layoutDirection = View.LAYOUT_DIRECTION_LTR
                setBackgroundColor(0xFFFFFFFF.toInt())
                addView(frame, FrameLayout.LayoutParams(wPx, hPx, android.view.Gravity.TOP or android.view.Gravity.LEFT))
            }
            paparazzi.snapshot(screen, "${kind.name.lowercase()}${if (noLocation) "_noloc" else ""}_$name")
        }
    }

    private val problems = mutableListOf<String>()

    /** Text that is cut, ellipsised, wrapped or taller than its box. */
    private fun check(v: View, out: MutableList<String>) {
        if (v.visibility != View.VISIBLE) return
        if (v is TextView && v.text.isNotEmpty()) {
            val avail = v.width - v.totalPaddingLeft - v.totalPaddingRight
            val w = v.paint.measureText(v.text.toString())
            val l = v.layout
            val ell = l != null && (0 until l.lineCount).any { l.getEllipsisCount(it) > 0 }
            val lines = l?.lineCount ?: 1
            val fm = v.paint.fontMetrics
            val tall = (fm.descent - fm.ascent) > v.height - v.totalPaddingTop - v.totalPaddingBottom + 2
            if (ell || (v.maxLines == 1 && w > avail + 1) || lines > v.maxLines || tall || v.width <= 0)
                out += "\"${v.text}\" w=${"%.0f".format(w)}/$avail h=${v.height} size=${"%.1f".format(v.textSize / v.resources.displayMetrics.scaledDensity)}sp ell=$ell lines=$lines tall=$tall"
        }
        if (v is ViewGroup) for (i in 0 until v.childCount) check(v.getChildAt(i), out)
    }

    @org.junit.After fun report() {
        val f = File("build/w2-problems-${System.getProperty("shots.locale") ?: "en"}-${System.getProperty("shots.theme") ?: "dark"}-${System.getProperty("shots.fontScale") ?: "1.0"}.txt")
        f.parentFile.mkdirs(); f.appendText(problems.joinToString("\n", postfix = if (problems.isEmpty()) "" else "\n"))
        org.junit.Assert.assertTrue("Cut or overflowing text:\n" + problems.joinToString("\n"), problems.isEmpty())
    }

    @Test fun countdown() = shoot(W2Kind.COUNTDOWN)
    @Test fun minimal() = shoot(W2Kind.MINIMAL)
    @Test fun glass() = shoot(W2Kind.GLASS)
    @Test fun clock() = shoot(W2Kind.CLOCK)
    /** The widget settings screen (layout only; the live preview is drawn by the activity). */
    @Test fun settings() {
        val ctx = paparazzi.context
        val rtl = (System.getProperty("shots.locale") ?: "en") == "ar"
        val root = android.view.LayoutInflater.from(ctx).inflate(R.layout.w2_settings, null)
        val frame = root.findViewById<FrameLayout>(R.id.w2s_preview)
        val v = W2.pick(W2.variants(W2Kind.TODAY), 250f, 110f)
        frame.addView(W2.build(ctx, ctx.resources, W2Kind.TODAY, v, model(rtl), W2Theme.DARK, rtl, null).apply(ctx, frame))
        root.findViewById<android.widget.RadioGroup>(R.id.w2s_themes).check(R.id.w2s_system)
        root.findViewById<android.widget.SeekBar>(R.id.w2s_opacity).progress = 100
        root.findViewById<android.widget.TextView>(R.id.w2s_opacity_value).text = "100%"
        root.findViewById<android.widget.Switch>(R.id.w2s_hijri).isChecked = true
        root.findViewById<android.widget.Switch>(R.id.w2s_sunrise).isChecked = true
        val bg = android.util.TypedValue()
        ctx.theme.resolveAttribute(android.R.attr.colorBackground, bg, true)
        root.setBackgroundColor(bg.data)
        // Like the real dialog: the phone's width, the whole scrollable height.
        paparazzi.unsafeUpdateConfig(renderingMode = SessionParams.RenderingMode.V_SCROLL)
        paparazzi.snapshot(root, "settings")
    }

    @Test fun today() = shoot(W2Kind.TODAY)
    @Test fun noLocation() = shoot(W2Kind.TODAY, noLocation = true)
}

/** Sample data in the device language, from the app's own translated resources. */
fun sampleModel(r: android.content.res.Resources, rtl: Boolean): W2Model {
    val names = r.getStringArray(R.array.prayer_names).toList()
    val months = r.getStringArray(R.array.hijri_months)
    val days = r.getStringArray(R.array.weekdays_mon)
    val gm = r.getStringArray(R.array.months_short)
    val pm = r.getStringArray(R.array.ampm)[1]
    return W2Model(
        names = names, times = listOf("4:52", "6:11", "12:16", "3:37", "6:21", "7:28"),
        next = 3, nextName = names[3], nextTime = "3:37 $pm",
        left = r.getString(R.string.n_dur_hm, "1", "24"), leftShort = "01:24", progress = 380,
        place = if (rtl) "مقديشو" else "Mogadishu", hijri = "28 ${months[4]} 1448",
        weekdayDate = "${days[6]} · 29 ${gm[10]}", rtl = rtl, use24h = false,
    )
}
