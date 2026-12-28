package com.siftix.siftix

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.edit
import org.json.JSONArray
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong

/**
 * Persisted Android JobScheduler background scan notifier.
 * Reads the user's real saved exclusions and custom rules from SharedPreferences.
 * Never silently deletes user files.
 */
class ScheduledSweepJobService : JobService() {

    private val executor = Executors.newSingleThreadExecutor()
    private val runGeneration = AtomicLong(0L)

    override fun onStartJob(params: JobParameters?): Boolean {
        val generation = runGeneration.incrementAndGet()
        executor.execute {
            val bridge = StorageBridge(applicationContext)
            try {
                val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val exclusions = loadSavedExclusions(prefs.getString(KEY_EXCLUSIONS, null))
                val customRules = loadSavedCustomRules(prefs.getString(KEY_CUSTOM_RULES, null))

                val matches = bridge.scanSystemJunkInternal(
                    exclusions = exclusions,
                    customRules = customRules,
                    shouldCancel = { runGeneration.get() != generation }
                )
                if (runGeneration.get() != generation) return@execute
                val totalBytes = matches.sumOf { (it["sizeBytes"] as? Long) ?: 0L }

                prefs.edit {
                    putLong(KEY_LAST_RUN_MS, System.currentTimeMillis())
                    putInt(KEY_LAST_COUNT, matches.size)
                    putLong(KEY_LAST_BYTES, totalBytes)
                }

                TuyaHomeWidgetProvider.updateAll(applicationContext)

                if (matches.isNotEmpty()) {
                    postSummaryNotification(matches.size, totalBytes)
                }
            } finally {
                bridge.dispose()
                if (runGeneration.get() == generation) jobFinished(params, false)
            }
        }
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        runGeneration.incrementAndGet()
        return true
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }

    private fun loadSavedExclusions(json: String?): List<String> {
        if (json.isNullOrBlank()) return PathSafety.DEFAULT_PROTECTED_EXCLUSIONS
        return try {
            val arr = JSONArray(json)
            List(arr.length()) { i -> arr.optString(i, "") }.filter { it.isNotEmpty() }
        } catch (_: Exception) {
            PathSafety.DEFAULT_PROTECTED_EXCLUSIONS
        }
    }

