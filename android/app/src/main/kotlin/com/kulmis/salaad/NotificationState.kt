package com.kulmis.salaad

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

/** Whether Salaad's notifications can actually appear. */
object NotificationState {
    /**
     * Pure rule (tested): the app's notifications are switched on in the phone
     * settings and, on Android 13+, the permission is granted.
     */
    fun on(sdk: Int, permissionGranted: Boolean, appEnabled: Boolean): Boolean =
        appEnabled && (sdk < 33 || permissionGranted)

    fun permissionGranted(ctx: Context): Boolean = Build.VERSION.SDK_INT < 33 ||
        ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    fun on(ctx: Context): Boolean = on(
        Build.VERSION.SDK_INT,
        permissionGranted(ctx),
        ctx.getSystemService(NotificationManager::class.java)?.areNotificationsEnabled() ?: true,
    )
}
