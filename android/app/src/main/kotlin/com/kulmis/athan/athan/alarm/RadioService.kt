package com.kulmis.athan.athan.alarm

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager

/**
 * 24/7 Quran radio (live MP3 streams from MP3Quran.net).
 *
 * A foreground "mediaPlayback" service so the stream keeps playing with the
 * screen off. It is fully separate from the prayer alarms: nothing here is
 * needed for the Athan, and the app still works offline without it.
 *
 * Reliability:
 *  - Each station has two hosts (backup.qurango.net, then qurango.net). If one
 *    fails or takes longer than 12 s to start, the other is tried; after that
 *    up to 3 retries with growing gaps (2 s, 4 s, 8 s), then "error".
 *  - Pauses itself when the Athan starts and resumes when the Athan ends.
 *  - Pauses for phone calls / navigation (transient audio focus loss) and
 *    stops when another media app takes over.
 */
class RadioService : Service() {
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private var wifiLock: WifiManager.WifiLock? = null
    // Media session: makes the notification a real media player (notification
    // shade, lock screen, quick settings player on Android 11+).
    private var session: MediaSession? = null
    private val handler = Handler(Looper.getMainLooper())

    private var urls: List<String> = emptyList()
    private var urlIndex = 0
    private var retries = 0
    private var pausedForFocus = false

    private val attrs: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private val prepareTimeout = Runnable { failover() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        appCtx = applicationContext
        session = runCatching {
            MediaSession(this, "AthanQuranRadio").apply {
                setCallback(object : MediaSession.Callback() {
                    override fun onStop() = shutdown()
                    override fun onPause() = shutdown() // live radio: pause = stop
                    override fun onPlay() { if (stationId != null && player == null) { urlIndex = 0; retries = 0; open() } }
                })
                isActive = true
            }
        }.getOrNull()
    }

    private fun updateSession() {
        val ms = session ?: return
        runCatching {
            ms.setMetadata(
                MediaMetadata.Builder()
                    .putString(MediaMetadata.METADATA_KEY_TITLE, stationName)
                    .putString(MediaMetadata.METADATA_KEY_ARTIST, "Quran Radio · Live")
                    .putString(MediaMetadata.METADATA_KEY_ALBUM, com.kulmis.athan.athan.L10n.s(this, com.kulmis.athan.athan.R.string.n_ch_radio))
                    .putLong(MediaMetadata.METADATA_KEY_DURATION, -1L)
                    .build()
            )
            val ps = when (state) {
                STATE_PLAYING -> PlaybackState.STATE_PLAYING
                STATE_BUFFERING -> PlaybackState.STATE_BUFFERING
                STATE_PAUSED_ATHAN -> PlaybackState.STATE_PAUSED
                else -> PlaybackState.STATE_STOPPED
            }
            ms.setPlaybackState(
                PlaybackState.Builder()
                    .setActions(PlaybackState.ACTION_STOP or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE)
                    .setState(ps, PlaybackState.PLAYBACK_POSITION_UNKNOWN, 1f)
                    .build()
            )
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> { shutdown(); return START_NOT_STICKY }
            ACTION_PLAY -> {
                val id = intent.getStringExtra(EXTRA_ID) ?: return START_NOT_STICKY
                stationId = id
                stationName = intent.getStringExtra(EXTRA_NAME) ?: "Quran Radio"
                urls = intent.getStringArrayListExtra(EXTRA_URLS)?.toList().orEmpty()
                com.kulmis.athan.athan.widget.RadioWidget.rememberLast(this, id)
                goForeground()
                urlIndex = 0
                retries = 0
                pausedForAthan = false
                open()
            }
        }
        return START_NOT_STICKY
    }

    /**
     * Which notification the radio lives in:
     *  - Sticky next-prayer notification on: merged into it (one notification,
     *    "▶ Now playing: …" line + "Stop radio"). Both services share its id.
     *  - Off: its own media-player notification.
     */
    private var notifId = 0

    private fun goForeground() {
        updateSession()
        val merged = KeepAliveService.running
        val id = if (merged) Notifier.ID_KEEPALIVE else Notifier.ID_RADIO
        val n = if (merged) KeepAliveService.build(this) else Notifier.radio(this, stationName, state, session?.sessionToken)
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(id, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(id, n)
        }
        if (notifId == Notifier.ID_RADIO && id != Notifier.ID_RADIO) {
            runCatching { getSystemService(android.app.NotificationManager::class.java)?.cancel(Notifier.ID_RADIO) }
        }
        notifId = id
    }

