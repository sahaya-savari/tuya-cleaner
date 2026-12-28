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
import org.json.JSONArray

/**
 * STRICTLY OPT-IN AccessibilityService helper for tapping "Clear cache" inside
 * Android's App Info -> Storage screen on non-root devices.
 *
 * Safety rules:
 *  - Inactive unless explicitly armed by a user-initiated action; every arm expires automatically.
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
        if (!Companion.markCompletionPending(applicationContext)) return
        armedUntilMs = 0L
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

    override fun onServiceConnected() {
        super.onServiceConnected()
        if (Companion.restoreBatchState(applicationContext)) {
            Companion.showBatchNotification(
                applicationContext,
                "Paused after Android restarted the helper · retry or skip this app",
                includeActions = true
            )
        }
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
        private const val BATCH_PREFS = "tuya_guided_cache_batch"
        private const val KEY_PACKAGES = "packages"
        private const val KEY_INDEX = "index"
        private const val KEY_CLEARED = "cleared"
        private const val KEY_SKIPPED = "skipped"
        private const val KEY_ACTIVE = "active"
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

        private val batchState = GuidedCacheBatchState()
        @Volatile
        private var batchStateRestored = false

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
        private fun restoreBatchState(context: Context): Boolean {
            if (batchStateRestored) return false
            batchStateRestored = true
            val prefs = context.getSharedPreferences(BATCH_PREFS, Context.MODE_PRIVATE)
            if (!prefs.getBoolean(KEY_ACTIVE, false)) return false
            val rawPackages = prefs.getString(KEY_PACKAGES, null) ?: return false
            val packages = try {
                val array = JSONArray(rawPackages)
                List(array.length()) { index -> array.optString(index, "") }
                    .filter(PathSafety::isLikelyPackageName)
            } catch (_: Throwable) {
                emptyList()
            }
            if (packages.isEmpty()) return false
            val restored = batchState.restore(
                packages = packages,
                index = prefs.getInt(KEY_INDEX, 0),
                cleared = prefs.getInt(KEY_CLEARED, 0),
                skipped = prefs.getInt(KEY_SKIPPED, 0)
            )
            return restored.active
        }

        private fun persistBatchState(context: Context) {
            val snapshot = batchState.snapshot()
            context.getSharedPreferences(BATCH_PREFS, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_PACKAGES, JSONArray(snapshot.packages).toString())
                .putInt(KEY_INDEX, snapshot.index)
                .putInt(KEY_CLEARED, snapshot.cleared)
                .putInt(KEY_SKIPPED, snapshot.skipped)
                .putBoolean(KEY_ACTIVE, snapshot.active)
                .apply()
        }

        @Synchronized
        private fun markCompletionPending(context: Context): Boolean {
            restoreBatchState(context)
            return batchState.markCompletionPending()
        }

        @Synchronized
        private fun completeCurrent(context: Context) {
            restoreBatchState(context)
            if (!batchState.completeCurrent()) {
                disarm()
                return
            }
            persistBatchState(context)
            openNext(context)
        }

        @Synchronized
        fun skipCurrent(context: Context) {
            restoreBatchState(context)
            if (!batchState.skipCurrent()) return
            persistBatchState(context)
            disarm()
            openNext(context)
        }

        @Synchronized
        fun retryCurrent(context: Context) {
            restoreBatchState(context)
            val pkg = batchState.retryCurrent() ?: return
            try {
                armedUntilMs = System.currentTimeMillis() + 30_000L
                openedStoragePage = false
                openAppInfo(context, pkg)
                showBatchNotification(context, "Retrying cache clear", includeActions = true)
            } catch (_: Throwable) {
                disarm()
                showBatchNotification(
                    context,
                    "Could not reopen ${labelFor(context, pkg)} · use Retry or Skip",
                    includeActions = true
                )
            }
        }

        @Synchronized
        fun stopBatch(context: Context) {
            restoreBatchState(context)
            val snapshot = batchState.snapshot()
            if (!snapshot.active) return
            batchState.stop()
            persistBatchState(context)
            disarm()
            showBatchNotification(context, "Stopped · ${snapshot.cleared} cleared, ${snapshot.skipped} skipped", includeActions = false)
        }

        @Synchronized
        private fun openNext(context: Context) {
            restoreBatchState(context)
            val snapshot = batchState.snapshot()
            val pkg = snapshot.currentPackage
            if (!snapshot.active || pkg == null) {
                disarm()
                showBatchNotification(
                    context,
                    "Finished · ${snapshot.cleared} cleared, ${snapshot.skipped} skipped",
                    includeActions = false
                )
                return
            }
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
            restoreBatchState(context)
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
            val snapshot = batchState.snapshot()
            val active = snapshot.active
            val index = snapshot.index
            val total = snapshot.total
            val cleared = snapshot.cleared
            val skipped = snapshot.skipped
            val current = snapshot.currentPackage?.let { labelFor(context, it) }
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
            try {
                manager.notify(NOTIFICATION_ID, builder.build())
            } catch (_: SecurityException) {
                // Android 13+ notification access can be revoked while a batch is running.
            }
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
            restoreBatchState(context)
            val valid = packages.filter { PathSafety.isLikelyPackageName(it) }.distinct()
            if (valid.isEmpty()) return false
            val serviceOn = isServiceEnabled(context)
            if (!serviceOn) {
                runCatching { openAppInfo(context, valid.first()) }
                return false
            }
            batchState.start(valid)
            persistBatchState(context)
            openNext(context)
            return true
        }
    }
}
