package com.kulmis.salaad

import android.provider.Settings
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

/** "Fix" for Unrestricted battery: the popup first, the app's own page as backup. */
class BatteryFixTest {
    @Test
    fun firstTapShowsTheAllowPopupForThisApp() {
        val first = BatteryFix.plan(popupDeclined = false).first()
        assertEquals(BatteryFix.POPUP, first.action)
        assertEquals(true, first.withPackage)
    }

    @Test
    fun afterTheUserSaysNoItOpensTheAppsOwnBatteryPage() {
        val plan = BatteryFix.plan(popupDeclined = true)
        assertFalse(plan.any { it.action == BatteryFix.POPUP })
        assertEquals(BatteryFix.APP_BATTERY_PAGE, plan.first().action)
        assertEquals(true, plan.first().withPackage)
    }

    @Test
    fun theUnfilteredListIsOnlyTheLastResort() {
        for (declined in listOf(false, true)) {
            val plan = BatteryFix.plan(declined)
            assertEquals(BatteryFix.LIST, plan.last().action)
            assertEquals(false, plan.last().withPackage) // the list takes no package
            assertEquals(1, plan.count { it.action == BatteryFix.LIST })
        }
    }

    @Test
    fun backupNeverRepeatsThePopup() {
        assertEquals(
            listOf(BatteryFix.APP_BATTERY_PAGE, BatteryFix.APP_BATTERY_PAGE_NEW, BatteryFix.APP_INFO, BatteryFix.LIST),
            BatteryFix.backup().map { it.action },
        )
    }

    @Test
    fun actionNamesMatchAndroid() {
        // The public ones must be exactly the SDK's constants.
        assertEquals(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, BatteryFix.POPUP)
        assertEquals(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, BatteryFix.APP_INFO)
        assertEquals(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS, BatteryFix.LIST)
    }
}
