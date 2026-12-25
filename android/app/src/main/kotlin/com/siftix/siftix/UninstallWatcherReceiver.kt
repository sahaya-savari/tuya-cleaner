package com.siftix.siftix

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import java.io.File

/**
 * Optional receiver (disabled by default) that watches PACKAGE_FULLY_REMOVED
 * and notifies the user to scan leftover folders in CorpseFinder.
 */
class UninstallWatcherReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_PACKAGE_FULLY_REMOVED) return
        val pkg = intent.data?.schemeSpecificPart ?: return
        if (!PathSafety.isLikelyPackageName(pkg)) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                return
            }
        }

        val mediaLeftover = File(Environment.getExternalStorageDirectory(), "Android/media/$pkg")
        val hasVisibleLeftover = mediaLeftover.isDirectory &&
            (mediaLeftover.listFiles()?.isNotEmpty() == true)
        val leftoverBytes = if (hasVisibleLeftover) PathSafety.safeDirSize(mediaLeftover) else 0L

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Uninstall Leftover Alerts",
                    NotificationManager.IMPORTANCE_LOW
                )
            )
        }

        val launch = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("shortcut_action", "corpsefinder")
        }
        val pi = PendingIntent.getActivity(
            context,
            pkg.hashCode(),
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val text = if (hasVisibleLeftover && leftoverBytes > 0L) {
            val mb = leftoverBytes / (1024.0 * 1024.0)
            "Found %.1f MB leftover in Android/media. Tap to review.".format(mb)
        } else {
            "Tap to scan Android/data & media for leftover files."
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("Uninstalled: $pkg")
            .setContentText(text)
            .setContentIntent(pi)
            .setAutoCancel(true)
            .build()

        nm.notify(pkg.hashCode(), notification)
    }

    companion object {
        private const val CHANNEL_ID = "tuya_uninstall_watcher"

        fun isEnabled(context: Context): Boolean {
            val cn = ComponentName(context, UninstallWatcherReceiver::class.java)
            val state = context.packageManager.getComponentEnabledSetting(cn)
            return state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        }

        fun setEnabled(context: Context, enabled: Boolean) {
            val cn = ComponentName(context, UninstallWatcherReceiver::class.java)
            val newState = if (enabled) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            } else {
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            }
            context.packageManager.setComponentEnabledSetting(
                cn,
                newState,
                PackageManager.DONT_KILL_APP
            )
        }
    }
}