    private fun refreshNotification() {
        if (notifId == Notifier.ID_KEEPALIVE) { KeepAliveService.refresh(this); return }
        if (notifId != Notifier.ID_RADIO) return
        runCatching {
            getSystemService(android.app.NotificationManager::class.java)
                ?.notify(Notifier.ID_RADIO, Notifier.radio(this, stationName, state, session?.sessionToken))
        }
    }

    /** Leave the foreground. A shared next-prayer notification stays, minus the radio line. */
    private fun leaveForeground() {
        if (notifId == Notifier.ID_KEEPALIVE) {
            stopForeground(STOP_FOREGROUND_DETACH)
            KeepAliveService.refresh(this)
        } else {
            stopForeground(STOP_FOREGROUND_REMOVE)
        }
        notifId = 0
    }

    private fun open() {
        releasePlayer(keepFocus = true)
        val url = urls.getOrNull(urlIndex) ?: run { setState(STATE_ERROR); return }
        setState(STATE_BUFFERING)
        val mp = MediaPlayer()
        player = mp
        try {
            mp.setAudioAttributes(attrs)
            mp.setDataSource(url)
            mp.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            mp.setOnPreparedListener {
                handler.removeCallbacks(prepareTimeout)
                if (player !== it) return@setOnPreparedListener
                if (!requestFocus()) { shutdown(); return@setOnPreparedListener }
                retries = 0
                it.start()
                setState(STATE_PLAYING)
            }
            mp.setOnErrorListener { p, _, _ -> if (player === p) failover(); true }
            // A live stream never "completes"; if it does, the server dropped us.
            mp.setOnCompletionListener { p -> if (player === p) failover() }
            mp.setOnInfoListener { _, what, _ ->
                when (what) {
                    MediaPlayer.MEDIA_INFO_BUFFERING_START -> setState(STATE_BUFFERING)
                    MediaPlayer.MEDIA_INFO_BUFFERING_END -> setState(STATE_PLAYING)
                }
                false
            }
            acquireWifi()
            handler.postDelayed(prepareTimeout, 12_000L)
            mp.prepareAsync()
        } catch (e: Exception) {
            failover()
        }
    }

