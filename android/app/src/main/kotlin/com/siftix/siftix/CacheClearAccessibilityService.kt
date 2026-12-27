package com.siftix.siftix

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.core.net.toUri
import java.util.ArrayDeque

/**
 * STRICTLY OPT-IN AccessibilityService helper for tapping "Clear cache" inside
 * Android's App Info -> Storage screen on non-root devices.
 *
 * Safety rules:
 *  - Inactive unless explicitly armed by a user-initiated action (auto-expires after 12s per app).
 *  - Multi-language labels ONLY for Storage & Clear cache — NEVER taps Clear storage/data/Uninstall.
 *  - Supports single-app and user-initiated batch cache queue chaining.
 *  - Never collects, stores, or transmits screen text.
 */
class CacheClearAccessibilityService : AccessibilityService() {

    private val handler = Handler(Looper.getMainLooper())

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (!isArmed()) return
        val pkg = event?.packageName?.toString() ?: return
        if (!pkg.contains("settings", ignoreCase = true) && pkg != "com.miui.securitycenter") {
            return
        }
        val root = rootInActiveWindow ?: return
        try {
            // Priority 1: AOSP clear_cache_button view ID.
            val byId = root.findAccessibilityNodeInfosByViewId("com.android.settings:id/clear_cache_button")
            for (node in byId) {
                if (node.isEnabled && clickOrParent(node)) {
                    onCacheClearedForCurrent()
                    return
                }
            }

            // Priority 2: Localized exact "Clear cache" button text.
            if (clickExactLabel(root, CLEAR_CACHE_LABELS)) {
                onCacheClearedForCurrent()
                return
            }

            // Step 1 on App Info screen: tap localized "Storage" / "Storage & cache".
            if (!openedStoragePage && clickExactLabel(root, STORAGE_LABELS)) {
                openedStoragePage = true
            }
        } catch (_: Throwable) {
            // Fail silently without interfering with user navigation
        }
    }

    private fun onCacheClearedForCurrent() {
        val nextPkg = synchronized(batchQueue) { batchQueue.pollFirst() }
        if (nextPkg != null) {
            openedStoragePage = false
            armedUntilMs = System.currentTimeMillis() + 12_000L
            handler.postDelayed({
                openAppInfo(applicationContext, nextPkg)
            }, 600L)
        } else {
            disarm()
        }
    }

    override fun onInterrupt() {
        disarm()
    }

    private fun clickExactLabel(node: AccessibilityNodeInfo, labels: Set<String>, depth: Int = 0): Boolean {
        if (depth > 14) return false
        val text = node.text?.toString()?.trim()?.lowercase().orEmpty()
        val desc = node.contentDescription?.toString()?.trim()?.lowercase().orEmpty()
        if ((text in labels || desc in labels) && node.isEnabled) {
            if (clickOrParent(node)) return true
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            if (clickExactLabel(child, labels, depth + 1)) return true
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
        // Multi-language labels strictly scoped to cache clearing (never storage/data/uninstall).
        private val CLEAR_CACHE_LABELS: Set<String> = setOf(
            "clear cache",            // English
            "कैश साफ़ करें",          // Hindi
            "कैश साफ करें",           // Hindi variant
            "தற்காலிக நினைவகத்தை அழி", // Tamil
            "borrar caché",           // Spanish
            "cache leeren",           // German
            "vider le cache",         // French
            "limpar cache",           // Portuguese
            "svuota cache",           // Italian
            "清除缓存",                // Simplified Chinese
            "清除快取",                // Traditional Chinese
            "キャッシュを削除",         // Japanese
            "캐시 삭제",               // Korean
            "очистить кэш",           // Russian
            "مسح ذاكرة التخزين المؤقت", // Arabic
            "hapus cache"             // Indonesian
        )

        private val STORAGE_LABELS: Set<String> = setOf(
            "storage",
            "storage & cache",
            "storage and cache",
            "स्टोरेज",
            "स्टोरेज और कैश",
            "சேமிப்பகம்",
            "almacenamiento",
            "almacenamiento y caché",
            "speicher",
            "speicher und cache",
            "stockage",
            "stockage et cache",
            "armazenamento",
            "armazenamento e cache",
            "spazio di archiviazione",
            "存储空间",
            "儲存空間",
            "ストレージ",
            "저장공간",
            "хранилище",
            "التخزين",
            "penyimpanan"
        )

        private val batchQueue = ArrayDeque<String>()

        @Volatile
        private var armedUntilMs: Long = 0L

        @Volatile
        private var openedStoragePage: Boolean = false

        fun isArmed(): Boolean = System.currentTimeMillis() < armedUntilMs

        fun disarm() {
            armedUntilMs = 0L
            openedStoragePage = false
            synchronized(batchQueue) { batchQueue.clear() }
        }

        fun isServiceEnabled(context: Context): Boolean {
            val enabled = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val target = "${context.packageName}/${CacheClearAccessibilityService::class.java.name}"
            return enabled.contains(target, ignoreCase = true)
        }

        private fun openAppInfo(context: Context, packageName: String) {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                "package:$packageName".toUri()
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        }

        fun armAndOpenAppInfo(context: Context, packageName: String): Boolean {
            if (!PathSafety.isLikelyPackageName(packageName)) return false
            val serviceOn = isServiceEnabled(context)
            synchronized(batchQueue) { batchQueue.clear() }
            if (serviceOn) {
                armedUntilMs = System.currentTimeMillis() + 12_000L
                openedStoragePage = false
            }
            openAppInfo(context, packageName)
            return serviceOn
        }

        fun armBatch(context: Context, packages: List<String>): Boolean {
            val valid = packages.filter { PathSafety.isLikelyPackageName(it) }.distinct()
            if (valid.isEmpty()) return false
            val serviceOn = isServiceEnabled(context)
            if (!serviceOn) {
                openAppInfo(context, valid.first())
                return false
            }
            synchronized(batchQueue) {
                batchQueue.clear()
                for (i in 1 until valid.size) batchQueue.addLast(valid[i])
            }
            armedUntilMs = System.currentTimeMillis() + 12_000L
            openedStoragePage = false
            openAppInfo(context, valid.first())
            return true
        }
    }
}