    private fun loadSavedCustomRules(json: String?): List<Map<String, Any>> {
        if (json.isNullOrBlank()) return emptyList()
        return try {
            val arr = JSONArray(json)
            val list = mutableListOf<Map<String, Any>>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val extsArr = obj.optJSONArray("extensions")
                val exts = if (extsArr != null) {
                    List(extsArr.length()) { j -> extsArr.optString(j, "") }
                } else emptyList()
                list.add(
                    mapOf(
                        "name" to obj.optString("name", "Custom rule"),
                        "extensions" to exts,
                        "nameContains" to obj.optString("nameContains", ""),
                        "namePattern" to obj.optString("namePattern", ""),
                        "namePatternMode" to obj.optString("namePatternMode", "contains"),
                        "targetType" to obj.optString("targetType", "files"),
                        "minSizeBytes" to obj.optLong("minSizeBytes", 0L),
                        "minAgeDays" to obj.optInt("minAgeDays", 0),
                        "enabled" to obj.optBoolean("enabled", true)
                    )
                )
            }
            list
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun postSummaryNotification(count: Int, bytes: Long) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                return
            }
        }
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "Scheduled Storage Scans",
                NotificationManager.IMPORTANCE_LOW
            )
        )
        val launch = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("shortcut_action", "review")
        }
        val pi = PendingIntent.getActivity(
            this,
            NOTIFICATION_ID,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val sizeLabel = if (bytes >= 1024L * 1024L) {
            "%.1f MB".format(bytes / (1024.0 * 1024.0))
        } else {
            "${bytes / 1024L} KB"
        }
        val builder = android.app.Notification.Builder(this, CHANNEL_ID)
        nm.notify(
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_stat_tuya)
                .setContentTitle("Tuya found $count cleanup item(s)")
                .setContentText("Approx. $sizeLabel reclaimable. Tap to review safely.")
                .setContentIntent(pi)
                .setAutoCancel(true)
                .build()
        )
    }

    companion object {
        private const val JOB_ID = 7001
        private const val NOTIFICATION_ID = 7002
        private const val CHANNEL_ID = "tuya_scheduled_scans"
        private const val PREFS_NAME = "tuya_native_scheduler"
        private const val KEY_ENABLED = "enabled"
        private const val KEY_INTERVAL_HOURS = "interval_hours"
        private const val KEY_CHARGING = "require_charging"
        private const val KEY_EXCLUSIONS = "exclusions_json"
        private const val KEY_CUSTOM_RULES = "custom_rules_json"
        private const val KEY_LAST_RUN_MS = "last_run_ms"
        private const val KEY_LAST_COUNT = "last_count"
        private const val KEY_LAST_BYTES = "last_bytes"

        fun syncConfig(
            context: Context,
            exclusions: List<String>,
            customRules: List<Map<String, Any>>
        ) {
            val rulesArray = JSONArray().apply {
                encodeCustomRules(customRules).forEach { put(org.json.JSONObject(it)) }
            }
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit {
                putString(KEY_EXCLUSIONS, JSONArray(exclusions).toString())
                putString(KEY_CUSTOM_RULES, rulesArray.toString())
            }
        }

        internal fun encodeCustomRules(customRules: List<Map<String, Any>>): List<Map<String, Any>> =
            customRules.map { rule ->
                mapOf(
                    "name" to (rule["name"] ?: "Custom rule"),
                    "nameContains" to (rule["nameContains"] ?: ""),
                    "namePattern" to (rule["namePattern"] ?: ""),
                    "namePatternMode" to (rule["namePatternMode"] ?: "contains"),
                    "targetType" to (rule["targetType"] ?: "files"),
                    "minSizeBytes" to ((rule["minSizeBytes"] as? Number)?.toLong() ?: 0L),
                    "minAgeDays" to ((rule["minAgeDays"] as? Number)?.toInt() ?: 0),
                    "enabled" to ((rule["enabled"] as? Boolean) ?: true),
                    "extensions" to ((rule["extensions"] as? List<*>)?.map { it.toString() } ?: emptyList<String>())
                )
            }

        fun getStatus(context: Context): Map<String, Any> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            val scheduled = scheduler.allPendingJobs.any { it.id == JOB_ID }
            return mapOf(
                "enabled" to prefs.getBoolean(KEY_ENABLED, false),
                "jobPending" to scheduled,
                "intervalHours" to prefs.getInt(KEY_INTERVAL_HOURS, 24),
                "requireCharging" to prefs.getBoolean(KEY_CHARGING, true),
                "lastRunMs" to prefs.getLong(KEY_LAST_RUN_MS, 0L),
                "lastCount" to prefs.getInt(KEY_LAST_COUNT, 0),
                "lastBytes" to prefs.getLong(KEY_LAST_BYTES, 0L)
            )
        }

        fun schedule(
            context: Context,
            enabled: Boolean,
            intervalHours: Int,
            requireCharging: Boolean
        ): Boolean {
            val safeHours = intervalHours.coerceAtLeast(1)
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit {
                putBoolean(KEY_ENABLED, enabled)
                putInt(KEY_INTERVAL_HOURS, safeHours)
                putBoolean(KEY_CHARGING, requireCharging)
            }

            val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            if (!enabled) {
                scheduler.cancel(JOB_ID)
                return true
            }
            val intervalMs = safeHours * 60L * 60L * 1000L
            val component = ComponentName(context, ScheduledSweepJobService::class.java)
            val builder = JobInfo.Builder(JOB_ID, component)
                .setPeriodic(intervalMs.coerceAtLeast(JobInfo.getMinPeriodMillis()))
                .setRequiresCharging(requireCharging)
                .setPersisted(true)
            return scheduler.schedule(builder.build()) == JobScheduler.RESULT_SUCCESS
        }
    }
}
