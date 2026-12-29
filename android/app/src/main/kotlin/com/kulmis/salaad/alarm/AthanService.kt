package com.kulmis.salaad.alarm

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import com.kulmis.salaad.engine.Store

/**
 * Short-lived foreground service that plays one Athan and stops itself.
 * Started from an exact alarm, which Android exempts from background
 * foreground-service start restrictions.
 */
class AthanService : Service() {
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private val handler = Handler(Looper.getMainLooper())

    // Volume buttons stop the Athan (fade-out). Primary: a media session with
    // a remote volume provider, so Android routes the volume keys to us even
    // on the lock screen. Fallbacks: volume-change broadcast and settings
    // observer, for phones that don't route keys to the session.
    private var session: MediaSession? = null
    private var volumeReceiver: BroadcastReceiver? = null
    private var volumeObserver: ContentObserver? = null
    private var listenSince = 0L
    private var volumeSnapshot: IntArray = IntArray(0)
    private val watchedStreams = intArrayOf(
        AudioManager.STREAM_ALARM, AudioManager.STREAM_MUSIC,
        AudioManager.STREAM_RING, AudioManager.STREAM_NOTIFICATION,
    )

    private fun readVolumes(): IntArray {
        val am = getSystemService(AudioManager::class.java) ?: return IntArray(0)
        return IntArray(watchedStreams.size) { runCatching { am.getStreamVolume(watchedStreams[it]) }.getOrDefault(-1) }
    }

    /** Fallback path: only a real change of a volume level counts. */
    private fun onVolumeMaybeChanged() {
        val now = readVolumes()
        if (volumeSnapshot.isNotEmpty() && !now.contentEquals(volumeSnapshot)) onVolumeKey()
        volumeSnapshot = now
    }
    private var fading = false

