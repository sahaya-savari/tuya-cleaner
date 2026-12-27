package com.siftix.siftix

import android.accessibilityservice.AccessibilityService
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.core.net.toUri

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
    private var nextAppRunnable: Runnable? = null

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (!isArmed()) return
        val pkg = event?.packageName?.toString() ?: return
        if (pkg !in SETTINGS_PACKAGE_ALLOWLIST && !pkg.endsWith(".settings")) {
            return
        }
        val root = rootInActiveWindow ?: return
        try {
            // Priority 1: AOSP clear_cache_button view ID.
            val byId = root.findAccessibilityNodeInfosByViewId("com.android.settings:id/clear_cache_button")
            for (node in byId) {
                try {
                    if (node.isEnabled && clickOrParent(node)) {
                        onCacheClearedForCurrent()
                        return
                    }
                } finally {
                    node.recycle()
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
        } finally {
            root.recycle()
        }
    }

    private fun onCacheClearedForCurrent() {
        armedUntilMs = 0L
        markCompletionPending()
        nextAppRunnable?.let(handler::removeCallbacks)
        val nextRunnable = Runnable {
            nextAppRunnable = null
            completeCurrent(applicationContext)
        }
        nextAppRunnable = nextRunnable
        handler.postDelayed(nextRunnable, 250L)
    }

    override fun onInterrupt() {
        Companion.stopBatch(applicationContext)
    }

    override fun onDestroy() {
        Companion.stopBatch(applicationContext)
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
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
            try {
                if (clickExactLabel(child, labels, depth + 1)) return true
            } finally {
                child.recycle()
            }
        }
        return false
    }

    private fun clickOrParent(node: AccessibilityNodeInfo): Boolean {
        var cur: AccessibilityNodeInfo? = AccessibilityNodeInfo.obtain(node)
        var hops = 0
        try {
            while (cur != null && hops < 4) {
                if (cur.isClickable && cur.isEnabled) {
                    return cur.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                }
                val parent = cur.parent
                cur.recycle()
                cur = parent
                hops++
            }
            return false
        } finally {
            cur?.recycle()
        }
        return false
    }

    companion object {
        private const val NOTIFICATION_CHANNEL = "guided_cache_batch"
        private const val NOTIFICATION_ID = 8412
        const val ACTION_SKIP = "com.siftix.siftix.cache.SKIP"
        const val ACTION_RETRY = "com.siftix.siftix.cache.RETRY"
        const val ACTION_STOP = "com.siftix.siftix.cache.STOP"
        private val SETTINGS_PACKAGE_ALLOWLIST = setOf(
            "com.android.settings",
            "com.google.android.settings",
            "com.coloros.settings",
            "com.oplus.settings",
            "com.miui.securitycenter"
        )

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

        private var batchPackages: List<String> = emptyList()
        private var batchIndex = 0
        private var batchCleared = 0
        private var batchSkipped = 0
        private var batchActive = false
        private var completionPending = false

        @Volatile
        private var armedUntilMs: Long = 0L

        @Volatile
        private var openedStoragePage: Boolean = false

        fun isArmed(): Boolean = System.currentTimeMillis() < armedUntilMs

        fun disarm() {
            armedUntilMs = 0L
            openedStoragePage = false
        }

        @Synchronized
        private fun currentPackage(): String? =
            if (batchActive) batchPackages.getOrNull(batchIndex) else null

        @Synchronized
        private fun markCompletionPending() {
            completionPending = true
        }

        @Synchronized
        private fun completeCurrent(context: Context) {
            completionPending = false
            if (!batchActive) {
                disarm()
                return
            }
            batchCleared++
            batchIndex++
            openNext(context)
        }

        @Synchronized
        fun skipCurrent(context: Context) {
            if (!batchActive || completionPending) return
            batchSkipped++
            batchIndex++
            openNext(context)
        }

        @Synchronized
        fun retryCurrent(context: Context) {
            if (completionPending) return
            val pkg = currentPackage() ?: return
            armedUntilMs = System.currentTimeMillis() + 30_000L
            openedStoragePage = false
            openAppInfo(context, pkg)
            showBatchNotification(context, "Retrying cache clear", includeActions = true)
        }

        @Synchronized
        fun stopBatch(context: Context) {
            if (!batchActive) return
            batchActive = false
            disarm()
            showBatchNotification(context, "Stopped · $batchCleared cleared, $batchSkipped skipped", includeActions = false)
        }

        @Synchronized
        private fun openNext(context: Context) {
            if (!batchActive || batchIndex >= batchPackages.size) {
                batchActive = false
                disarm()
                showBatchNotification(
                    context,
                    "Finished · $batchCleared cleared, $batchSkipped skipped",
                    includeActions = false
                )
                return
            }
            val pkg = batchPackages[batchIndex]
            armedUntilMs = System.currentTimeMillis() + 30_000L
            openedStoragePage = false
            showBatchNotification(context, "Opening ${labelFor(context, pkg)}", includeActions = true)
            try {
                openAppInfo(context, pkg)
            } catch (_: Throwable) {
                armedUntilMs = 0L
                showBatchNotification(context, "Could not open ${labelFor(context, pkg)} · use Retry or Skip", includeActions = true)
            }
        }

        private fun labelFor(context: Context, packageName: String): String = try {
            context.packageManager.getApplicationLabel(
                context.packageManager.getApplicationInfo(packageName, 0)
            ).toString()
        } catch (_: Throwable) {
            packageName
        }

        private fun actionIntent(context: Context, action: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, CacheBatchActionReceiver::class.java).setAction(action)
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun showBatchNotification(context: Context, status: String, includeActions: Boolean) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        NOTIFICATION_CHANNEL,
                        "Guided cache batch",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply {
                        description = "Progress and controls for a cache batch you started"
                    }
                )
            }
            val active = synchronized(this) { batchActive }
            val index = synchronized(this) { batchIndex }
            val total = synchronized(this) { batchPackages.size }
            val cleared = synchronized(this) { batchCleared }
            val skipped = synchronized(this) { batchSkipped }
            val current = synchronized(this) { currentPackage()?.let { labelFor(context, it) } }
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, NOTIFICATION_CHANNEL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            builder
                .setSmallIcon(R.drawable.ic_stat_tuya)
                .setContentTitle("Guided cache batch · ${if (active) minOf(index + 1, total) else minOf(index, total)}/$total")
                .setContentText(if (active) "$status · $cleared cleared · $skipped skipped" else status)
                .setStyle(Notification.BigTextStyle().bigText(if (active) "$status\n${current ?: ""}\n$cleared cleared · $skipped skipped" else status))
                .setOnlyAlertOnce(true)
                .setAutoCancel(!active)
            if (active && total > 0) builder.setProgress(total, (index + 1).coerceIn(0, total), false)
            if (includeActions && active) {
                builder.addAction(Notification.Action.Builder(null, "Retry", actionIntent(context, ACTION_RETRY, 1)).build())
                builder.addAction(Notification.Action.Builder(null, "Skip app", actionIntent(context, ACTION_SKIP, 2)).build())
                builder.addAction(Notification.Action.Builder(null, "Stop", actionIntent(context, ACTION_STOP, 3)).build())
            }
            manager.notify(NOTIFICATION_ID, builder.build())
        }

        fun isServiceEnabled(context: Context): Boolean {
            val enabled = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val target = ComponentName(
                context,
                CacheClearAccessibilityService::class.java
            )
            return enabled.split(':').any { raw ->
                ComponentName.unflattenFromString(raw.trim()) == target
            }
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
                runCatching { openAppInfo(context, valid.first()) }
                return false
            }
            batchPackages = valid
            batchIndex = 0
            batchCleared = 0
            batchSkipped = 0
            batchActive = true
            completionPending = false
            openNext(context)
            return true
        }
    }
}
