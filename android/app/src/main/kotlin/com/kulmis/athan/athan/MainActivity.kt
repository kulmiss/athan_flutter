package com.kulmis.athan.athan

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import com.kulmis.athan.athan.alarm.AlarmScheduler
import com.kulmis.athan.athan.alarm.AthanService
import com.kulmis.athan.athan.alarm.Diagnostics
import com.kulmis.athan.athan.alarm.PreviewPlayer
import com.kulmis.athan.athan.alarm.RadioService
import com.kulmis.athan.athan.alarm.KeepAliveService
import com.kulmis.athan.athan.alarm.Notifier
import com.kulmis.athan.athan.alarm.SilentController
import com.kulmis.athan.athan.alarm.Sounds
import com.kulmis.athan.athan.engine.Store
import com.kulmis.athan.athan.sensors.HeadingStreamHandler
import com.kulmis.athan.athan.widget.WidgetUpdater
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingPermission: MethodChannel.Result? = null

    override fun onStop() {
        super.onStop()
        PreviewPlayer.stop() // previews never keep playing in the background
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, "waqt/heading").setStreamHandler(HeadingStreamHandler(applicationContext))
        EventChannel(messenger, "waqt/player").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                AthanService.stateListener = { playing, sound ->
                    events?.success(mapOf("playing" to playing, "sound" to sound))
                }
                // Initial state, so a screen opened mid-Athan shows it playing.
                val now = AthanService.current ?: PreviewPlayer.current
                events?.success(mapOf("playing" to (now != null), "sound" to now))
            }
            override fun onCancel(arguments: Any?) {
                AthanService.stateListener = null
            }
        })

        EventChannel(messenger, "waqt/radio").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                RadioService.listener = { state, id -> events?.success(mapOf("state" to state, "id" to id)) }
                events?.success(mapOf("state" to RadioService.state, "id" to RadioService.stationId))
            }
            override fun onCancel(arguments: Any?) {
                RadioService.listener = null
            }
        })

        MethodChannel(messenger, "waqt/native").setMethodCallHandler { call, result ->
            val ctx = applicationContext
            when (call.method) {
                "syncConfig" -> {
                    Store.saveConfig(ctx, call.arguments as String)
                    // Channel names, notifications, the foreground service and
                    // widgets below all re-read the (possibly new) language.
                    Notifier.ensureChannels(ctx)
                    if (RadioService.isActive) RadioService.relabel(ctx, com.kulmis.athan.athan.widget.RadioWidget.stationName(
                        ctx, com.kulmis.athan.athan.alarm.RadioStations.byId(RadioService.stationId)))
                    AlarmScheduler.rescheduleAll(ctx)
                    WidgetUpdater.updateAll(ctx)
                    if (KeepAliveService.enabled(ctx)) KeepAliveService.start(ctx) else KeepAliveService.stop(ctx)
                    result.success(true)
                }
                "status" -> result.success(status())
                "deviceClass" -> {
                    val am = getSystemService(android.app.ActivityManager::class.java)
                    val mi = android.app.ActivityManager.MemoryInfo()
                    am?.getMemoryInfo(mi)
                    result.success(mapOf(
                        "lowRam" to (am?.isLowRamDevice == true),
                        "totalMemMb" to (mi.totalMem / (1024 * 1024)).toInt(),
                        "cores" to Runtime.getRuntime().availableProcessors(),
                        "sdk" to Build.VERSION.SDK_INT,
                    ))
                }
                "requestNotifications" -> requestNotifications(result)
                "openExactAlarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= 31) {
                        open(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                    }
                    result.success(null)
                }
                "requestBatteryExemption" -> {
                    requestBatteryExemption()
                    result.success(null)
                }
                "openAutostart" -> result.success(OemSettings.openAutostart(this))
                "scheduleTest" -> {
                    val secs = call.argument<Int>("seconds") ?: 10
                    result.success(AlarmScheduler.scheduleTest(ctx, secs))
                }
                "shareText" -> {
                    // Android's own share sheet; no extra package needed.
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    val chooser = Intent.createChooser(send, "Share").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    result.success(open(chooser))
                }
                "shareImage" -> {
                    // A daily card as a PNG, through our own read-only provider.
                    val png = call.argument<ByteArray>("png")
                    if (png == null || png.isEmpty() || png.size > 8_000_000) { result.success(false); return@setMethodCallHandler }
                    val uri = ShareProvider.write(ctx, "salaad_card.png", png)
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("image/png")
                        .putExtra(Intent.EXTRA_STREAM, uri)
                        .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    send.clipData = android.content.ClipData.newRawUri("", uri)
                    val chooser = Intent.createChooser(send, null)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    result.success(open(chooser))
                }
                "openUrl" -> {
                    result.success(open(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)))
                }
                "openAppSettings" -> {
                    open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "openDndAccess" -> {
                    open(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                    result.success(null)
                }
                "openNotificationSettings" -> {
                    val i = if (Build.VERSION.SDK_INT >= 26) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    }
                    open(i)
                    result.success(null)
                }
                "listSounds" -> result.success(Sounds.list(ctx))
                "previewSound" -> {
                    // Previews play in-app with no notification (see PreviewPlayer).
                    val ok = PreviewPlayer.play(ctx, call.argument<String>("sound") ?: "default", call.argument<Int>("prayer") ?: 2)
                    result.success(ok)
                }
                "stopSound" -> {
                    // Stops previews only; a real Athan has its own Stop button and volume keys.
                    PreviewPlayer.stop()
                    result.success(null)
                }
                "radioPlay" -> {
                    val urls = call.argument<List<String>>("urls") ?: emptyList()
                    result.success(RadioService.play(
                        ctx, call.argument<String>("id") ?: "", call.argument<String>("name") ?: "Quran Radio", urls,
                    ))
                }
                "radioStop" -> {
                    RadioService.stop(ctx)
                    result.success(null)
                }
                "firstFrame" -> result.success(Diagnostics.recordFirstFrame(ctx))
                "diagnostics" -> result.success(Diagnostics.snapshot(ctx))
                "clearDiagnostics" -> {
                    Diagnostics.clear(ctx)
                    result.success(null)
                }
                "consumeLocationUpdate" -> {
                    val prefs = Store.prefs(ctx)
                    val v = prefs.getString(Store.KEY_LOCATION_UPDATE, null)
                    if (v != null) prefs.edit().remove(Store.KEY_LOCATION_UPDATE).apply()
                    result.success(v)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun status(): Map<String, Any> {
        val pm = getSystemService(PowerManager::class.java)
        val notifications = if (Build.VERSION.SDK_INT >= 33) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else true
        return mapOf(
            "notifications" to notifications,
            "exactAlarm" to AlarmScheduler.canScheduleExact(this),
            "batteryUnrestricted" to (pm?.isIgnoringBatteryOptimizations(packageName) == true),
            "dndAccess" to SilentController.hasPolicyAccess(this),
            "aggressiveOem" to OemSettings.isAggressive(),
            "manufacturer" to Build.MANUFACTURER,
            "helpUrl" to OemSettings.helpUrl(),
            "sdk" to Build.VERSION.SDK_INT,
        )
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFICATIONS) {
            pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            pendingPermission = null
        }
    }

    /**
     * Opens Android's battery-optimisation list, where the user picks Salaad and
     * chooses "Don't optimise". Google Play only lets a few app types show the
     * one-tap system dialog (REQUEST_IGNORE_BATTERY_OPTIMIZATIONS), so we don't.
     * Falls back to the app's own settings page if the list isn't available.
     */
    private fun requestBatteryExemption() {
        val ok = open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        if (!ok) open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: Exception) {
        false
    }

    companion object {
        private const val REQ_NOTIFICATIONS = 4101
    }
}
