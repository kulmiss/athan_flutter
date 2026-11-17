package com.kulmis.athan.athan

import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings

/**
 * Deep links into OEM "autostart" / "protected apps" / "background activity"
 * screens. Aggressive battery managers (Xiaomi, Huawei, Oppo, Vivo, Samsung,
 * Tecno/Infinix...) block alarms and boot receivers until the user allows it.
 *
 * openAutostart() ALWAYS opens something: the vendor screen when one exists
 * on this ROM, otherwise this app's system settings page (where "Battery" /
 * "Autostart" toggles live on most skins). The Flutter side shows
 * brand-specific steps so the user knows exactly what to switch on.
 */
object OemSettings {
    private class Target(val pkg: String, val cls: String? = null, val action: String? = null)

    private val vendorTargets: Map<String, List<Target>> = mapOf(
        "xiaomi" to listOf(
            Target("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            Target("com.miui.securitycenter", action = "miui.intent.action.OP_AUTO_START"),
            Target("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity"),
        ),
        "huawei" to listOf(
            Target("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            Target("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            Target("com.huawei.systemmanager", "com.huawei.systemmanager.appcontrol.activity.StartupAppControlActivity"),
        ),
        "honor" to listOf(
            Target("com.hihonor.systemmanager", "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            Target("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
        ),
        "oppo" to listOf(
            Target("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            Target("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            Target("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
        ),
        "vivo" to listOf(
            Target("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            Target("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            Target("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"),
        ),
        "oneplus" to listOf(
            Target("com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"),
        ),
        "samsung" to listOf(
            Target("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
            Target("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
            Target("com.samsung.android.sm", "com.samsung.android.sm.ui.battery.BatteryActivity"),
        ),
        "asus" to listOf(
            Target("com.asus.mobilemanager", "com.asus.mobilemanager.autostart.AutoStartActivity"),
            Target("com.asus.mobilemanager", "com.asus.mobilemanager.MainActivity"),
        ),
        "letv" to listOf(Target("com.letv.android.letvsafe", "com.letv.android.letvsafe.AutobootManageActivity")),
        "meizu" to listOf(Target("com.meizu.safe", "com.meizu.safe.permission.SmartBGActivity")),
        "transsion" to listOf(
            Target("com.transsion.phonemaster", "com.cyin.himgr.autostart.AutoStartActivity"),
            Target("com.transsion.phonemaster", "com.itel.autobootmanager.activity.AutoBootMgrActivity"),
        ),
    )

    private val aliases = mapOf(
        "redmi" to "xiaomi", "poco" to "xiaomi", "realme" to "oppo", "iqoo" to "vivo",
        "tecno" to "transsion", "infinix" to "transsion", "itel" to "transsion",
    )

    val manufacturer: String get() = Build.MANUFACTURER.lowercase()

    private fun vendorKey(): String? {
        val m = manufacturer
        for ((alias, key) in aliases) if (m.contains(alias)) return key
        return vendorTargets.keys.firstOrNull { m.contains(it) }
    }

    fun isAggressive(): Boolean = vendorKey() != null

    /** dontkillmyapp.com page with illustrated, up-to-date steps for this brand. */
    fun helpUrl(): String {
        val m = manufacturer
        val slug = when {
            m.contains("xiaomi") || m.contains("redmi") || m.contains("poco") -> "xiaomi"
            m.contains("huawei") || m.contains("honor") -> "huawei"
            m.contains("samsung") -> "samsung"
            m.contains("oneplus") -> "oneplus"
            m.contains("realme") -> "realme"
            m.contains("oppo") -> "oppo"
            m.contains("vivo") || m.contains("iqoo") -> "vivo"
            m.contains("meizu") -> "meizu"
            m.contains("asus") -> "asus"
            m.contains("nokia") || m.contains("hmd") -> "nokia"
            m.contains("sony") -> "sony"
            m.contains("motorola") || m.contains("lenovo") -> "motorola"
            m.contains("tecno") || m.contains("infinix") || m.contains("itel") -> "tecno"
            m.contains("google") -> "google"
            else -> ""
        }
        return if (slug.isEmpty()) "https://dontkillmyapp.com/" else "https://dontkillmyapp.com/$slug"
    }

    /** @return "vendor" if an OEM screen opened, "app" for app settings, "none" on failure. */
    fun openAutostart(ctx: Context): String {
        val key = vendorKey()
        // This brand's screens first, then other brands' (ROMs get rebadged).
        val ordered = mutableListOf<Target>()
        key?.let { ordered.addAll(vendorTargets[it].orEmpty()) }
        for ((k, list) in vendorTargets) if (k != key) ordered.addAll(list)

        for (t in ordered) {
            val intent = Intent().addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (t.action != null) {
                intent.action = t.action
                intent.setPackage(t.pkg)
            }
            if (t.cls != null) intent.component = ComponentName(t.pkg, t.cls)
            if (launch(ctx, intent)) return "vendor"
        }
        val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (launch(ctx, details)) return "app"
        return if (launch(ctx, Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))) "app" else "none"
    }

    private fun launch(ctx: Context, intent: Intent): Boolean = try {
        ctx.startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: SecurityException) {
        false // activity exists but isn't exported on this ROM
    } catch (e: Exception) {
        false
    }
}
