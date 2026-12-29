package com.kulmis.salaad.alarm

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import com.kulmis.salaad.engine.Store

/**
 * In-app preview of an Athan while the user browses voices.
 *
 * Unlike a real Athan (AthanService, a foreground service that must show a
 * notification), previews only play while the app is open, so they use a
 * plain MediaPlayer: no notification, no service. Stops after 30 s, when
 * another preview starts, or when the app leaves the screen.
 */
object PreviewPlayer {
    private var player: MediaPlayer? = null
    private val main = Handler(Looper.getMainLooper())
    private val autoStop = Runnable { stop() }

    @Volatile var current: String? = null
        private set

    fun play(ctx: Context, sound: String, prayer: Int): Boolean {
        stop()
        RadioService.stopForPreview(ctx) // never two sounds at once
        val mp = MediaPlayer()
        return try {
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            mp.setDataSource(ctx.applicationContext, Sounds.uri(ctx, sound, prayer))
            mp.setOnCompletionListener { stop() }
            mp.setOnErrorListener { _, _, _ -> stop(); true }
            mp.prepare()
            // Previews play at the chosen Athan volume so you hear the real level.
            val v = Store.config(ctx)?.athanVolume ?: 1f
            mp.setVolume(v, v)
            mp.start()
            player = mp
            current = sound
            AthanService.notifyState(true, sound)
            main.postDelayed(autoStop, 30_000L)
            true
        } catch (e: Exception) {
            // Not yet handed to [player] when prepare fails: release it here.
            if (player !== mp) runCatching { mp.release() }
            stop()
            false
        }
    }

    fun stop() {
        main.removeCallbacks(autoStop)
        player?.let {
            runCatching { it.stop() }
            runCatching { it.release() }
        }
        player = null
        val was = current
        current = null
        if (was != null) AthanService.notifyState(false, was)
    }
}