    /** When the alarm was due (epoch ms), to measure the delay to first sound. 0 = not a prayer. */
    private var scheduledAt = 0L
    private var diagPrayer = -1

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            shutdown()
            return START_NOT_STICKY
        }
        val prayer = intent?.getIntExtra(EXTRA_PRAYER, 2) ?: 2
        val sound = intent?.getStringExtra(EXTRA_SOUND) ?: "default"
        val preview = intent?.getBooleanExtra(EXTRA_PREVIEW, false) ?: false
        val test = intent?.getBooleanExtra(EXTRA_TEST, false) ?: false
        scheduledAt = intent?.getLongExtra(EXTRA_AT, 0L) ?: 0L
        diagPrayer = if (test) -1 else prayer

        val n = Notifier.athanPlaying(this, prayer, preview, test)
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(Notifier.ID_ATHAN, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(Notifier.ID_ATHAN, n)
        }
        // Quran Radio steps aside for a real Athan and resumes afterwards; a preview
        // that happens to be playing stops, so two Athans never play at once.
        if (!preview) {
            RadioService.onAthanStart()
            PreviewPlayer.stop()
        }
        current = sound
        notifyState(true, sound)
        handler.removeCallbacksAndMessages(null)
        fading = false
        play(Sounds.uri(this, sound, prayer))
        if (!preview) listenForVolumeKeys() else stopListening()
        handler.postDelayed({ shutdown() }, if (preview) 30_000L else 7 * 60_000L)
        return START_NOT_STICKY
    }

    private fun play(uri: Uri) {
        releasePlayer()
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val mp = MediaPlayer()
        player = mp
        try {
            mp.setAudioAttributes(attrs)
            mp.setDataSource(this, uri)
            mp.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            mp.setOnPreparedListener {
                requestFocus(attrs)
                startAtChosenVolume(it)
            }
            mp.setOnCompletionListener { shutdown() }
            mp.setOnErrorListener { _, _, _ -> shutdown(); true }
            mp.prepareAsync()
        } catch (e: Exception) {
            shutdown()
        }
    }

    /** Current loudness factor (0..1) on top of the alarm volume. */
    private var level = 1f

    /**
     * Starts playback at the user's Athan volume. With fade-in on, it starts
     * near silence and rises to that volume over about 10 seconds.
     */
    private fun startAtChosenVolume(mp: MediaPlayer) {
        if (scheduledAt > 0) {
            Diagnostics.recordAthanStart(this, diagPrayer, scheduledAt, System.currentTimeMillis() - scheduledAt)
            scheduledAt = 0L
        }
        val cfg = Store.config(this)
        val target = cfg?.athanVolume ?: 0.8f
        if (cfg?.athanFadeIn == false) {
            level = target
            runCatching { mp.setVolume(level, level) }
            mp.start()
            return
        }
        // Fade length scales with the recording: a quarter of it, 2-10 s.
        // Short Athan (~13 s) -> ~3 s, so the first takbeer is still heard;
        // full Athan (2-4 min) -> 10 s.
        val clipMs = runCatching { mp.duration }.getOrDefault(0)
        val fadeMs = (clipMs / 4).coerceIn(2_000, 10_000).toLong()
        val start = 0.15f // audible from the first word
        level = target * start
        runCatching { mp.setVolume(level, level) }
        mp.start()
        val stepMs = 100L
        val steps = (fadeMs / stepMs).toInt()
        for (i in 1..steps) {
            handler.postDelayed({
                if (player !== mp || fading) return@postDelayed
                val f = i.toFloat() / steps
                level = target * (start + (1f - start) * f * f) // gentle start, faster finish
                runCatching { mp.setVolume(level, level) }
            }, stepMs * i)
        }
    }

    private fun requestFocus(attrs: AudioAttributes) {
        val am = getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs).build()
            focus = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun listenForVolumeKeys() {
        stopListening()
        listenSince = SystemClock.elapsedRealtime()
        volumeSnapshot = readVolumes()
        runCatching {
            val ms = MediaSession(this, "AthanVolumeStop")
            ms.setPlaybackToRemote(object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 100, 50) {
                override fun onAdjustVolume(direction: Int) {
                    if (direction != 0) onVolumeKey()
                }
                override fun onSetVolumeTo(volume: Int) = onVolumeKey()
            })
            ms.setPlaybackState(
                PlaybackState.Builder()
                    .setState(PlaybackState.STATE_PLAYING, 0, 1f)
                    .setActions(PlaybackState.ACTION_STOP or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE)
                    .build()
            )
            ms.setCallback(object : MediaSession.Callback() {
                override fun onStop() = onVolumeKey()
                override fun onPause() = onVolumeKey()
            })
            ms.isActive = true
            session = ms
        }
        runCatching {
            val r = object : BroadcastReceiver() {
                override fun onReceive(c: Context?, i: Intent?) = onVolumeMaybeChanged()
            }
            val f = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
            if (Build.VERSION.SDK_INT >= 33) {
                registerReceiver(r, f, Context.RECEIVER_EXPORTED)
            } else {
                registerReceiver(r, f)
            }
            volumeReceiver = r
        }
        runCatching {
            val o = object : ContentObserver(handler) {
                override fun onChange(selfChange: Boolean) = onVolumeMaybeChanged()
            }
            contentResolver.registerContentObserver(Settings.System.CONTENT_URI, true, o)
            volumeObserver = o
        }
    }

    private fun stopListening() {
        session?.let { runCatching { it.isActive = false; it.release() } }
        session = null
        volumeReceiver?.let { runCatching { unregisterReceiver(it) } }
        volumeReceiver = null
        volumeObserver?.let { runCatching { contentResolver.unregisterContentObserver(it) } }
        volumeObserver = null
    }

    private fun onVolumeKey() {
        // Ignore the first moment (start-up noise from focus/route changes).
        if (SystemClock.elapsedRealtime() - listenSince < 600) return
        fadeOutAndStop()
    }

    /** Smoothly lowers the Athan to silence over ~1.5 s, then stops. */
    private fun fadeOutAndStop(durationMs: Long = 1500L) {
        if (fading) return
        fading = true
        stopListening()
        val mp = player ?: run { shutdown(); return }
        handler.removeCallbacksAndMessages(null)
        val steps = 30
        val stepMs = durationMs / steps
        for (i in 1..steps) {
            handler.postDelayed({
                val v = 1f - i.toFloat() / steps
                // Ease-out curve sounds more natural than a linear ramp.
                val g = v * v * level
                runCatching { mp.setVolume(g, g) }
                if (i == steps) shutdown()
            }, stepMs * i)
        }
    }

    private fun releasePlayer() {
        player?.let { runCatching { it.stop() }; it.release() }
        player = null
        val am = getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            focus?.let { am.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
        focus = null
    }

    private fun shutdown() {
        handler.removeCallbacksAndMessages(null)
        stopListening()
        fading = false
        releasePlayer()
        notifyState(false, current)
        current = null
        RadioService.onAthanEnd()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stopListening()
        releasePlayer()
        if (current != null) {
            notifyState(false, current)
            current = null
        }
        RadioService.onAthanEnd() // no-op unless the radio was paused for this Athan
        super.onDestroy()
    }

    companion object {
        /** Preview/playback state for the Flutter UI (set by MainActivity). */
        @Volatile var stateListener: ((Boolean, String?) -> Unit)? = null

        /** Sound currently playing, or null. */
        @Volatile var current: String? = null
            private set
        private val main = Handler(Looper.getMainLooper())

        fun notifyState(playing: Boolean, sound: String?) {
            main.post { stateListener?.invoke(playing, sound) }
        }

        const val ACTION_STOP = "com.kulmis.salaad.STOP_ATHAN"
        const val EXTRA_PRAYER = "prayer"
        const val EXTRA_SOUND = "sound"
        const val EXTRA_PREVIEW = "preview"
        const val EXTRA_TEST = "test"
        const val EXTRA_AT = "at"

        /** @return false if Android refused to start the foreground service. */
        fun start(
            ctx: Context, prayer: Int, sound: String, preview: Boolean = false, test: Boolean = false,
            scheduledAt: Long = 0L,
        ): Boolean {
            val i = Intent(ctx, AthanService::class.java)
                .putExtra(EXTRA_AT, scheduledAt)
                .putExtra(EXTRA_PRAYER, prayer)
                .putExtra(EXTRA_SOUND, sound)
                .putExtra(EXTRA_PREVIEW, preview)
                .putExtra(EXTRA_TEST, test)
            return try {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
                true
            } catch (e: Exception) {
                false // ForegroundServiceStartNotAllowedException on Android 12+
            }
        }

        fun stop(ctx: Context) {
            ctx.startService(Intent(ctx, AthanService::class.java).setAction(ACTION_STOP))
        }
    }
}

