package com.siftix.siftix

import android.app.AppOpsManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import android.os.Process
import java.io.File

/**
 * Read-only capability detector for standard, SAF, All-Files, Shizuku, and Root tiers.
 * Never executes privileged commands without explicit user opt-in.
 */
object PrivilegedOps {

    private val SHIZUKU_PACKAGES = listOf(
        "moe.shizuku.privileged.api",
        "af.shizuku.plus.api"
    )

    private val SU_CANDIDATES = listOf(
        "/system/bin/su",
        "/system/xbin/su",
        "/sbin/su",
        "/system/sd/xbin/su",
        "/data/local/su",
        "/data/local/bin/su"
    )

    fun hasUsageStatsPermission(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun hasAllFilesAccess(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            true
        }
    }

    fun isShizukuInstalled(context: Context): Boolean {
        val pm = context.packageManager
        return SHIZUKU_PACKAGES.any { pkg ->
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0))
                } else {
                    @Suppress("DEPRECATION")
                    pm.getPackageInfo(pkg, 0)
                }
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    fun isRootBinaryPresent(): Boolean {
        return SU_CANDIDATES.any { path ->
            try {
                File(path).exists()
            } catch (_: Exception) {
                false
            }
        }
    }

    fun getPersistedSafUris(context: Context): List<String> {
        return try {
            context.contentResolver.persistedUriPermissions
                .filter { it.isReadPermission }
                .map { it.uri.toString() }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun getCapabilitiesMap(context: Context): Map<String, Any> {
        return mapOf(
            "sdkInt" to Build.VERSION.SDK_INT,
            "release" to (Build.VERSION.RELEASE ?: ""),
            "hasUsageAccess" to hasUsageStatsPermission(context),
            "hasAllFilesAccess" to hasAllFilesAccess(),
            "scopedStorageActive" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R),
            "androidDataRestricted" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU),
            "shizukuInstalled" to isShizukuInstalled(context),
            "rootBinaryPresent" to isRootBinaryPresent(),
            "safUris" to getPersistedSafUris(context)
        )
    }
}
