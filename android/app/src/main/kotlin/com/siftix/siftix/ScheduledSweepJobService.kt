package com.siftix.siftix

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import java.util.concurrent.Executors

/**
 * Lightweight, zero-dependency scheduled sweep notifier backed by Android JobScheduler.
 * Only scans (never silently deletes user data) and posts a summary notification
 * when reclaimable junk is found.
 */
class ScheduledSweepJobService : JobService() {

    private val executor = Executors.newSingleThreadExecutor()

    override fun onStartJob(params: JobParameters?): Boolean {
        executor.execute {
            try {
                val bridge = StorageBridge(applicationContext)
                val matches = bridge.scanSystemJunkInternal(
                    exclusions = listOf("/WhatsApp/Databases", "/Documents"),
                    customRules = emptyList()
                )
                if (matches.isNotEmpty()) {
                    val totalBytes = matches.sumOf { (it["sizeBytes"] as? Long) ?: 0L }
                    postSummaryNotification(matches.size, totalBytes)
                }
            } finally {
                jobFinished(params, false)
            }
        }
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        return true
    }

    private fun postSummaryNotification(count: Int, bytes: Long) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                return
            }
        }
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Scheduled Storage Scans",
                NotificationManager.IMPORTANCE_LOW
            )
            nm.createNotificationChannel(channel)
        }
        val sizeLabel = if (bytes >= 1024L * 1024L) {
            "%.1f MB".format(bytes / (1024.0 * 1024.0))
        } else {
            "${bytes / 1024L} KB"
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle("Tuya found $count cleanup item(s)")
            .setContentText("Approx. $sizeLabel reclaimable. Tap to review safely.")
            .setAutoCancel(true)
            .build()
        nm.notify(NOTIFICATION_ID, notification)
    }

    companion object {
        private const val JOB_ID = 7001
        private const val NOTIFICATION_ID = 7002
        private const val CHANNEL_ID = "tuya_scheduled_scans"

        fun schedule(
            context: Context,
            enabled: Boolean,
            intervalHours: Int,
            requireCharging: Boolean
        ): Boolean {
            val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            if (!enabled) {
                scheduler.cancel(JOB_ID)
                return true
            }
            val safeHours = intervalHours.coerceAtLeast(1)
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
