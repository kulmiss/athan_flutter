package com.kulmis.salaad

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Reliability "Notifications" item. It counted notifications as on whenever
 * the Android 13 permission was granted, and always on Android 12 and older,
 * even when the user had switched Salaad's notifications off in the phone
 * settings: the page showed green while prayer notifications were blocked,
 * and its Fix button did nothing.
 */
class NotificationStateTest {
    @Test fun switchedOffInPhoneSettingsIsOff() {
        assertFalse(NotificationState.on(sdk = 30, permissionGranted = true, appEnabled = false))
        assertFalse(NotificationState.on(sdk = 34, permissionGranted = true, appEnabled = false))
    }

    @Test fun android13NeedsThePermission() {
        assertFalse(NotificationState.on(sdk = 33, permissionGranted = false, appEnabled = true))
        assertTrue(NotificationState.on(sdk = 33, permissionGranted = true, appEnabled = true))
    }

    @Test fun olderAndroidHasNoPermissionToAsk() {
        assertTrue(NotificationState.on(sdk = 28, permissionGranted = false, appEnabled = true))
    }
}
