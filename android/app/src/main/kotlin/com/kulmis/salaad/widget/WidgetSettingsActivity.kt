package com.kulmis.salaad.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.RadioGroup
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import com.kulmis.salaad.L10n
import com.kulmis.salaad.R
import com.kulmis.salaad.widget.v2.W2

/**
 * Widget settings: opens when a v2 widget is placed (Android 12+ may skip it;
 * the defaults apply) and from "Reconfigure" on the widget later. Theme,
 * background opacity, Hijri date and sunrise, with a live preview.
 * In the app's language and direction.
 */
class WidgetSettingsActivity : Activity() {
    private var id = AppWidgetManager.INVALID_APPWIDGET_ID
    private lateinit var options: W2Options
    private var provider: Class<out android.appwidget.AppWidgetProvider>? = null

    override fun attachBaseContext(base: Context) = super.attachBaseContext(L10n.wrap(base))

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Backing out of the first setup on Android 8–11 must not add a broken widget.
        setResult(RESULT_CANCELED)
        id = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        provider = WidgetUpdater.providerOf(this, id)
        val look = provider?.let { WidgetUpdater.PRAYER_PROVIDERS[it] } as? WidgetUpdater.Look.New
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID || look == null) {
            finish()
            return
        }
        options = W2Options.read(this, id)
        setContentView(R.layout.w2_settings)

        val themes = findViewById<RadioGroup>(R.id.w2s_themes)
        if (Build.VERSION.SDK_INT < 31) findViewById<View>(R.id.w2s_you).visibility = View.GONE
        themes.check(radioFor(if (options.theme == "you" && Build.VERSION.SDK_INT < 31) "system" else options.theme))
        themes.setOnCheckedChangeListener { _, checked ->
            options = options.copy(theme = themeFor(checked))
            preview(look)
        }

        val value = findViewById<TextView>(R.id.w2s_opacity_value)
        val bar = findViewById<SeekBar>(R.id.w2s_opacity)
        fun showValue(p: Int) {
            value.text = L10n.digits(this, "$p%")
            bar.contentDescription = "${getString(R.string.w2s_opacity)} ${value.text}"
        }
        bar.progress = options.opacityFor(look.kind)
        showValue(bar.progress)
        bar.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(s: SeekBar?, p: Int, fromUser: Boolean) {
                if (!fromUser) return
                options = options.copy(opacity = p)
                showValue(p)
                preview(look)
            }
            override fun onStartTrackingTouch(s: SeekBar?) = Unit
            override fun onStopTrackingTouch(s: SeekBar?) = Unit
        })

        val hijri = findViewById<Switch>(R.id.w2s_hijri)
        hijri.isChecked = options.hijri
        hijri.setOnCheckedChangeListener { _, on -> options = options.copy(hijri = on); preview(look) }
        val sunrise = findViewById<Switch>(R.id.w2s_sunrise)
        sunrise.isChecked = options.sunrise
        sunrise.setOnCheckedChangeListener { _, on -> options = options.copy(sunrise = on); preview(look) }

        findViewById<View>(R.id.w2s_done).setOnClickListener { save() }
        preview(look)
    }

    private fun save() {
        W2Options.write(this, id, options)
        val mgr = AppWidgetManager.getInstance(this)
        provider?.let { WidgetUpdater.render(this, mgr, intArrayOf(id), it) }
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        finish()
    }

    /** The widget as it will look (a 4x2 layout), drawn with this screen's own views. */
    private fun preview(look: WidgetUpdater.Look.New) {
        val frame = findViewById<FrameLayout>(R.id.w2s_preview)
        val theme = W2Themes.resolve(this, options, look.kind)
        val v = W2.pick(W2.variants(look.kind), 250f, 110f)
        val rv = W2.build(this, resources, look.kind, v, WidgetUpdater.previewModel(this, options), theme,
            L10n.isRtl(L10n.lang(this)), null)
        frame.removeAllViews()
        frame.addView(rv.apply(this, frame), FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
    }

    private fun radioFor(theme: String) = when (theme) {
        "light" -> R.id.w2s_light
        "dark" -> R.id.w2s_dark
        "you" -> R.id.w2s_you
        else -> R.id.w2s_system
    }

    private fun themeFor(radio: Int) = when (radio) {
        R.id.w2s_light -> "light"
        R.id.w2s_dark -> "dark"
        R.id.w2s_you -> "you"
        else -> "system"
    }
}
