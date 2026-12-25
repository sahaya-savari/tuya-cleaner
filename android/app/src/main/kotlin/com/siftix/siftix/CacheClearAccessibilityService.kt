package com.siftix.siftix

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * STRICTLY OPT-IN AccessibilityService helper for tapping "Clear cache" inside
 * Android's App Info -> Storage screen on non-root devices.
 *
 * Safety rules:
 *  - Inactive unless explicitly armed by a user-initiated action (auto-expires after 10s).
 *  - ONLY taps "Storage"/"Storage & cache" or "Clear cache" — NEVER taps "Clear storage",
 *    "Clear data", "Force stop", or "Uninstall".
 *  - Never collects, stores, or transmits screen text.
 */
class CacheClearAccessibilityService : AccessibilityService() {

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (!isArmed()) return
        val pkg = event?.packageName?.toString() ?: return
        if (!pkg.contains("settings", ignoreCase = true) && pkg != "com.miui.securitycenter") {
            return
        }
        val root = rootInActiveWindow ?: return
        try {
            // Priority 1: Direct AOSP "Clear cache" view ID.
            val byId = root.findAccessibilityNodeInfosByViewId("com.android.settings:id/clear_cache_button")
            for (node in byId) {
                if (node.isEnabled && clickOrParent(node)) {
                    disarm()
                    return
                }
            }

            // Priority 2: Exact "Clear cache" text (strictly excludes "Clear storage" / "Clear data").
            if (clickExactLabel(root, setOf("clear cache"))) {
                disarm()
                return
            }

            // Step 1 on App Info screen: open "Storage" or "Storage & cache".
            if (!openedStoragePage) {
                if (clickExactLabel(root, setOf("storage & cache", "storage and cache", "storage"))) {
                    openedStoragePage = true
                }
            }
        } catch (_: Throwable) {
            // Fail silently without interfering with user navigation
        }
    }

    override fun onInterrupt() {
        disarm()
    }

    private fun clickExactLabel(node: AccessibilityNodeInfo, labels: Set<String>): Boolean {
        val text = node.text?.toString()?.trim()?.lowercase().orEmpty()
        val desc = node.contentDescription?.toString()?.trim()?.lowercase().orEmpty()
        if ((text in labels || desc in labels) && node.isEnabled) {
            if (clickOrParent(node)) return true
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            if (clickExactLabel(child, labels)) return true
        }
        return false
    }

    private fun clickOrParent(node: AccessibilityNodeInfo): Boolean {
        var cur: AccessibilityNodeInfo? = node
        var hops = 0
        while (cur != null && hops < 4) {
            if (cur.isClickable && cur.isEnabled) {
                return cur.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
            cur = cur.parent
            hops++
        }
        return false
    }

    companion object {
        @Volatile
        private var armedUntilMs: Long = 0L

        @Volatile
        private var openedStoragePage: Boolean = false

        fun isArmed(): Boolean = System.currentTimeMillis() < armedUntilMs

        fun disarm() {
            armedUntilMs = 0L
            openedStoragePage = false
        }

        fun isServiceEnabled(context: Context): Boolean {
            val enabled = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val target = "${context.packageName}/${CacheClearAccessibilityService::class.java.name}"
            return enabled.contains(target, ignoreCase = true)
        }

        fun armAndOpenAppInfo(context: Context, packageName: String): Boolean {
            if (!PathSafety.isLikelyPackageName(packageName)) return false
            val serviceOn = isServiceEnabled(context)
            if (serviceOn) {
                armedUntilMs = System.currentTimeMillis() + 10_000L
                openedStoragePage = false
            }
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            return serviceOn
        }
    }
}
