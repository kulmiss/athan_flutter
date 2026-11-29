package com.kulmis.salaad

/**
 * What "Fix" opens for "Unrestricted battery", in order. The first screen that
 * opens wins.
 *
 * 1. Android's one-tap popup ("Let Salaad always run in the background?" → Allow).
 *    Needs REQUEST_IGNORE_BATTERY_OPTIMIZATIONS. Skipped once the user has said
 *    no to it, so the next tap goes straight to the backup.
 * 2. Backup: Salaad's own battery page (Unrestricted / Optimised / Restricted),
 *    so the user never has to search a list. Two names are tried because phone
 *    makers use different ones; neither is in the public SDK, so both may be
 *    missing.
 * 3. Salaad's App info page (Battery is one tap from there).
 * 4. Android's battery-optimisation list.
 *
 * Kept free of Android classes so it can be unit tested.
 */
object BatteryFix {
    const val POPUP = "android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"
    const val APP_BATTERY_PAGE = "android.settings.VIEW_ADVANCED_POWER_USAGE_DETAIL"
    const val APP_BATTERY_PAGE_NEW = "android.settings.APP_BATTERY_SETTINGS"
    const val APP_INFO = "android.settings.APPLICATION_DETAILS_SETTINGS"
    const val LIST = "android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS"

    /** One screen to try; [withPackage] adds "package:<this app>" as the data. */
    data class Step(val action: String, val withPackage: Boolean)

    fun plan(popupDeclined: Boolean): List<Step> = buildList {
        if (!popupDeclined) add(Step(POPUP, true))
        add(Step(APP_BATTERY_PAGE, true))
        add(Step(APP_BATTERY_PAGE_NEW, true))
        add(Step(APP_INFO, true))
        add(Step(LIST, false))
    }

    /** Backup only: what to open after the popup was declined or did nothing. */
    fun backup(): List<Step> = plan(popupDeclined = true)
}