    /** Next host; after both hosts fail, back off and start over (3 times). */
    private fun failover() {
        handler.removeCallbacks(prepareTimeout)
        releasePlayer(keepFocus = true)
        urlIndex++
        if (urlIndex < urls.size) { open(); return }
        if (retries < 3) {
            retries++
            urlIndex = 0
            setState(STATE_BUFFERING)
            handler.postDelayed({ if (stationId != null) open() }, 2_000L shl (retries - 1))
            return
        }
        setState(STATE_ERROR)
        abandonFocus()
        releaseWifi()
        leaveForeground()
        // Keep stationId so the card can show "Couldn't connect · tap to retry".
        stopSelf()
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                if (pausedForAthan) return@OnAudioFocusChangeListener
                // Live radio can't truly pause; mute briefly instead (call, navigation).
                pausedForFocus = true
                runCatching { player?.setVolume(0f, 0f) }
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (pausedForFocus) {
                    pausedForFocus = false
                    runCatching { player?.setVolume(1f, 1f) }
                }
            }
            AudioManager.AUDIOFOCUS_LOSS -> {
                // The Athan takes focus too; that case is handled by pauseForAthan().
                if (!pausedForAthan) shutdown()
            }
        }
    }

    private fun requestFocus(): Boolean {
        val am = getSystemService(AudioManager::class.java) ?: return true
        return if (Build.VERSION.SDK_INT >= 26) {
            val req = focus ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(focusListener, handler)
                .build().also { focus = it }
            am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(focusListener, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN) ==
                AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    private fun abandonFocus() {
        val am = getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= 26) focus?.let { am.abandonAudioFocusRequest(it) }
        else @Suppress("DEPRECATION") am.abandonAudioFocus(focusListener)
        focus = null
    }

    @Suppress("DEPRECATION")
    private fun acquireWifi() {
        if (wifiLock?.isHeld == true) return
        val wm = applicationContext.getSystemService(WifiManager::class.java) ?: return
        val mode = if (Build.VERSION.SDK_INT >= 29) WifiManager.WIFI_MODE_FULL_HIGH_PERF else WifiManager.WIFI_MODE_FULL
        wifiLock = runCatching { wm.createWifiLock(mode, "athan:radio").apply { setReferenceCounted(false); acquire() } }.getOrNull()
    }

    private fun releaseWifi() {
        runCatching { wifiLock?.let { if (it.isHeld) it.release() } }
        wifiLock = null
    }

    private fun releasePlayer(keepFocus: Boolean = false) {
        player?.let { runCatching { it.stop() }; runCatching { it.release() } }
        player = null
        if (!keepFocus) abandonFocus()
    }

    /** Called by AthanService just before the Athan plays. */
    private fun athanStarted() {
        if (player == null && state != STATE_BUFFERING) return
        pausedForAthan = true
        handler.removeCallbacksAndMessages(null)
        releasePlayer()
        setState(STATE_PAUSED_ATHAN)
    }

    /** Called by AthanService when the Athan ends: pick the stream back up. */
    private fun athanEnded() {
        if (!pausedForAthan) return
        pausedForAthan = false
        urlIndex = 0
        retries = 0
        // Short gap so the Athan's last word isn't cut by the stream starting.
        handler.postDelayed({ open() }, 1_500L)
    }

    private fun setState(s: String) {
        if (state == s) return
        state = s
        updateSession()
        refreshNotification()
        emit(s)
    }

    private fun shutdown() {
        handler.removeCallbacksAndMessages(null)
        releasePlayer()
        releaseWifi()
        pausedForAthan = false
        pausedForFocus = false
        stationId = null
        state = STATE_IDLE
        emit(STATE_IDLE)
        leaveForeground()
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        releasePlayer()
        releaseWifi()
        runCatching { session?.isActive = false; session?.release() }
        session = null
        if (instance === this) instance = null
        if (state != STATE_ERROR) { state = STATE_IDLE; stationId = null; emit(STATE_IDLE) }
        super.onDestroy()
    }

    companion object {
        const val STATE_IDLE = "idle"
        const val STATE_BUFFERING = "buffering"
        const val STATE_PLAYING = "playing"
        const val STATE_PAUSED_ATHAN = "athan"
        const val STATE_ERROR = "error"

        const val ACTION_PLAY = "com.kulmis.athan.athan.RADIO_PLAY"
        const val ACTION_STOP = "com.kulmis.athan.athan.RADIO_STOP"
        private const val EXTRA_ID = "id"
        private const val EXTRA_NAME = "name"
        private const val EXTRA_URLS = "urls"

        @Volatile var state: String = STATE_IDLE
            private set
        @Volatile var stationId: String? = null
            private set
        @Volatile var stationName: String = "Quran Radio"
            private set

        /** Language changed: show the station in the new language and repost the notification. */
        fun relabel(ctx: Context, name: String) {
            if (!isActive) return
            stationName = name
            rehome(ctx)
        }
        @Volatile private var pausedForAthan = false

        /** Connecting, playing or paused for the Athan. */
        val isActive: Boolean
            get() = state == STATE_BUFFERING || state == STATE_PLAYING || state == STATE_PAUSED_ATHAN

        /** The sticky notification was turned on or off: move the radio into it or out of it. */
        fun rehome(ctx: Context) {
            main.post { instance?.let { if (isActive) runCatching { it.goForeground() } } }
        }

        private var instance: RadioService? = null
        private val main = Handler(Looper.getMainLooper())
        /** For refreshing the home-screen radio widget on every state change. */
        @Volatile private var appCtx: Context? = null

        /** Flutter listener (set by MainActivity). */
        @Volatile var listener: ((String, String?) -> Unit)? = null

        private fun emit(s: String) {
            val id = stationId
            main.post {
                listener?.invoke(s, id)
                appCtx?.let { runCatching { com.kulmis.athan.athan.widget.RadioWidget.update(it) } }
            }
        }

        /** Intent that starts [id] (used by the app and by the home-screen widget). */
        fun playIntent(ctx: Context, id: String, name: String, urls: List<String>): Intent =
            Intent(ctx, RadioService::class.java)
                .setAction(ACTION_PLAY)
                .putExtra(EXTRA_ID, id)
                .putExtra(EXTRA_NAME, name)
                .putStringArrayListExtra(EXTRA_URLS, ArrayList(urls))

        fun play(ctx: Context, id: String, name: String, urls: List<String>): Boolean {
            PreviewPlayer.stop()
            appCtx = ctx.applicationContext
            val i = playIntent(ctx, id, name, urls)
            return try {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
                true
            } catch (e: Exception) {
                false
            }
        }

        fun stop(ctx: Context) {
            appCtx = ctx.applicationContext
            if (instance == null) {
                // Not running (e.g. after an error): just clear the state.
                stationId = null
                state = STATE_IDLE
                emit(STATE_IDLE)
                return
            }
            runCatching { ctx.startService(Intent(ctx, RadioService::class.java).setAction(ACTION_STOP)) }
        }

        /** AthanService hooks (same process, main thread). */
        fun onAthanStart() { main.post { instance?.athanStarted() } }
        fun onAthanEnd() { main.post { instance?.athanEnded() } }

        /** Stops radio before an in-app Athan preview, so two sounds never overlap. */
        fun stopForPreview(ctx: Context) {
            if (instance != null && state != STATE_IDLE) stop(ctx)
        }
    }
}