/** Athan audio lives in android/app/src/main/res/raw as athan_*.mp3 / .ogg. */
object Sounds {
    fun list(ctx: Context): List<String> = try {
        Class.forName("com.kulmis.salaad.R\$raw")
            .fields.map { it.name }.filter { it.startsWith("athan") }.sorted()
    } catch (e: Exception) {
        emptyList()
    }

    /** The app's default Athan (mirrors AthanSound.defaultId in Dart). */
    const val DEFAULT = "athan_short_nasser_al_qatami"

    fun uri(ctx: Context, name: String, prayer: Int): Uri {
        val want = if (name == "default") DEFAULT else name
        var res = ctx.resources.getIdentifier(want, "raw", ctx.packageName)
        if (res == 0 && want != DEFAULT) res = ctx.resources.getIdentifier(DEFAULT, "raw", ctx.packageName)
        if (res == 0) {
            // Prefer any bundled Athan (a Fajr-specific one for Fajr) before the system alarm tone.
            val all = list(ctx)
            val pick = if (prayer == 0) all.firstOrNull { it.contains("fajr") } ?: all.firstOrNull()
            else all.firstOrNull { !it.contains("fajr") } ?: all.firstOrNull()
            if (pick != null) res = ctx.resources.getIdentifier(pick, "raw", ctx.packageName)
        }
        if (res != 0) return Uri.parse("android.resource://${ctx.packageName}/$res")
        return RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
    }
}
