package com.siftix.siftix

import android.Manifest
import android.app.Activity
import android.app.usage.StorageStatsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.LauncherApps
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.media.MediaMetadataRetriever
import android.util.Log
import androidx.exifinterface.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.StatFs
import android.os.UserManager
import android.os.storage.StorageManager
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.edit
import androidx.core.graphics.get
import androidx.core.graphics.scale
import androidx.core.graphics.createBitmap
import androidx.core.net.toUri
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.heifwriter.HeifWriter
import androidx.media3.common.MediaItem
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import androidx.media3.effect.Presentation
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.Effects
import androidx.media3.transformer.VideoEncoderSettings
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/**
 * Independent FOSS storage cleaner bridge with Android-supported
 * capabilities over MethodChannel("com.tuya.cleaner/storage"); no root required.
 *
 * Modules:
 *  1. StorageAnalyzer (volumes, full MediaStore breakdown, folder drill-down)
 *  2. SystemCleaner (safe junk, logs, OS clutter, .thumbnails, .trashed-, empty dirs,
 *     superfluous APKs with version compare, custom user rules)
 *  3. AppCleaner (StorageStatsManager + Shizuku Android/data/<pkg>/cache scan & clean)
 *  4. CorpseFinder (strict package regex + keeper guards + Shizuku Android/data & obb)
 *  5. Deduplicator (3-stage exact SHA-256 + perceptual dHash similar photos + keep>=1)
 *  6. AppControl (inventory, UsageStats, Android 15+ archive flag, uninstall, APK export,
 *     Shizuku force-stop)
 *  7. MediaSqueeze (EXIF-preserving JPEG/WebP compression + SHA-256 history + atomic swap)
 *  8. Swiper (MediaStore listing + reversible MediaStore.createTrashRequest)
 *  9. SAF tree picker & fast DocumentsContract cursor scanner
 * 10. Scheduler (persisted JobScheduler scan notifier)
 * 11. Backup/Export & Import (SAF JSON document roundtrip)
 * 12. One-Tap Sweep orchestrator
 */
class StorageBridge(
    private val context: Context,
    private val activity: Activity? = null
) : MethodChannel.MethodCallHandler {

    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val shizukuOps = ShizukuOps(context)
    private val squeezeHistoryPrefs = context.getSharedPreferences("tuya_squeeze_history", Context.MODE_PRIVATE)
    private val dedupCancelled = AtomicBoolean(false)
    @Volatile
    private var dedupEventSink: EventChannel.EventSink? = null
    @Volatile
    private var appCacheProgressSink: EventChannel.EventSink? = null

    fun setDedupProgressSink(sink: EventChannel.EventSink?) {
        dedupEventSink = sink
    }

    fun setAppCacheProgressSink(sink: EventChannel.EventSink?) {
        appCacheProgressSink = sink
    }

    private fun emitAppCacheProgress(
        stage: String,
        checkedPackages: Int,
        totalPackages: Int,
        startMs: Long
    ) {
        val sink = appCacheProgressSink ?: return
        val payload = mapOf(
            "stage" to stage,
            "checkedPackages" to checkedPackages,
            "totalPackages" to totalPackages,
            "elapsedMs" to (System.currentTimeMillis() - startMs).coerceAtLeast(0L)
        )
        mainHandler.post {
            try {
                sink.success(payload)
            } catch (_: Throwable) {
                // The scan can finish after the screen detaches its listener.
            }
        }
    }

    private fun emitDedupProgress(
        stage: String,
        processed: Int,
        total: Int,
        startMs: Long,
        cancelled: Boolean = false
    ) {
        val sink = dedupEventSink ?: return
        val payload = mapOf(
            "stage" to stage,
            "processed" to processed,
            "total" to total,
            "elapsedMs" to (System.currentTimeMillis() - startMs).coerceAtLeast(0L),
            "cancelled" to cancelled
        )
        mainHandler.post {
            try {
                sink.success(payload)
            } catch (_: Throwable) {
                // Sink detached during screen close
            }
        }
    }

    // Pending Activity-result callbacks
    private data class PendingTrashDetailed(
        val callback: MethodChannel.Result,
        val matchedPaths: List<String>,
        val skippedPaths: List<String>
    )

    private data class PendingPermanentMediaDelete(
        val callback: MethodChannel.Result,
        val fileSizes: Map<String, Long>
    )

    private var pendingSafPick: MethodChannel.Result? = null
    private var pendingTrash: MethodChannel.Result? = null
    private var pendingTrashDetailed: PendingTrashDetailed? = null
    private var pendingPermanentMediaDelete: PendingPermanentMediaDelete? = null
    private var pendingExportContent: String? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingImportResult: MethodChannel.Result? = null
    private var pendingExportApkFile: File? = null
    private var pendingExportApkResult: MethodChannel.Result? = null
    private var pendingPermsResult: MethodChannel.Result? = null

    fun dispose() {
        dedupCancelled.set(true)
        dedupEventSink = null
        appCacheProgressSink = null
        shizukuOps.unbind()
        executor.shutdown()
    }

    private fun openShizukuApp(): Boolean {
        return try {
            val intent = context.packageManager
                .getLaunchIntentForPackage("moe.shizuku.privileged.api")
                ?: return false
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getCapabilities" -> runAsync(result) { getCapabilities() }
            "requestShizukuPermission" -> {
                val requested = shizukuOps.requestPermission()
                result.success(requested)
            }
            "openShizukuApp" -> result.success(openShizukuApp())
            "getVolumes" -> runAsync(result) { getVolumes() }
            "getStorageBreakdown" -> runAsync(result) { getStorageBreakdown() }
            "listDirectoryEntries" -> {
                val path = call.argument<String>("path") ?: ""
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { listDirectoryEntries(path, exclusions) }
            }
            "scanSystemJunk" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                val customRules = call.argument<List<Map<String, Any>>>("customRules") ?: emptyList()
                val includeEmptyDirs = call.argument<Boolean>("includeEmptyDirs") ?: true
                val includeApks = call.argument<Boolean>("includeApks") ?: true
                val includeTrashed = call.argument<Boolean>("includeTrashed") ?: false
                val includeThumbnails = call.argument<Boolean>("includeThumbnails") ?: false
                runAsync(result) {
                    scanSystemJunkInternal(
                        exclusions = exclusions,
                        customRules = customRules,
                        includeEmptyDirs = includeEmptyDirs,
                        includeApks = includeApks,
                        includeTrashed = includeTrashed,
                        includeThumbnails = includeThumbnails
                    )
                }
            }
            "scanDuplicates" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                val minBytes = (call.argument<Number>("minSizeBytes") ?: 102400L).toLong()
                runAsync(result) { scanDuplicates(exclusions, minBytes) }
            }
            "cancelDuplicateScan" -> {
                dedupCancelled.set(true)
                result.success(true)
            }
            "scanSimilarPhotos" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                val maxDistance = call.argument<Int>("maxDistance") ?: 6
                runAsync(result) { scanSimilarPhotos(exclusions, maxDistance.coerceIn(1, 16)) }
            }
            "scanCorpseFolders" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { scanCorpseFolders(exclusions) }
            }
            "scanAppCaches" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { scanAppCaches(exclusions) }
            }
            "scanInstalledApps" -> runAsync(result) { scanInstalledApps() }
            "setUserAppEnabled" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                val enabled = call.argument<Boolean>("enabled") ?: false
                runAsync(result) { setUserAppEnabled(pkg, enabled) }
            }
            "getInstalledAppIcon" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                runAsync(result) { getInstalledAppIcon(pkg) }
            }
            "getContentUriPreview" -> {
                val uri = call.argument<String>("uri") ?: ""
                runAsync(result) { getContentUriPreview(uri) }
            }
            "forceStopApp" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                runAsync(result) { forceStopApp(pkg) }
            }
            "uninstallApp" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                uninstallApp(pkg)
                result.success(true)
            }
            "exportApk" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                exportApk(pkg, result)
            }
            "listMediaForSwiper" -> {
                val sortOrder = call.argument<String>("sortOrder") ?: "OLDEST_FIRST"
                val filter = call.argument<String>("fileTypeFilter") ?: "ALL"
                val limit = (call.argument<Int>("limit") ?: 120).coerceIn(1, 500)
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { listMediaForSwiper(sortOrder, filter, limit, exclusions) }
            }
            "listLargeImages" -> {
                val minBytes = (call.argument<Number>("minSizeBytes") ?: 524288L).toLong()
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { listLargeImages(minBytes, exclusions) }
            }
            "squeezeImage" -> {
                val path = call.argument<String>("path") ?: ""
                val quality = call.argument<Int>("quality") ?: 80
                val maxDimension = call.argument<Int>("maxDimension") ?: 0
                val useWebP = call.argument<Boolean>("useWebP") ?: true
                val useHeic = call.argument<Boolean>("useHeic") ?: false
                val replaceOriginal = call.argument<Boolean>("replaceOriginal") ?: false
                val minSavingsPercent = call.argument<Int>("minSavingsPercent") ?: 10
                runAsync(result) {
                    squeezeImage(path, quality, maxDimension, useWebP, useHeic, replaceOriginal, minSavingsPercent)
                }
            }
            "squeezeVideo" -> {
                val path = call.argument<String>("path") ?: ""
                val replaceOriginal = call.argument<Boolean>("replaceOriginal") ?: false
                val minSavingsPercent = call.argument<Int>("minSavingsPercent") ?: 10
                val qualityPercent = call.argument<Int>("qualityPercent") ?: 55
                val maxDimension = call.argument<Int>("maxDimension") ?: 1080
                squeezeVideo(path, replaceOriginal, minSavingsPercent, qualityPercent, maxDimension, result)
            }
            "scanMessengerJunk" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { scanMessengerJunk(exclusions) }
            }
            "setUninstallWatcherEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                UninstallWatcherReceiver.setEnabled(context, enabled)
                result.success(UninstallWatcherReceiver.isEnabled(context))
            }
            "armClearCacheForApp" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                val acsActive = CacheClearAccessibilityService.armAndOpenAppInfo(context, pkg)
                result.success(acsActive)
            }
            "openAccessibilitySettings" -> {
                startSettingsIntent(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                result.success(true)
            }
            "refreshWidget" -> {
                TuyaHomeWidgetProvider.updateAll(context)
                result.success(true)
            }
            "requestRuntimePermissions" -> requestRuntimePermissions(result)
            "listLargeVideos" -> {
                val minBytes = (call.argument<Number>("minSizeBytes") ?: (5L * 1024L * 1024L)).toLong()
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { listLargeVideos(minBytes, exclusions) }
            }
            "getVideoThumbnail" -> {
                val path = call.argument<String>("path") ?: ""
                runAsync(result) { getVideoThumbnail(path) }
            }
            "deleteSafUri" -> {
                val uriStr = call.argument<String>("uri") ?: ""
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { deleteSafUri(uriStr, exclusions) }
            }
            "trashMediaByPaths" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                trashMediaByPaths(paths, result)
            }
            "trashMediaByPathsDetailed" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                trashMediaByPathsDetailed(paths, exclusions, result)
            }
            "syncSchedulerConfig" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                val customRules = call.argument<List<Map<String, Any>>>("customRules") ?: emptyList()
                ScheduledSweepJobService.syncConfig(context, exclusions, customRules)
                result.success(true)
            }
            "getSchedulerStatus" -> result.success(ScheduledSweepJobService.getStatus(context))
            "armBatchClearCache" -> {
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                val started = CacheClearAccessibilityService.armBatch(context, packages)
                result.success(started)
            }
            "trimAllCaches" -> runAsync(result) { trimAllCaches() }
            "deleteFiles" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                val useShizuku = call.argument<Boolean>("useShizuku") ?: true
                val rawMeta = call.argument<Map<*, *>>("expectedMeta")
                val expectedMeta = rawMeta?.entries?.mapNotNull { (k, v) ->
                    val pathKey = k as? String ?: return@mapNotNull null
                    val metaMap = v as? Map<*, *> ?: return@mapNotNull null
                    val size = (metaMap["sizeBytes"] as? Number)?.toLong() ?: return@mapNotNull null
                    val mtime = (metaMap["lastModifiedMs"] as? Number)?.toLong() ?: 0L
                    pathKey to (size to mtime)
                }?.toMap()
                val externalMediaPaths = paths.filter { path ->
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                        PathSafety.isMediaFile(path) &&
                        File(path).absolutePath.startsWith(
                            Environment.getExternalStorageDirectory().absolutePath.trimEnd('/') + "/"
                        )
                }
                if (externalMediaPaths.isNotEmpty() && externalMediaPaths.size != paths.size) {
                    result.success(
                        mapOf(
                            "deletedCount" to 0,
                            "freedBytes" to 0L,
                            "deletedPaths" to emptyList<String>(),
                            "failedPaths" to emptyList<String>(),
                            "skippedProtected" to emptyList<String>(),
                            "skippedChanged" to emptyList<String>(),
                            "error" to "Mixed media and file selections must be reviewed in separate batches."
                        )
                    )
                } else if (externalMediaPaths.isNotEmpty()) {
                    deleteMediaFilesWithSystemConsent(externalMediaPaths, exclusions, expectedMeta, result)
                } else {
                    runAsync(result) { deleteFiles(paths, exclusions, useShizuku, expectedMeta) }
                }
            }
            "trashMedia" -> {
                val uris = call.argument<List<String>>("uris") ?: emptyList()
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                trashMedia(uris, exclusions, result)
            }
            "pickSafFolder" -> pickSafFolder(result)
            "scanSafFolder" -> {
                val treeUri = call.argument<String>("treeUri") ?: ""
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { scanSafFolder(treeUri, exclusions) }
            }
            "scheduleSweep" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val intervalHours = call.argument<Int>("intervalHours") ?: 24
                val requireCharging = call.argument<Boolean>("requireCharging") ?: false
                val ok = ScheduledSweepJobService.schedule(context, enabled, intervalHours, requireCharging)
                result.success(ok)
            }
            "getVideoPreviewThumbnail" -> {
                val path = call.argument<String>("path") ?: ""
                runAsync(result) { getVideoPreviewThumbnail(path) }
            }
            "openPreviewFile" -> {
                val path = call.argument<String>("path") ?: ""
                result.success(openPreviewFile(path))
            }
            "exportBackupJson" -> {
                val json = call.argument<String>("json") ?: "{}"
                val fileName = call.argument<String>("fileName") ?: "tuya_backup.json"
                exportBackupJson(json, fileName, result)
            }
            "importBackupJson" -> importBackupJson(result)
            "runOneTapSweep" -> {
                val exclusionsByModule = call.argument<Map<String, List<String>>>("exclusionsByModule") ?: emptyMap()
                val customRules = call.argument<List<Map<String, Any>>>("customRules") ?: emptyList()
                runAsync(result) { runOneTapSweep(exclusionsByModule, customRules) }
            }
            "openUsageAccessSettings" -> {
                startSettingsIntent(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                result.success(true)
            }
            "openAllFilesSettings" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                        "package:${context.packageName}".toUri()
                    )
                    startSettingsIntent(intent)
                }
                result.success(true)
            }
            "openAppSettings" -> {
                val pkg = call.argument<String>("packageName") ?: context.packageName
                if (PathSafety.isLikelyPackageName(pkg)) {
                    startSettingsIntent(
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            "package:$pkg".toUri()
                        )
                    )
                    result.success(true)
                } else {
                    result.success(false)
                }
            }
            "getLatestRelease" -> {
                val repo = call.argument<String>("repo") ?: "sahaya-savari/tuya-cleaner"
                runAsync(result) { getLatestRelease(repo) }
            }
            "openUrl" -> {
                val url = call.argument<String>("url") ?: ""
                if (PathSafety.isSafeExternalUrl(url)) {
                    startSettingsIntent(Intent(Intent.ACTION_VIEW, url.trim().toUri()))
                    result.success(true)
                } else {
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }

    fun handleActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        when (requestCode) {
            REQ_PICK_SAF -> {
                val cb = pendingSafPick ?: return false
                pendingSafPick = null
                val uri = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null) {
                    try {
                        val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                        context.contentResolver.takePersistableUriPermission(uri, flags)
                    } catch (_: SecurityException) {
                        try {
                            context.contentResolver.takePersistableUriPermission(
                                uri,
                                Intent.FLAG_GRANT_READ_URI_PERMISSION
                            )
                        } catch (_: SecurityException) {
                            // Ignore if provider disallows persistable flag
                        }
                    }
                    cb.success(uri.toString())
                } else {
                    cb.success(null)
                }
                return true
            }
            REQ_TRASH_MEDIA -> {
                val cb = pendingTrash ?: return false
                pendingTrash = null
                cb.success(resultCode == Activity.RESULT_OK)
                return true
            }
            REQ_TRASH_MEDIA_DETAILED -> {
                val pending = pendingTrashDetailed ?: return false
                pendingTrashDetailed = null
                if (resultCode == Activity.RESULT_OK) {
                    pending.callback.success(
                        mapOf(
                            "ok" to true,
                            "trashedCount" to pending.matchedPaths.size,
                            "trashedPaths" to pending.matchedPaths,
                            "skippedPaths" to pending.skippedPaths
                        )
                    )
                } else {
                    pending.callback.success(
                        mapOf(
                            "ok" to false,
                            "trashedCount" to 0,
                            "trashedPaths" to emptyList<String>(),
                            "skippedPaths" to (pending.matchedPaths + pending.skippedPaths)
                        )
                    )
                }
                return true
            }
            REQ_DELETE_MEDIA_PERMANENT -> {
                val pending = pendingPermanentMediaDelete ?: return false
                pendingPermanentMediaDelete = null
                if (resultCode == Activity.RESULT_OK) {
                    val deleted = pending.fileSizes.keys.filterNot { File(it).exists() }
                    val failed = pending.fileSizes.keys.filter { File(it).exists() }
                    pending.callback.success(
                        mapOf(
                            "deletedCount" to deleted.size,
                            "freedBytes" to deleted.sumOf { pending.fileSizes[it] ?: 0L },
                            "deletedPaths" to deleted,
                            "failedPaths" to failed,
                            "skippedProtected" to emptyList<String>(),
                            "skippedChanged" to emptyList<String>()
                        )
                    )
                } else {
                    pending.callback.success(
                        mapOf(
                            "deletedCount" to 0,
                            "freedBytes" to 0L,
                            "deletedPaths" to emptyList<String>(),
                            "failedPaths" to emptyList<String>(),
                            "skippedProtected" to emptyList<String>(),
                            "skippedChanged" to pending.fileSizes.keys.toList()
                        )
                    )
                }
                return true
            }
            REQ_EXPORT_BACKUP -> {
                val cb = pendingExportResult ?: return false
                val content = pendingExportContent ?: "{}"
                pendingExportResult = null
                pendingExportContent = null
                val uri = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null) {
                    try {
                        context.contentResolver.openOutputStream(uri)?.use { out ->
                            out.write(content.toByteArray(Charsets.UTF_8))
                        }
                        cb.success(true)
                    } catch (e: Exception) {
                        cb.success(false)
                    }
                } else {
                    cb.success(false)
                }
                return true
            }
            REQ_IMPORT_BACKUP -> {
                val cb = pendingImportResult ?: return false
                pendingImportResult = null
                val uri = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null) {
                    try {
                        val text = context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
                        cb.success(text)
                    } catch (_: Exception) {
                        cb.success(null)
                    }
                } else {
                    cb.success(null)
                }
                return true
            }
            REQ_EXPORT_APK -> {
                val cb = pendingExportApkResult ?: return false
                val src = pendingExportApkFile
                pendingExportApkResult = null
                pendingExportApkFile = null
                val uri = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null && src != null && src.isFile) {
                    try {
                        context.contentResolver.openOutputStream(uri)?.use { out ->
                            FileInputStream(src).use { input -> input.copyTo(out) }
                        }
                        cb.success(true)
                    } catch (_: Exception) {
                        cb.success(false)
                    }
                } else {
                    cb.success(false)
                }
                return true
            }
        }
        return false
    }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
        if (executor.isShutdown) {
            result.error("DISPOSED", "StorageBridge has been disposed", null)
            return
        }
        executor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: Throwable) {
                mainHandler.post {
                    result.error("STORAGE_BRIDGE_ERROR", e.message ?: e.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun startSettingsIntent(intent: Intent) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    }

    fun handleRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ): Boolean {
        if (requestCode != REQ_RUNTIME_PERMS) return false
        val cb = pendingPermsResult ?: return false
        pendingPermsResult = null
        val summary = mutableMapOf<String, Boolean>()
        for (i in permissions.indices) {
            summary[permissions[i]] = grantResults.getOrNull(i) == PackageManager.PERMISSION_GRANTED
        }
        cb.success(summary)
        return true
    }

    private fun requestRuntimePermissions(result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.success(emptyMap<String, Boolean>())
            return
        }
        val toRequest = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            toRequest.add(Manifest.permission.POST_NOTIFICATIONS)
            toRequest.add(Manifest.permission.READ_MEDIA_IMAGES)
            toRequest.add(Manifest.permission.READ_MEDIA_VIDEO)
            toRequest.add(Manifest.permission.READ_MEDIA_AUDIO)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                toRequest.add(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
            }
        } else {
            toRequest.add(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        val missing = toRequest.filter {
            ContextCompat.checkSelfPermission(context, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(toRequest.associateWith { true })
            return
        }
        pendingPermsResult = result
        ActivityCompat.requestPermissions(act, missing.toTypedArray(), REQ_RUNTIME_PERMS)
    }

    private fun hasMediaPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_IMAGES) == PackageManager.PERMISSION_GRANTED ||
                ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED) == PackageManager.PERMISSION_GRANTED
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_IMAGES) == PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(context, Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun hasNotificationPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun getCapabilities(): Map<String, Any> {
        val base = PrivilegedOps.getCapabilitiesMap(context).toMutableMap()
        val shz = shizukuOps.statusMap()
        base["shizukuRunning"] = shz["running"] ?: false
        base["shizukuPermissionGranted"] = shz["permissionGranted"] ?: false
        base["shizukuServiceBound"] = shz["serviceBound"] ?: false
        base["uninstallWatcherEnabled"] = UninstallWatcherReceiver.isEnabled(context)
        base["accessibilityEnabled"] = CacheClearAccessibilityService.isServiceEnabled(context)
        base["hasMediaPermission"] = hasMediaPermission()
        base["hasNotificationPermission"] = hasNotificationPermission()
        base["deviceModel"] = Build.MODEL ?: "Android Device"
        return base
    }

    // -------------------------------------------------------------------------
    // 1. Storage Analyzer: Volumes, full breakdown & folder drill-down
    // -------------------------------------------------------------------------
    private fun getVolumes(): List<Map<String, Any>> {
        val output = mutableListOf<Map<String, Any>>()
        val storageManager = context.getSystemService(Context.STORAGE_SERVICE) as StorageManager
        val primary = Environment.getExternalStorageDirectory()
        addVolumeStat(
            output,
            "Internal Storage",
            primary.absolutePath,
            false,
            hasSharedStoragePathAccess(primary)
        )

        val externalDirs = context.getExternalFilesDirs(null)
        for (dir in externalDirs) {
            if (dir == null) continue
            val rootPath = PathSafety.sharedRootFromAppSpecificExternalPath(dir.absolutePath) ?: continue
            if (PathSafety.normalizePath(rootPath) == PathSafety.normalizePath(primary.absolutePath)) continue
            val rootFile = File(rootPath)
            if (rootFile.isDirectory) {
                val volume = try {
                    storageManager.getStorageVolume(rootFile)
                } catch (_: RuntimeException) {
                    null
                }
                if (volume?.isRemovable == true && volume.state == Environment.MEDIA_MOUNTED) {
                    addVolumeStat(
                        output,
                        rootFile.name.ifBlank { "SD Card" },
                        rootPath,
                        true,
                        hasSharedStoragePathAccess(rootFile)
                    )
                }
            }
        }
        return output
    }

    private fun hasSharedStoragePathAccess(root: File): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager(root)
        } else {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.WRITE_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun mountedRemovableRoots(requirePathAccess: Boolean = true): List<File> {
        val primary = PathSafety.normalizePath(Environment.getExternalStorageDirectory().absolutePath)
        val storageManager = context.getSystemService(Context.STORAGE_SERVICE) as StorageManager
        return context.getExternalFilesDirs(null)
            .orEmpty()
            .mapNotNull { appFilesDir ->
                appFilesDir ?: return@mapNotNull null
                val rootPath = PathSafety.sharedRootFromAppSpecificExternalPath(appFilesDir.absolutePath)
                    ?: return@mapNotNull null
                if (PathSafety.normalizePath(rootPath) == primary) return@mapNotNull null
                val root = File(rootPath)
                if (!root.isDirectory || (requirePathAccess && !hasSharedStoragePathAccess(root))) return@mapNotNull null
                val volume = try {
                    storageManager.getStorageVolume(root)
                } catch (_: RuntimeException) {
                    null
                } ?: return@mapNotNull null
                if (!volume.isRemovable || volume.state != Environment.MEDIA_MOUNTED) return@mapNotNull null
                root
            }
            .distinctBy { PathSafety.normalizePath(it.absolutePath) }
    }

    /** Roots accepted for MediaStore consent flows; the system consent is still required per operation. */
    private fun mediaConsentAllowedRoots(): List<String> =
        listOf(Environment.getExternalStorageDirectory().absolutePath) +
            mountedRemovableRoots(requirePathAccess = false).map { it.absolutePath }

    private fun addVolumeStat(
        target: MutableList<Map<String, Any>>,
        name: String,
        path: String,
        isRemovable: Boolean,
        directAccessAvailable: Boolean
    ) {
        try {
            val stat = StatFs(path)
            val total = stat.totalBytes
            val free = stat.availableBytes
            val used = (total - free).coerceAtLeast(0L)
            target.add(
                mapOf(
                    "name" to name,
                    "path" to path,
                    "totalBytes" to total,
                    "usedBytes" to used,
                    "freeBytes" to free,
                    "isRemovable" to isRemovable,
                    "directAccessAvailable" to directAccessAvailable
                )
            )
        } catch (_: Exception) {
            // Skip unreadable mount point
        }
    }

    private fun getStorageBreakdown(): List<Map<String, Any>> {
        val images = queryMediaCategory("Images", MediaStore.Images.Media.EXTERNAL_CONTENT_URI)
        val videos = queryMediaCategory("Videos", MediaStore.Video.Media.EXTERNAL_CONTENT_URI)
        val audio = queryMediaCategory("Audio", MediaStore.Audio.Media.EXTERNAL_CONTENT_URI)

        var docCount = 0
        var docBytes = 0L
        var apkCount = 0
        var apkBytes = 0L
        var otherCount = 0
        var otherBytes = 0L

        val filesUri = MediaStore.Files.getContentUri("external")
        val proj = arrayOf(
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.MIME_TYPE,
            MediaStore.MediaColumns.DISPLAY_NAME
        )
        try {
            context.contentResolver.query(filesUri, proj, null, null, null)?.use { c ->
                val sizeIdx = c.getColumnIndex(MediaStore.MediaColumns.SIZE)
                val mimeIdx = c.getColumnIndex(MediaStore.MediaColumns.MIME_TYPE)
                val nameIdx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                while (c.moveToNext()) {
                    val size = if (sizeIdx >= 0) c.getLong(sizeIdx).coerceAtLeast(0L) else 0L
                    val mime = (if (mimeIdx >= 0) c.getString(mimeIdx) else null).orEmpty().lowercase()
                    val name = (if (nameIdx >= 0) c.getString(nameIdx) else null).orEmpty().lowercase()
                    when {
                        mime.startsWith("image/") || mime.startsWith("video/") || mime.startsWith("audio/") -> Unit
                        name.endsWith(".apk") || name.endsWith(".apks") || mime == "application/vnd.android.package-archive" -> {
                            apkCount++
                            apkBytes += size
                        }
                        mime.startsWith("application/pdf") || mime.startsWith("text/") ||
                            mime.contains("document") || mime.contains("spreadsheet") ||
                            mime.contains("presentation") || name.endsWith(".doc") ||
                            name.endsWith(".docx") || name.endsWith(".pdf") -> {
                            docCount++
                            docBytes += size
                        }
                        size > 0L -> {
                            otherCount++
                            otherBytes += size
                        }
                    }
                }
            }
        } catch (_: SecurityException) {
            // Permission not granted
        }

        return listOf(
            images,
            videos,
            audio,
            mapOf("category" to "Documents", "count" to docCount, "totalBytes" to docBytes),
            mapOf("category" to "APKs", "count" to apkCount, "totalBytes" to apkBytes),
            mapOf("category" to "Other Files", "count" to otherCount, "totalBytes" to otherBytes)
        )
    }

    private fun queryMediaCategory(label: String, uri: Uri): Map<String, Any> {
        var count = 0
        var totalBytes = 0L
        try {
            context.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.SIZE), null, null, null)?.use { c ->
                val idx = c.getColumnIndex(MediaStore.MediaColumns.SIZE)
                while (c.moveToNext()) {
                    count++
                    if (idx >= 0) totalBytes += c.getLong(idx).coerceAtLeast(0L)
                }
            }
        } catch (_: SecurityException) {
            // Permission not granted yet
        }
        return mapOf("category" to label, "count" to count, "totalBytes" to totalBytes)
    }

    private fun listDirectoryEntries(rawPath: String, exclusions: List<String>): List<Map<String, Any>> {
        val target = if (rawPath.isBlank()) Environment.getExternalStorageDirectory() else File(rawPath)
        if (!target.isDirectory || PathSafety.isSymlink(target)) return emptyList()
        if (PathSafety.isExcluded(target.absolutePath, exclusions)) return emptyList()

        val children = try {
            target.listFiles()
        } catch (_: SecurityException) {
            null
        } ?: return emptyList()

        return children
            .filter { !PathSafety.isSymlink(it) && !PathSafety.isExcluded(it.absolutePath, exclusions) }
            .map { child ->
                mapOf(
                    "name" to child.name,
                    "path" to child.absolutePath,
                    "isDirectory" to child.isDirectory,
                    "sizeBytes" to if (child.isDirectory) PathSafety.safeDirSize(child, maxDepth = 5, maxFiles = 5000) else child.length().coerceAtLeast(0L),
                    "lastModifiedMs" to child.lastModified()
                )
            }
            .sortedByDescending { (it["sizeBytes"] as Long) }
    }

    // -------------------------------------------------------------------------
    // 2. SystemCleaner: Full safe rule engine + empty dirs + APK compare + custom
    // -------------------------------------------------------------------------
    fun scanSystemJunkInternal(
        exclusions: List<String>,
        customRules: List<Map<String, Any>> = emptyList(),
        includeEmptyDirs: Boolean = true,
        includeApks: Boolean = true,
        includeTrashed: Boolean = false,
        includeThumbnails: Boolean = false,
        shouldCancel: () -> Boolean = { false }
    ): List<Map<String, Any>> {
        val root = Environment.getExternalStorageDirectory()
        val scanRoots = listOf(root) + mountedRemovableRoots()
        val results = mutableListOf<Map<String, Any>>()
        val now = System.currentTimeMillis()
        val sevenDaysMs = 7L * 24 * 60 * 60 * 1000
        val tempExtensions = setOf("tmp", "temp", "bak", "cache", "chk", "mmsyscache")
        val logExtensions = setOf("log")
        val osClutterFiles = setOf(".ds_store", "thumbs.db", "desktop.ini")
        val adFolders = setOf(
            "unityadsvideocache", "unityadsimagecache",
            "applifiervideocache", "applifierimagecache",
            ".chartboost", ".mobvista", ".adcenix", ".goadsdk"
        )
        val installedVersions = if (includeApks) loadInstalledVersionCodes() else emptyMap()
        val parsedCustomRules = customRules.mapNotNull { CustomRule.fromMap(it) }

        val stack = ArrayDeque<Pair<File, Int>>()
        val visitedDirs = mutableListOf<File>()
        var visited = 0

        for ((rootIndex, scanRoot) in scanRoots.withIndex()) {
            if (visited >= 15_000 || shouldCancel()) break
            stack.clear()
            stack.add(scanRoot to 0)
            val rootsRemaining = scanRoots.size - rootIndex
            val rootBudget = ((15_000 - visited) / rootsRemaining).coerceAtLeast(1)
            var rootVisited = 0

            while (stack.isNotEmpty() && rootVisited < rootBudget && visited < 15_000 && !shouldCancel()) {
                val (dir, depth) = stack.removeLast()
                if (depth > 7 || PathSafety.isSymlink(dir) || PathSafety.isExcluded(dir.absolutePath, exclusions)) {
                    continue
                }
                if (depth > 0) visitedDirs.add(dir)

                val children = try {
                    dir.listFiles()
                } catch (_: SecurityException) {
                    null
                } ?: continue

                for (file in children) {
                    if (shouldCancel() || rootVisited >= rootBudget) break
                    visited++
                    rootVisited++
                    if (PathSafety.isSymlink(file) || PathSafety.isExcluded(file.absolutePath, exclusions)) {
                        continue
                    }
                    val lowerName = file.name.lowercase()
                    if (file.isDirectory) {
                        val folderSize = PathSafety.safeDirSize(file)
                        val matchedCustomFolder = parsedCustomRules.firstOrNull {
                            it.matches(file, folderSize, now - file.lastModified())
                        }
                        if (matchedCustomFolder != null) {
                            results.add(
                                junkEntry(
                                    "${file.name} folder",
                                    file.absolutePath,
                                    folderSize,
                                    "custom:${matchedCustomFolder.name}",
                                    false
                                )
                            )
                            continue
                        }
                        when {
                            includeThumbnails && lowerName == ".thumbnails" -> {
                                results.add(junkEntry("${file.name} folder", file.absolutePath, PathSafety.safeDirSize(file), "thumbnails", true))
                            }
                            lowerName == "lost.dir" -> {
                                val sz = PathSafety.safeDirSize(file)
                                if (sz > 0L) results.add(junkEntry("LOST.DIR recovery fragments", file.absolutePath, sz, "lost_dir", false))
                            }
                            lowerName in adFolders -> {
                                results.add(junkEntry("Ad cache (${file.name})", file.absolutePath, PathSafety.safeDirSize(file), "ad_cache", false))
                            }
                            lowerName.startsWith(".trash-") || lowerName == ".trash" ||
                                lowerName == ".trashes" || lowerName == ".spotlight-v100" ||
                                lowerName == ".temporaryitems" || lowerName == ".fseventsd" -> {
                                val size = PathSafety.safeDirSize(file)
                                if (SystemCleanerRuleCatalog.shouldReportOsClutter(size)) {
                                    results.add(junkEntry("OS clutter (${file.name})", file.absolutePath, size, "os_clutter", true))
                                }
                            }
                            lowerName != "android" -> stack.add(file to (depth + 1))
                        }
                    } else {
                        val ext = file.extension.lowercase()
                        val size = file.length().coerceAtLeast(0L)
                        val ageMs = now - file.lastModified()
                        val pathLower = file.absolutePath.lowercase()
                        val inBrowserDb = pathLower.contains("leveldb") || pathLower.contains("app_chrome") || pathLower.contains("app_webview")

                        val matchedCustom = parsedCustomRules.firstOrNull { it.matches(file, size, ageMs) }
                        when {
                            matchedCustom != null -> {
                                results.add(junkEntry(file.name, file.absolutePath, size, "custom:${matchedCustom.name}", false))
                            }
                            lowerName in osClutterFiles || lowerName.startsWith("._") -> {
                                results.add(junkEntry(file.name, file.absolutePath, size, "os_clutter", true))
                            }
                            includeTrashed && lowerName.startsWith(".trashed-") -> {
                                results.add(junkEntry(file.name, file.absolutePath, size, "trashed", false))
                            }
                            SystemCleanerRuleCatalog.isStalePartialDownload(file.name, ageMs) -> {
                                results.add(junkEntry(file.name, file.absolutePath, size, "partial_downloads", false))
                            }
                            (ext in tempExtensions || lowerName.startsWith("sdm_write_test-")) &&
                                SystemCleanerRuleCatalog.isStaleTemporaryFile(ageMs) -> {
                                results.add(junkEntry(file.name, file.absolutePath, size, "temp_files", false))
                            }
                            (ext in logExtensions || lowerName.endsWith(".txt.old")) &&
                                !inBrowserDb && SystemCleanerRuleCatalog.isStaleLogFile(ageMs) -> {
                                results.add(junkEntry(file.name, file.absolutePath, size, "log_files", false))
                            }
                            includeApks && (ext == "apk" || ext == "apks") && !PathSafety.isUnderBackupDir(file) -> {
                                val verdict = inspectApkRedundancy(file, installedVersions, ageMs > sevenDaysMs)
                                if (verdict != null) {
                                    results.add(junkEntry("${file.name} ($verdict)", file.absolutePath, size, "superfluous_apk", false))
                                }
                            }
                        }
                    }
                }
            }
        }

        if (includeEmptyDirs && PrivilegedOps.hasAllFilesAccess()) {
            // Only scan empty directories when All-Files Access is granted so Scoped Storage
            // never hides media files and causes false-positive empty folders.
            for (dir in visitedDirs.asReversed()) {
                if (PathSafety.isProtectedStandardDir(dir) || PathSafety.isUnderBackupDir(dir)) continue
                if (PathSafety.isExcluded(dir.absolutePath, exclusions)) continue
                val contents = try {
                    dir.listFiles()
                } catch (_: SecurityException) {
                    null
                } ?: continue
                if (contents.isEmpty()) {
                    results.add(junkEntry("Empty: ${dir.name}", dir.absolutePath, 0L, "empty_dir", true))
                }
            }
        }

        return results.sortedByDescending { (it["sizeBytes"] as Long) }
    }

    private fun junkEntry(name: String, path: String, sizeBytes: Long, rule: String, safe: Boolean): Map<String, Any> {
        val ruleInfo = SystemCleanerRuleCatalog.info(rule)
        val conservativeSafe = safe && !ruleInfo.reviewRequired
        return mapOf(
            "name" to name,
            "path" to path,
            "sizeBytes" to sizeBytes,
            "rule" to rule,
            "ruleId" to if (rule.startsWith("custom:")) "custom" else rule,
            "ruleTitle" to ruleInfo.title,
            "explanation" to ruleInfo.explanation,
            "provenance" to ruleInfo.provenance,
            "catalogVersion" to SystemCleanerRuleCatalog.VERSION,
            "reviewRequired" to ruleInfo.reviewRequired,
            "safe" to conservativeSafe
        )
    }

    private fun loadInstalledVersionCodes(): Map<String, Long> {
        val pm = context.packageManager
        val pkgs = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getInstalledPackages(PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.getInstalledPackages(0)
            }
        } catch (_: Exception) {
            emptyList()
        }
        return pkgs.associate { info ->
            val ver = info.longVersionCode
            info.packageName to ver
        }
    }

    private fun inspectApkRedundancy(apkFile: File, installedVersions: Map<String, Long>, isOlderThanWeek: Boolean): String? {
        return try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getPackageArchiveInfo(apkFile.absolutePath, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getPackageArchiveInfo(apkFile.absolutePath, 0)
            }
            if (info != null) {
                val archiveVer = info.longVersionCode
                val installedVer = installedVersions[info.packageName]
                when {
                    installedVer != null && archiveVer < installedVer -> "older than installed"
                    installedVer != null && archiveVer == installedVer -> "already installed"
                    isOlderThanWeek -> "installer >7d old"
                    else -> null
                }
            } else if (isOlderThanWeek) {
                "unreadable >7d old"
            } else {
                null
            }
        } catch (_: Exception) {
            if (isOlderThanWeek) "unreadable >7d old" else null
        }
    }

    private data class CustomRule(
        val name: String,
        val extensions: Set<String>,
        val nameContains: String,
        val namePattern: String,
        val namePatternMode: String,
        val targetType: String,
        val minSizeBytes: Long,
        val minAgeDays: Int
    ) {
        fun matches(file: File, size: Long, ageMs: Long): Boolean {
            if (targetType == "folders" && !file.isDirectory) return false
            if (targetType == "files" && file.isDirectory) return false
            if (size < minSizeBytes) return false
            if (minAgeDays > 0 && ageMs < minAgeDays * 24L * 60L * 60L * 1000L) return false
            val extOk = extensions.isEmpty() || file.extension.lowercase() in extensions
            val nameOk = nameContains.isEmpty() || file.name.lowercase().contains(nameContains)
            val patternOk = when (namePatternMode) {
                "regex" -> runCatching { Regex(namePattern, RegexOption.IGNORE_CASE).containsMatchIn(file.name) }.getOrDefault(false)
                "glob" -> runCatching {
                    val regex = buildString {
                        append('^')
                        namePattern.forEach { char ->
                            when (char) {
                                '*' -> append(".*")
                                '?' -> append('.')
                                else -> append(Regex.escape(char.toString()))
                            }
                        }
                        append('$')
                    }
                    Regex(regex, RegexOption.IGNORE_CASE).matches(file.name)
                }.getOrDefault(false)
                else -> namePattern.isEmpty() || file.name.contains(namePattern, ignoreCase = true)
            }
            return (extensions.isNotEmpty() || nameContains.isNotEmpty() || namePattern.isNotEmpty()) && extOk && nameOk && patternOk
        }

        companion object {
            fun fromMap(map: Map<String, Any>): CustomRule? {
                val enabled = (map["enabled"] as? Boolean) ?: true
                if (!enabled) return null
                val name = (map["name"] as? String)?.trim().orEmpty().ifEmpty { "Custom rule" }
                val exts = (map["extensions"] as? List<*>)
                    ?.mapNotNull { (it as? String)?.trim()?.lowercase()?.trimStart('.') }
                    ?.filter { it.isNotEmpty() }
                    ?.toSet() ?: emptySet()
                val contains = (map["nameContains"] as? String)?.trim()?.lowercase().orEmpty()
                val pattern = (map["namePattern"] as? String)?.trim().orEmpty().take(128)
                val patternMode = (map["namePatternMode"] as? String)?.lowercase()
                    ?.takeIf { it in setOf("contains", "glob", "regex") } ?: "contains"
                val targetType = (map["targetType"] as? String)?.lowercase()
                    ?.takeIf { it in setOf("files", "folders", "both") } ?: "files"
                val minSize = ((map["minSizeBytes"] as? Number) ?: 0L).toLong().coerceAtLeast(0L)
                val minAge = ((map["minAgeDays"] as? Number) ?: 0).toInt().coerceAtLeast(0)
                if (exts.isEmpty() && contains.isEmpty() && pattern.isEmpty()) return null
                if (patternMode == "regex" && pattern.isNotEmpty() && runCatching { Regex(pattern) }.isFailure) return null
                return CustomRule(name, exts, contains, pattern, patternMode, targetType, minSize, minAge)
            }
        }
    }

    // -------------------------------------------------------------------------
    // 3. AppCleaner: StorageStatsManager + Shizuku Android/data/<pkg>/cache
    // -------------------------------------------------------------------------
    private fun scanAppCaches(exclusions: List<String>): Map<String, Any> {
        val scanStartMs = System.currentTimeMillis()
        val entries = mutableMapOf<String, MutableMap<String, Any>>()
        val hasUsage = PrivilegedOps.hasUsageStatsPermission(context)
        val pm = context.packageManager

        if (hasUsage) {
            val statsManager = context.getSystemService(Context.STORAGE_STATS_SERVICE) as StorageStatsManager
            val packages = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.getInstalledApplications(PackageManager.ApplicationInfoFlags.of(0))
                } else {
                    @Suppress("DEPRECATION")
                    pm.getInstalledApplications(0)
                }
            } catch (_: Exception) {
                emptyList()
            }
            val totalPackages = packages.size
            var lastProgressAt = 0L
            emitAppCacheProgress("checking", 0, totalPackages, scanStartMs)
            for ((index, app) in packages.withIndex()) {
                if (!PathSafety.isExcluded(app.packageName, exclusions)) {
                    try {
                        val stats = statsManager.queryStatsForPackage(
                            StorageManager.UUID_DEFAULT,
                            app.packageName,
                            Process.myUserHandle()
                        )
                        if (stats.cacheBytes > 0L) {
                            entries[app.packageName] = mutableMapOf(
                                "packageName" to app.packageName,
                                "appLabel" to pm.getApplicationLabel(app).toString(),
                                "cacheBytes" to stats.cacheBytes,
                                "dataBytes" to stats.dataBytes,
                                "cleanablePath" to "",
                                "source" to "storage_stats"
                            )
                        }
                    } catch (_: Exception) {
                        // Protected/system package
                    }
                }
                val checkedPackages = index + 1
                val now = System.currentTimeMillis()
                if (checkedPackages == totalPackages || checkedPackages % 8 == 0 || now - lastProgressAt >= 300L) {
                    emitAppCacheProgress("checking", checkedPackages, totalPackages, scanStartMs)
                    lastProgressAt = now
                }
            }
        }

        // Enhance with Shizuku Android/data/<pkg>/cache paths (cleanable without root!).
        var shizukuUsed = false
        val service = shizukuOps.ensureService()
        if (service != null) {
            emitAppCacheProgress("shizuku", 1, 1, scanStartMs)
            shizukuUsed = true
            try {
                val json = JSONArray(service.scanAndroidDataCaches(JSONArray(exclusions).toString()))
                for (i in 0 until json.length()) {
                    val obj = json.optJSONObject(i) ?: continue
                    val pkg = obj.optString("packageName")
                    val path = obj.optString("path")
                    val sz = obj.optLong("sizeBytes", 0L)
                    if (pkg.isEmpty() || sz <= 0L) continue
                    val pathsJson = obj.optJSONArray("paths")
                    val cachePaths = if (pathsJson == null) {
                        listOf(path).filter { it.isNotEmpty() }
                    } else {
                        (0 until pathsJson.length())
                            .map { pathsJson.optString(it) }
                            .filter { it.isNotEmpty() }
                            .distinct()
                    }
                    val existing = entries[pkg]
                    if (existing != null) {
                        val mergedPaths = ((existing["cleanablePaths"] as? List<*>)
                            ?.filterIsInstance<String>() ?: emptyList()) + cachePaths
                        existing["cleanablePaths"] = mergedPaths.distinct()
                        existing["cleanablePath"] = mergedPaths.firstOrNull() ?: path
                        existing["cleanableBytes"] =
                            ((existing["cleanableBytes"] as? Long) ?: 0L) + sz
                        existing["source"] = "storage_stats+shizuku"
                    } else {
                        val label = try {
                            pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
                        } catch (_: Exception) {
                            pkg
                        }
                        entries[pkg] = mutableMapOf(
                            "packageName" to pkg,
                            "appLabel" to label,
                            "cacheBytes" to sz,
                            "dataBytes" to 0L,
                            "cleanablePath" to (cachePaths.firstOrNull() ?: path),
                            "cleanablePaths" to cachePaths,
                            "cleanableBytes" to sz,
                            "source" to "shizuku"
                        )
                    }
                }
            } catch (_: Throwable) {
                // Keep StorageStatsManager results if Shizuku disconnects
            }
        }

        val sorted = entries.values
            .sortedByDescending { (it["cacheBytes"] as Long) }

        emitAppCacheProgress("done", 0, 0, scanStartMs)

        return mapOf(
            "needsPermission" to (!hasUsage && !shizukuUsed),
            "permission" to "PACKAGE_USAGE_STATS",
            "shizukuUsed" to shizukuUsed,
            "entries" to sorted
        )
    }

    // -------------------------------------------------------------------------
    // 4. CorpseFinder: Strict package regex + Shizuku Android/data & obb
    // -------------------------------------------------------------------------
    private fun scanCorpseFolders(exclusions: List<String>): Map<String, Any> {
        val installedPackages = loadInstalledVersionCodes().keys
        if (installedPackages.isEmpty()) {
            return mapOf(
                "scopedStorageRestricted" to true,
                "installedPackageListUnavailable" to true,
                "shizukuUsed" to false,
                "folders" to emptyList<Map<String, Any>>()
            )
        }
        val installed = installedPackages.map { it.lowercase() }.toMutableSet()
        // Include packages visible in other/work profiles so they aren't falsely flagged.
        try {
            val um = context.getSystemService(Context.USER_SERVICE) as UserManager
            val la = context.getSystemService(Context.LAUNCHER_APPS_SERVICE) as LauncherApps
            for (profile in um.userProfiles) {
                for (actInfo in la.getActivityList(null, profile)) {
                    installed.add(actInfo.applicationInfo.packageName.lowercase())
                }
            }
        } catch (_: Throwable) {
            // Non-fatal on restricted multi-user configs
        }
        val foundByPath = linkedMapOf<String, Map<String, Any>>()
        var restricted = false
        var shizukuUsed = false

        // First try Shizuku (unlocks Android/data & Android/obb on Android 13â€“16 without root!).
        val service = shizukuOps.ensureService()
        if (service != null) {
            shizukuUsed = true
            try {
                val arr = JSONArray(
                    service.scanOrphanedAndroidDirs(
                        JSONArray(installed.toList()).toString(),
                        JSONArray(exclusions).toString()
                    )
                )
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val p = obj.optString("path")
                    if (p.isEmpty()) continue
                    val assessment = CorpseConfidence.assess(p, "shizuku")
                    foundByPath[PathSafety.normalizePath(p)] = mapOf(
                        "name" to obj.optString("name"),
                        "packageName" to obj.optString("name"),
                        "path" to p,
                        "sizeBytes" to obj.optLong("sizeBytes", 0L),
                        "source" to "shizuku",
                        "confidence" to assessment.level,
                        "confidenceReason" to assessment.reason
                    )
                }
            } catch (_: Throwable) {
                restricted = true
            }
        }

        // Standard API fallback / Android/media scan.
        val root = Environment.getExternalStorageDirectory()
        val directScanRoots = listOf(root) + mountedRemovableRoots()
        for (scanRoot in directScanRoots) {
            for (sub in listOf("Android/media", "Android/data", "Android/obb")) {
                val parent = File(scanRoot, sub)
                val children = try {
                    parent.listFiles()
                } catch (_: SecurityException) {
                    restricted = true
                    null
                }
                if (children == null) {
                    if (!shizukuUsed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && sub != "Android/media") {
                        restricted = true
                    }
                    continue
                }
                for (dir in children) {
                    if (!dir.isDirectory || PathSafety.isSymlink(dir)) continue
                    val name = dir.name
                    // Strict package regex prevents false positives on dotfiles/user folders.
                    if (!PathSafety.isLikelyPackageName(name)) continue
                    if (PathSafety.isProtectedCorpseName(name)) continue
                    if (installed.contains(name.lowercase())) continue
                    val canon = PathSafety.normalizePath(dir.absolutePath)
                    if (foundByPath.containsKey(canon) || PathSafety.isExcluded(canon, exclusions)) continue
                    val assessment = CorpseConfidence.assess(dir.absolutePath, "standard")
                    foundByPath[canon] = mapOf(
                        "name" to name,
                        "packageName" to name,
                        "path" to dir.absolutePath,
                        "sizeBytes" to PathSafety.safeDirSize(dir),
                        "source" to "standard",
                        "confidence" to assessment.level,
                        "confidenceReason" to assessment.reason
                    )
                }
            }
        }

        return mapOf(
            "scopedStorageRestricted" to (restricted && !shizukuUsed),
            "shizukuUsed" to shizukuUsed,
            "folders" to foundByPath.values.sortedByDescending { (it["sizeBytes"] as Long) }
        )
    }

    // -------------------------------------------------------------------------
    // 5. Deduplicator: 3-stage exact SHA-256 + perceptual dHash similar photos
    // -------------------------------------------------------------------------
    private fun scanDuplicates(exclusions: List<String>, minSizeBytes: Long): List<Map<String, Any>> {
        dedupCancelled.set(false)
        val startMs = System.currentTimeMillis()
        emitDedupProgress("discovering", 0, -1, startMs)

        val bySize = mutableMapOf<Long, MutableList<File>>()
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(MediaStore.MediaColumns.DATA, MediaStore.MediaColumns.SIZE)
        var discovered = 0

        try {
            context.contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
                val dataIdx = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                val sizeIdx = cursor.getColumnIndex(MediaStore.MediaColumns.SIZE)
                while (cursor.moveToNext()) {
                    if (dedupCancelled.get()) {
                        emitDedupProgress("cancelled", discovered, -1, startMs, cancelled = true)
                        return emptyList()
                    }
                    if (dataIdx < 0 || sizeIdx < 0) continue
                    val path = cursor.getString(dataIdx) ?: continue
                    val size = cursor.getLong(sizeIdx)
                    discovered++
                    if (discovered % 100 == 0) {
                        emitDedupProgress("discovering", discovered, -1, startMs)
                    }
                    if (size < minSizeBytes || PathSafety.isExcluded(path, exclusions)) continue
                    val file = File(path)
                    if (file.isFile && !PathSafety.isSymlink(file) && file.canRead()) {
                        bySize.getOrPut(size) { mutableListOf() }.add(file)
                    }
                }
            }
        } catch (_: SecurityException) {
            emitDedupProgress("done", 0, 0, startMs)
            return emptyList()
        }

        val partialCandidates = bySize.entries.filter { it.value.size >= 2 }
        val partialTotal = partialCandidates.sumOf { it.value.size }
        var partialDone = 0
        emitDedupProgress("quick_hash", 0, partialTotal, startMs)

        val byPartial = mutableMapOf<String, MutableList<File>>()
        for ((size, files) in partialCandidates) {
            for (file in files) {
                if (dedupCancelled.get()) {
                    emitDedupProgress("cancelled", partialDone, partialTotal, startMs, cancelled = true)
                    return emptyList()
                }
                val partial = sha256Partial(file, size, dedupCancelled)
                if (dedupCancelled.get()) {
                    emitDedupProgress("cancelled", partialDone, partialTotal, startMs, cancelled = true)
                    return emptyList()
                }
                partialDone++
                if (partialDone % 10 == 0 || partialDone == partialTotal) {
                    emitDedupProgress("quick_hash", partialDone, partialTotal, startMs)
                }
                if (partial != null) {
                    byPartial.getOrPut("$size:$partial") { mutableListOf() }.add(file)
                }
            }
        }

        val fullCandidates = byPartial.entries.filter { it.value.size >= 2 }
        val fullTotal = fullCandidates.sumOf { it.value.size }
        var fullDone = 0
        emitDedupProgress("full_hash", 0, fullTotal, startMs)

        val byFull = mutableMapOf<String, MutableList<String>>()
        for ((_, files) in fullCandidates) {
            for (file in files) {
                if (dedupCancelled.get()) {
                    emitDedupProgress("cancelled", fullDone, fullTotal, startMs, cancelled = true)
                    return emptyList()
                }
                val full = sha256Full(file, dedupCancelled)
                if (dedupCancelled.get()) {
                    emitDedupProgress("cancelled", fullDone, fullTotal, startMs, cancelled = true)
                    return emptyList()
                }
                fullDone++
                emitDedupProgress("full_hash", fullDone, fullTotal, startMs)
                if (full != null) {
                    byFull.getOrPut(full) { mutableListOf() }.add(file.absolutePath)
                }
            }
        }

        emitDedupProgress("grouping", fullDone, fullTotal, startMs)
        val result = byFull.entries
            .filter { it.value.size >= 2 }
            .map { (hash, paths) ->
                val sortedPaths = paths.sortedBy { File(it).lastModified() }
                val firstFile = File(sortedPaths.first())
                val size = firstFile.length()
                val fileMeta = sortedPaths.associateWith { p ->
                    val f = File(p)
                    mapOf(
                        "sizeBytes" to f.length(),
                        "lastModifiedMs" to f.lastModified()
                    )
                }
                mapOf(
                    "hash" to hash.take(16),
                    "sizeBytes" to size,
                    "paths" to sortedPaths,
                    "isSimilar" to false,
                    "fileMeta" to fileMeta
                )
            }
            .sortedByDescending { (it["sizeBytes"] as Long) * ((it["paths"] as List<*>).size - 1) }
        emitDedupProgress("done", fullTotal, fullTotal, startMs)
        return result
    }

    /**
     * Perceptual 64-bit difference hash (dHash) similarity finder for photos.
     * Human review is always recommended before deleting visually similar shots.
     */
    private fun scanSimilarPhotos(exclusions: List<String>, maxDistance: Int): List<Map<String, Any>> {
        dedupCancelled.set(false)
        val startMs = System.currentTimeMillis()
        emitDedupProgress("discovering", 0, -1, startMs)
        val hashed = mutableListOf<Triple<String, Long, Long>>() // path, size, dhash
        val uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val proj = arrayOf(MediaStore.MediaColumns.DATA, MediaStore.MediaColumns.SIZE)
        try {
            context.contentResolver.query(uri, proj, null, null, "${MediaStore.MediaColumns.DATE_MODIFIED} DESC")?.use { c ->
                val total = c.count
                emitDedupProgress("discovering", 0, total, startMs)
                val dataIdx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                val sizeIdx = c.getColumnIndex(MediaStore.MediaColumns.SIZE)
                var visited = 0
                while (c.moveToNext()) {
                    if (dedupCancelled.get()) {
                        emitDedupProgress("cancelled", visited, total, startMs, cancelled = true)
                        return emptyList()
                    }
                    visited++
                    val path = (if (dataIdx >= 0) c.getString(dataIdx) else null) ?: continue
                    val size = if (sizeIdx >= 0) c.getLong(sizeIdx) else 0L
                    if (size <= 0L || PathSafety.isExcluded(path, exclusions)) continue
                    val file = File(path)
                    if (!file.isFile || PathSafety.isSymlink(file)) continue
                    val dh = computeDHash(file) ?: continue
                    hashed.add(Triple(file.absolutePath, size, dh))
                    if (visited % 10 == 0) {
                        emitDedupProgress("quick_hash", visited, total, startMs)
                    }
                }
            }
        } catch (_: SecurityException) {
            emitDedupProgress("done", 0, 0, startMs)
            return emptyList()
        }

        val groupedIndices = SimilarPhotoGrouping.groupIndices(
            hashes = hashed.map { it.third },
            maxDistance = maxDistance,
            isCancelled = { dedupCancelled.get() },
            onProgress = { done -> emitDedupProgress("grouping", done, hashed.size * 2, startMs) }
        ) ?: run {
            emitDedupProgress("cancelled", 0, hashed.size * 2, startMs, cancelled = true)
            return emptyList()
        }
        val groups = mutableListOf<Map<String, Any>>()
        for (indices in groupedIndices) {
            if (dedupCancelled.get()) {
                emitDedupProgress("cancelled", groups.size, groupedIndices.size, startMs, cancelled = true)
                return emptyList()
            }
            val groupPaths = indices.map { hashed[it].first }
            val fileMeta = groupPaths.associateWith { path ->
                val file = File(path)
                mapOf(
                    "sizeBytes" to file.length(),
                    "lastModifiedMs" to file.lastModified()
                )
            }
            groups.add(
                mapOf(
                    "hash" to java.lang.Long.toHexString(hashed[indices.first()].third),
                    "sizeBytes" to indices.minOf { hashed[it].second },
                    "paths" to groupPaths,
                    "isSimilar" to true,
                    "fileMeta" to fileMeta
                )
            )
        }
        emitDedupProgress("done", hashed.size, hashed.size, startMs)
        return groups
    }

    private fun computeDHash(file: File): Long? {
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            val sample = (maxOf(bounds.outWidth, bounds.outHeight) / 64).coerceAtLeast(1)
            val decoded = BitmapFactory.decodeFile(
                file.absolutePath,
                BitmapFactory.Options().apply { inSampleSize = sample }
            ) ?: return null
            val scaled = decoded.scale(9, 8)
            if (scaled != decoded) decoded.recycle()
            var hash = 0L
            for (y in 0 until 8) {
                for (x in 0 until 8) {
                    val left = luminance(scaled[x, y])
                    val right = luminance(scaled[x + 1, y])
                    hash = (hash shl 1) or (if (left < right) 1L else 0L)
                }
            }
            scaled.recycle()
            hash
        } catch (_: Throwable) {
            null
        }
    }

    private fun luminance(color: Int): Int {
        return (Color.red(color) * 299 + Color.green(color) * 587 + Color.blue(color) * 114) / 1000
    }

    private fun sha256Partial(
        file: File,
        size: Long,
        cancelFlag: AtomicBoolean? = null
    ): String? {
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            val chunk = 65536
            val buffer = ByteArray(chunk)
            RandomAccessFile(file, "r").use { raf ->
                if (cancelFlag?.get() == true) return null
                val headRead = raf.read(buffer)
                if (headRead > 0) digest.update(buffer, 0, headRead)
                if (size > chunk * 2L) {
                    if (cancelFlag?.get() == true) return null
                    raf.seek(size - chunk)
                    val tailRead = raf.read(buffer)
                    if (tailRead > 0) digest.update(buffer, 0, tailRead)
                }
            }
            if (cancelFlag?.get() == true) return null
            digest.digest().joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
        }
    }

    private fun sha256Full(file: File, cancelFlag: AtomicBoolean? = null): String? {
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            val buffer = ByteArray(65536)
            FileInputStream(file).use { input ->
                var read = input.read(buffer)
                while (read > 0) {
                    if (cancelFlag?.get() == true) return null
                    digest.update(buffer, 0, read)
                    read = input.read(buffer)
                }
            }
            if (cancelFlag?.get() == true) return null
            digest.digest().joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
        }
    }

    // -------------------------------------------------------------------------
    // 6. AppControl: Inventory, Android 15+ archiving, uninstall, export, force-stop
    // -------------------------------------------------------------------------
    private fun getInstalledAppIcon(packageName: String): ByteArray? {
        if (packageName.isBlank()) return null
        return try {
            val drawable = context.packageManager.getApplicationIcon(packageName)
            val bitmap = createBitmap(96, 96, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            ByteArrayOutputStream().use { output ->
                if (!bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)) null
                else output.toByteArray()
            }.also { bitmap.recycle() }
        } catch (_: Exception) {
            null
        }
    }

    private fun getContentUriPreview(uriString: String): ByteArray? {
        if (uriString.isBlank()) return null
        return try {
            val uri = Uri.parse(uriString)
            val bounds = context.contentResolver.openInputStream(uri)?.use { input ->
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeStream(input, null, bounds)
                bounds
            } ?: return null
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            while (bounds.outWidth / sample > 320 || bounds.outHeight / sample > 320) {
                sample *= 2
            }
            context.contentResolver.openInputStream(uri)?.use { input ->
                val bitmap = BitmapFactory.decodeStream(
                    input,
                    null,
                    BitmapFactory.Options().apply { inSampleSize = sample },
                ) ?: return null
                ByteArrayOutputStream().use { output ->
                    if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 82, output)) null
                    else output.toByteArray()
                }.also { bitmap.recycle() }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun scanInstalledApps(): List<Map<String, Any>> {
        val startMs = android.os.SystemClock.elapsedRealtime()
        val pm = context.packageManager
        val hasUsage = PrivilegedOps.hasUsageStatsPermission(context)
        val statsManager = if (hasUsage) context.getSystemService(Context.STORAGE_STATS_SERVICE) as StorageStatsManager else null
        val usageMap = mutableMapOf<String, Long>()
        if (hasUsage) {
            try {
                val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
                val now = System.currentTimeMillis()
                val stats = usm.queryUsageStats(UsageStatsManager.INTERVAL_YEARLY, now - 365L * 86_400_000L, now)
                for (u in stats) {
                    val prev = usageMap[u.packageName] ?: 0L
                    if (u.lastTimeUsed > prev) usageMap[u.packageName] = u.lastTimeUsed
                }
            } catch (_: Exception) {
                // Ignore if unavailable
            }
        }

        val packages = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledPackages(PackageManager.PackageInfoFlags.of(PackageManager.MATCH_DISABLED_COMPONENTS.toLong()))
        } else {
            @Suppress("DEPRECATION")
            pm.getInstalledPackages(PackageManager.MATCH_DISABLED_COMPONENTS)
        }

        val out = mutableListOf<Map<String, Any>>()
        for (info in packages) {
            val appInfo = info.applicationInfo ?: continue
            val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            val label = try {
                pm.getApplicationLabel(appInfo).toString()
            } catch (_: Exception) {
                info.packageName
            }
            var appBytes = 0L
            var dataBytes = 0L
            var cacheBytes = 0L
            if (statsManager != null) {
                try {
                    val st = statsManager.queryStatsForPackage(
                        StorageManager.UUID_DEFAULT,
                        info.packageName,
                        Process.myUserHandle()
                    )
                    appBytes = st.appBytes
                    dataBytes = st.dataBytes
                    cacheBytes = st.cacheBytes
                } catch (_: Exception) {
                    // Protected package
                }
            }
            val apkSize = try { File(appInfo.sourceDir).length() } catch (_: Exception) { 0L }
            // On Android 15+, getArchivedPackage() returns non-null for normal installed apps on
            // some OEM builds (e.g. ColorOS/Oplus). Check for an actually missing base APK / archived
            // flag instead to avoid false-positive ARCHIVED badges and slow per-app IPC.
            val isArchived = if (Build.VERSION.SDK_INT >= 35) {
                apkSize == 0L && try {
                    appInfo.sourceDir.isNullOrBlank() || !File(appInfo.sourceDir).exists()
                } catch (_: Throwable) {
                    false
                }
            } else {
                false
            }
            out.add(
                mapOf(
                    "packageName" to info.packageName,
                    "appLabel" to label,
                    "versionName" to (info.versionName ?: ""),
                    "isSystem" to isSystem,
                    "isEnabled" to appInfo.enabled,
                    "isArchived" to isArchived,
                    "appBytes" to appBytes,
                    "dataBytes" to dataBytes,
                    "cacheBytes" to cacheBytes,
                    "lastTimeUsedMs" to (usageMap[info.packageName] ?: 0L),
                    "apkSizeBytes" to apkSize
                )
            )
        }
        val elapsedMs = android.os.SystemClock.elapsedRealtime() - startMs
        Log.i("TuyaAppControl", "scanInstalledApps loaded ${out.size} apps in ${elapsedMs}ms (usage=$hasUsage)")
        return out.sortedWith(
            compareBy<Map<String, Any>> { it["isSystem"] as Boolean }
                .thenByDescending {
                    val total = (it["appBytes"] as Long) + (it["dataBytes"] as Long)
                    if (total > 0L) total else (it["apkSizeBytes"] as Long)
                }
        )
    }

    /**
     * Silently trims internal app caches via Shizuku (`pm trim-caches 99999G`) without root.
     * Measures StatFs free bytes before/after to report actual space reclaimed.
     */
    private fun trimAllCaches(): Map<String, Any> {
        val service = shizukuOps.ensureService()
            ?: return mapOf(
                "ok" to false,
                "needsShizuku" to true,
                "freedBytes" to 0L,
                "message" to "Start and authorize Shizuku to trim internal app caches without root."
            )
        val primaryPath = Environment.getExternalStorageDirectory().absolutePath
        val beforeFree = try { StatFs(primaryPath).availableBytes } catch (_: Exception) { 0L }
        val ok = try {
            service.trimAllCaches()
        } catch (_: Throwable) {
            false
        }
        val afterFree = try { StatFs(primaryPath).availableBytes } catch (_: Exception) { beforeFree }
        val freed = (afterFree - beforeFree).coerceAtLeast(0L)
        if (ok) {
            TuyaHomeWidgetProvider.updateAll(context)
        }
        return mapOf(
            "ok" to ok,
            "needsShizuku" to false,
            "freedBytes" to freed,
            "message" to if (ok) {
                "Cache trim command finished. Temporary caches were requested to be trimmed; offline cached media may re-download."
            } else {
                "pm trim-caches was rejected by this Android build."
            }
        )
    }

    private fun forceStopApp(packageName: String): Map<String, Any> {
        if (!PathSafety.isLikelyPackageName(packageName)) {
            return mapOf("ok" to false, "message" to "Invalid package name")
        }
        val service = shizukuOps.ensureService()
        if (service != null) {
            val ok = try {
                service.forceStopPackage(packageName)
            } catch (_: Throwable) {
                false
            }
            if (ok) return mapOf("ok" to true, "mode" to "shizuku")
        }
        // Graceful fallback: open system App Info screen so user can tap Force Stop safely.
        mainHandler.post {
            startSettingsIntent(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, "package:$packageName".toUri())
            )
        }
        return mapOf("ok" to false, "mode" to "settings_opened", "message" to "Opened App Info (grant Shizuku for direct force-stop).")
    }

    private fun setUserAppEnabled(packageName: String, enabled: Boolean): Map<String, Any> {
        if (!PathSafety.isLikelyPackageName(packageName) || packageName == context.packageName) {
            return mapOf("ok" to false, "message" to "This package cannot be changed.")
        }
        val info = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getApplicationInfo(
                    packageName,
                    PackageManager.ApplicationInfoFlags.of(PackageManager.MATCH_DISABLED_COMPONENTS.toLong())
                )
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getApplicationInfo(packageName, PackageManager.MATCH_DISABLED_COMPONENTS)
            }
        } catch (_: Exception) {
            return mapOf("ok" to false, "message" to "That app is no longer installed.")
        }
        val isSystemApp = (info.flags and ApplicationInfo.FLAG_SYSTEM) != 0
        if (isSystemApp) {
            return mapOf("ok" to false, "message" to "System apps cannot be disabled here.")
        }
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val homePackage = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.resolveActivity(
                    homeIntent,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
                )?.activityInfo?.packageName
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.resolveActivity(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
                    ?.activityInfo?.packageName
            }
        } catch (_: Exception) {
            null
        }
        val defaultKeyboardPackage = android.provider.Settings.Secure.getString(
            context.contentResolver,
            android.provider.Settings.Secure.DEFAULT_INPUT_METHOD
        )?.substringBefore('/')
        val userId = android.os.Process.myUid() / 100_000
        if (!UserAppControlPolicy.isAllowedTarget(
                packageName = packageName,
                ownPackageName = context.packageName,
                isSystemApp = isSystemApp,
                userId = userId,
                protectedPackages = listOfNotNull(homePackage, defaultKeyboardPackage).toSet()
            )
        ) {
            return mapOf("ok" to false, "message" to "Your current launcher and keyboard are protected.")
        }
        val service = shizukuOps.ensureService()
            ?: return mapOf("ok" to false, "message" to "Start and authorize Shizuku in Advanced Access.")
        val ok = try {
            service.setUserAppEnabled(packageName, enabled, userId)
        } catch (_: Throwable) {
            false
        }
        return if (ok) {
            mapOf("ok" to true, "message" to if (enabled) "App enabled." else "App disabled for this Android user.")
        } else {
            mapOf("ok" to false, "message" to "Android did not change this app. Check Shizuku access and try again.")
        }
    }

    private fun uninstallApp(packageName: String) {
        if (!PathSafety.isLikelyPackageName(packageName)) return
        val intent = Intent(Intent.ACTION_DELETE, "package:$packageName".toUri())
        startSettingsIntent(intent)
    }

    private fun exportApk(packageName: String, result: MethodChannel.Result) {
        if (!PathSafety.isLikelyPackageName(packageName)) {
            result.success(false)
            return
        }
        val appInfo = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getApplicationInfo(packageName, PackageManager.ApplicationInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getApplicationInfo(packageName, 0)
            }
        } catch (_: Exception) {
            result.success(false)
            return
        }
        val src = File(appInfo.sourceDir)
        if (!src.isFile || !src.canRead()) {
            result.success(false)
            return
        }
        val act = activity
        if (act != null) {
            pendingExportApkFile = src
            pendingExportApkResult = result
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/vnd.android.package-archive"
                putExtra(Intent.EXTRA_TITLE, "$packageName.apk")
            }
            @Suppress("DEPRECATION")
            act.startActivityForResult(intent, REQ_EXPORT_APK)
        } else {
            // Fallback: copy to cache and share via FileProvider
            try {
                val dir = File(context.cacheDir, "apk_exports").apply { mkdirs() }
                val dst = File(dir, "$packageName.apk")
                FileInputStream(src).use { input -> FileOutputStream(dst).use { output -> input.copyTo(output) } }
                val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", dst)
                val share = Intent(Intent.ACTION_SEND).apply {
                    type = "application/vnd.android.package-archive"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(Intent.createChooser(share, "Export APK").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                result.success(true)
            } catch (_: Throwable) {
                result.success(false)
            }
        }
    }

    // -------------------------------------------------------------------------
    // 7. Media Squeeze: EXIF-preserving compression + history + atomic swap
    // -------------------------------------------------------------------------
    private fun listLargeImages(minSizeBytes: Long, exclusions: List<String>): List<Map<String, Any>> {
        val out = mutableListOf<Map<String, Any>>()
        val uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val proj = arrayOf(
            MediaStore.MediaColumns.DATA,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_MODIFIED
        )
        try {
            context.contentResolver.query(uri, proj, null, null, "${MediaStore.MediaColumns.SIZE} DESC")?.use { c ->
                val dataIdx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                val nameIdx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                val sizeIdx = c.getColumnIndex(MediaStore.MediaColumns.SIZE)
                val modIdx = c.getColumnIndex(MediaStore.MediaColumns.DATE_MODIFIED)
                while (c.moveToNext()) {
                    val path = (if (dataIdx >= 0) c.getString(dataIdx) else null) ?: continue
                    val size = if (sizeIdx >= 0) c.getLong(sizeIdx) else 0L
                    if (size < minSizeBytes || PathSafety.isExcluded(path, exclusions)) continue
                    val file = File(path)
                    if (!file.isFile || PathSafety.isSymlink(file)) continue
                    out.add(
                        mapOf(
                            "name" to ((if (nameIdx >= 0) c.getString(nameIdx) else null) ?: file.name),
                            "path" to path,
                            "sizeBytes" to size,
                            "modifiedMs" to ((if (modIdx >= 0) c.getLong(modIdx) else 0L) * 1000L)
                        )
                    )
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        }
        return out
    }

    private fun squeezeImage(
        path: String,
        quality: Int,
        maxDimension: Int,
        useWebP: Boolean,
        useHeic: Boolean,
        replaceOriginal: Boolean,
        minSavingsPercent: Int
    ): Map<String, Any> {
        val source = File(path)
        if (!source.isFile || PathSafety.isSymlink(source) || !source.canRead()) {
            return mapOf("success" to false, "reason" to "Source file not accessible")
        }
        val sourceHash = sha256Full(source)
        if (sourceHash != null && squeezeHistoryPrefs.contains(sourceHash)) {
            return mapOf(
                "success" to false,
                "reason" to "Already compressed previously (skipped by history)",
                "originalBytes" to source.length(),
                "compressedBytes" to source.length()
            )
        }

        val originalBytes = source.length()
        val useHeicSafe = useHeic
        if (replaceOriginal && useHeicSafe) {
            return mapOf(
                "success" to false,
                "reason" to "Moving originals is disabled for HEIC because metadata preservation varies by Android build. Save a copy instead.",
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L
            )
        }

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.absolutePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            return mapOf(
                "success" to false,
                "reason" to "Could not read image dimensions",
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L
            )
        }
        var sampleSize = 1
        if (maxDimension > 0) {
            val maxSide = maxOf(bounds.outWidth, bounds.outHeight)
            while (maxSide / (sampleSize * 2) >= maxDimension) {
                sampleSize *= 2
            }
        }
        val runtime = Runtime.getRuntime()
        val availableHeapBytes =
            (runtime.maxMemory() - (runtime.totalMemory() - runtime.freeMemory())).coerceAtLeast(0L)
        if (!SqueezeMemoryPolicy.fitsAvailableHeap(
                bounds.outWidth,
                bounds.outHeight,
                sampleSize,
                maxDimension,
                availableHeapBytes
            )
        ) {
            return mapOf(
                "success" to false,
                "reason" to "This photo is too large to compress safely at the selected resolution. Choose a smaller output size and try again.",
                "originalBytes" to source.length(),
                "compressedBytes" to 0L,
                "originalWidth" to bounds.outWidth,
                "originalHeight" to bounds.outHeight
            )
        }
        val decoded = try {
            BitmapFactory.decodeFile(
                source.absolutePath,
                BitmapFactory.Options().apply { inSampleSize = sampleSize }
            )
        } catch (_: OutOfMemoryError) {
            return mapOf(
                "success" to false,
                "reason" to "Photo is too large to decode in memory at this resolution.",
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L
            )
        } ?: return mapOf("success" to false, "reason" to "Could not decode image")

        val bitmap = if (maxDimension > 0 && maxOf(decoded.width, decoded.height) > maxDimension) {
            val ratio = maxDimension.toFloat() / maxOf(decoded.width, decoded.height).toFloat()
            val targetW = (decoded.width * ratio).toInt().coerceAtLeast(1)
            val targetH = (decoded.height * ratio).toInt().coerceAtLeast(1)
            try {
                val scaled = decoded.scale(targetW, targetH)
                if (scaled !== decoded) decoded.recycle()
                scaled
            } catch (_: OutOfMemoryError) {
                decoded
            }
        } else {
            decoded
        }

        val ext = when {
            useHeicSafe -> "heic"
            useWebP -> "webp"
            else -> "jpg"
        }
        val parent = source.parentFile ?: context.cacheDir
        val tempOut = File(parent, ".tuya_sq_${System.nanoTime()}.$ext")
        val clampedQuality = quality.coerceIn(30, 95)

        try {
            if (useHeicSafe) {
                val writer = HeifWriter.Builder(
                    tempOut.absolutePath,
                    bitmap.width,
                    bitmap.height,
                    HeifWriter.INPUT_MODE_BITMAP
                )
                    .setQuality(clampedQuality)
                    .setMaxImages(1)
                    .build()
                writer.use {
                    it.start()
                    it.addBitmap(bitmap)
                    it.stop(10_000L)
                }
            } else {
                val format = if (useWebP) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) Bitmap.CompressFormat.WEBP_LOSSY
                    else @Suppress("DEPRECATION") Bitmap.CompressFormat.WEBP
                } else {
                    Bitmap.CompressFormat.JPEG
                }
                FileOutputStream(tempOut).use { out ->
                    bitmap.compress(format, clampedQuality, out)
                }
            }
        } catch (e: Throwable) {
            tempOut.delete()
            return mapOf(
                "success" to false,
                "reason" to (e.message ?: "Encoding failed"),
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L
            )
        } finally {
            bitmap.recycle()
        }

        val outputBounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(tempOut.absolutePath, outputBounds)
        if (outputBounds.outWidth <= 0 || outputBounds.outHeight <= 0) {
            tempOut.delete()
            return mapOf(
                "success" to false,
                "reason" to "The compressed output could not be verified. The original was left untouched.",
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L
            )
        }

        val compressedBytes = tempOut.length()
        val minRequired = originalBytes - (originalBytes * minSavingsPercent.coerceIn(1, 90) / 100L)
        if (compressedBytes == 0L || compressedBytes >= minRequired) {
            tempOut.delete()
            return mapOf(
                "success" to false,
                "reason" to "Savings below ${minSavingsPercent}% threshold",
                "originalBytes" to originalBytes,
                "compressedBytes" to compressedBytes
            )
        }

        // Preserve core EXIF metadata (orientation, timestamp, GPS, camera model).
        val exifPreserved = copyExifMetadata(source, tempOut)
        if (replaceOriginal && !exifPreserved) {
            tempOut.delete()
            return mapOf(
                "success" to false,
                "reason" to "Could not preserve photo metadata; original left untouched.",
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L,
                "exifPreserved" to false
            )
        }

        // Always save a new compressed copy instead of permanently deleting source.delete().
        // When replaceOriginal is requested, Flutter moves originalPath to Android Trash.
        val copyTarget = uniqueOutputFile(parent, "${source.nameWithoutExtension}_squeezed", ext)
        val finalTarget = if (moveOrCopyVerified(tempOut, copyTarget)) {
            copyTarget
        } else {
            tempOut.delete()
            return mapOf(
                "success" to false,
                "reason" to "Could not save compressed copy safely",
                "originalBytes" to originalBytes,
                "compressedBytes" to 0L,
                "exifPreserved" to exifPreserved
            )
        }

        // Record output hash so future runs skip re-compressing it.
        sha256Full(finalTarget)?.let { outHash ->
            squeezeHistoryPrefs.edit {putString(outHash, "compressed")}
        }
        sourceHash?.let {
            squeezeHistoryPrefs.edit {putString(it, "processed")}
        }

        return mapOf(
            "success" to true,
            "originalBytes" to originalBytes,
            "compressedBytes" to finalTarget.length(),
            "savedBytes" to (originalBytes - finalTarget.length()).coerceAtLeast(0L),
            "outputPath" to finalTarget.absolutePath,
            "originalPath" to source.absolutePath,
            "exifPreserved" to exifPreserved,
            "needsTrashOriginal" to replaceOriginal
        )
    }

    /**
     * Media3 Transformer video transcoding (H.264/HEVC MP4).
     * Runs Transformer.start on mainHandler Looper as required by Media3.
     */
    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun squeezeVideo(
        path: String,
        replaceOriginal: Boolean,
        minSavingsPercent: Int,
        qualityPercent: Int,
        maxDimension: Int,
        result: MethodChannel.Result
    ) {
        val source = File(path)
        if (!source.isFile || PathSafety.isSymlink(source) || !source.canRead()) {
            result.success(mapOf("success" to false, "reason" to "Video file not accessible"))
            return
        }
        val originalBytes = source.length()
        val parent = source.parentFile ?: context.cacheDir
        val tempOut = File(parent, ".tuya_vid_${System.nanoTime()}.mp4")
        val retriever = MediaMetadataRetriever()
        val metadata = try {
            retriever.setDataSource(source.absolutePath)
            val sourceBitrate = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_BITRATE)
                ?.toLongOrNull()
                ?.takeIf { it > 0L }
                ?: ((originalBytes * 8L * 1000L) /
                    (retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                        ?.toLongOrNull()?.coerceAtLeast(1L) ?: 1L))
            val sourceWidth = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                ?.toIntOrNull() ?: 0
            val sourceHeight = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                ?.toIntOrNull() ?: 0
            Triple(sourceBitrate.coerceIn(250_000L, 40_000_000L), sourceWidth, sourceHeight)
        } catch (_: Throwable) {
            Triple(((originalBytes * 8L * 1000L) / 60_000L).coerceIn(250_000L, 40_000_000L), 0, 0)
        } finally {
            runCatching { retriever.release() }
        }
        val targetBitrate = (metadata.first * qualityPercent.coerceIn(30, 90) / 100L)
            .coerceIn(250_000L, 40_000_000L)
            .toInt()
        val requestedDimension = maxDimension.coerceIn(0, 3840)
        val sourceLongSide = maxOf(metadata.second, metadata.third)
        val appliedDimension = if (requestedDimension > 0 && sourceLongSide > 0) {
            minOf(requestedDimension, sourceLongSide)
        } else requestedDimension

        if (executor.isShutdown) {
            result.success(mapOf("success" to false, "reason" to "Bridge disposed"))
            return
        }
        executor.execute {
            val sourceHash = sha256Full(source)
            if (sourceHash != null && squeezeHistoryPrefs.contains(sourceHash)) {
                mainHandler.post {
                    result.success(
                        mapOf(
                            "success" to false,
                            "reason" to "Video already compressed previously",
                            "originalBytes" to originalBytes,
                            "compressedBytes" to originalBytes
                        )
                    )
                }
                return@execute
            }

            val latch = CountDownLatch(1)
            val errRef = AtomicReference<String?>(null)
            val transformerRef = AtomicReference<Transformer?>(null)
            mainHandler.post {
                try {
                    val encoderFactory = DefaultEncoderFactory.Builder(context)
                        .setRequestedVideoEncoderSettings(
                            VideoEncoderSettings.Builder().setBitrate(targetBitrate).build()
                        )
                        .build()
                    val transformer = Transformer.Builder(context)
                        .setEncoderFactory(encoderFactory)
                        .addListener(object : Transformer.Listener {
                            override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                                latch.countDown()
                            }

                            override fun onError(
                                composition: Composition,
                                exportResult: ExportResult,
                                exportException: ExportException
                            ) {
                                errRef.set(exportException.message ?: "Video export failed")
                                latch.countDown()
                            }
                        })
                        .build()
                    transformerRef.set(transformer)
                    val mediaItem = MediaItem.fromUri(Uri.fromFile(source))
                    val videoEffects = if (appliedDimension > 0 && appliedDimension < sourceLongSide) {
                        listOf(Presentation.createForHeight(appliedDimension))
                    } else emptyList()
                    val edited = EditedMediaItem.Builder(mediaItem)
                        .setEffects(Effects(emptyList(), videoEffects))
                        .build()
                    transformer.start(edited, tempOut.absolutePath)
                } catch (e: Throwable) {
                    errRef.set(e.message ?: "Could not start video transformer")
                    latch.countDown()
                }
            }

            val finished = latch.await(180L, TimeUnit.SECONDS)
            if (!finished || errRef.get() != null) {
                if (!finished) {
                    val cancelLatch = CountDownLatch(1)
                    mainHandler.post {
                        try {
                            transformerRef.get()?.cancel()
                        } catch (_: Throwable) {
                        } finally {
                            cancelLatch.countDown()
                        }
                    }
                    cancelLatch.await(3L, TimeUnit.SECONDS)
                }
                tempOut.delete()
                mainHandler.post {
                    result.success(
                        mapOf(
                            "success" to false,
                            "reason" to (errRef.get() ?: "Video compression timed out"),
                            "originalBytes" to originalBytes,
                            "compressedBytes" to 0L
                        )
                    )
                }
                return@execute
            }

            val compressedBytes = tempOut.length()
            val minRequired = originalBytes - (originalBytes * minSavingsPercent.coerceIn(1, 90) / 100L)
            if (compressedBytes == 0L || compressedBytes >= minRequired) {
                tempOut.delete()
                mainHandler.post {
                    result.success(
                        mapOf(
                            "success" to false,
                            "reason" to "Video savings below ${minSavingsPercent}% threshold",
                            "originalBytes" to originalBytes,
                            "compressedBytes" to compressedBytes
                        )
                    )
                }
                return@execute
            }

            // Always save a new compressed copy instead of calling source.delete().
            // When replaceOriginal is requested, Flutter moves originalPath to Android Trash.
            val copyTarget = uniqueOutputFile(parent, "${source.nameWithoutExtension}_squeezed", "mp4")
            val finalTarget = if (moveOrCopyVerified(tempOut, copyTarget)) {
                copyTarget
            } else {
                tempOut.delete()
                mainHandler.post {
                    result.success(
                        mapOf(
                            "success" to false,
                            "reason" to "Could not save compressed video copy safely",
                            "originalBytes" to originalBytes,
                            "compressedBytes" to 0L
                        )
                    )
                }
                return@execute
            }

            sha256Full(finalTarget)?.let { squeezeHistoryPrefs.edit {putString(it, "video_compressed")} }
            sourceHash?.let { squeezeHistoryPrefs.edit {putString(it, "video_processed")} }

            mainHandler.post {
                result.success(
                    mapOf(
                        "success" to true,
                        "originalBytes" to originalBytes,
                        "compressedBytes" to finalTarget.length(),
                        "savedBytes" to (originalBytes - finalTarget.length()).coerceAtLeast(0L),
                        "outputPath" to finalTarget.absolutePath,
                        "originalPath" to source.absolutePath,
                        "exifPreserved" to true,
                        "needsTrashOriginal" to replaceOriginal
                    )
                )
            }
        }
    }

    private fun moveOrCopyVerified(src: File, dst: File): Boolean =
        PathSafety.moveOrCopyVerified(src, dst)

    /**
     * Clean-room expendable Android/media messenger rules (user-accessible only).
     * NEVER touches Databases/, Backups/, or received personal chats/photos.
     */
    private fun scanMessengerJunk(exclusions: List<String>): List<Map<String, Any>> {
        val root = Environment.getExternalStorageDirectory()
        val candidateSubpaths = listOf(
            "Android/media/com.whatsapp/WhatsApp/Media/.Statuses" to "WhatsApp cached statuses",
            "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/Sent" to "WhatsApp sent images",
            "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Video/Sent" to "WhatsApp sent videos",
            "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Audio/Sent" to "WhatsApp sent audio",
            "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents/Sent" to "WhatsApp sent documents",
            "Android/media/com.whatsapp.w4b/WhatsApp Business/Media/.Statuses" to "WA Business cached statuses",
            "Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Business Images/Sent" to "WA Business sent images",
            "Android/media/org.telegram.messenger/Telegram/Telegram Images" to "Telegram cached images",
            "Android/media/org.telegram.messenger/Telegram/Telegram Video" to "Telegram cached videos"
        )
        val out = mutableListOf<Map<String, Any>>()
        for ((rel, label) in candidateSubpaths) {
            val dir = File(root, rel)
            if (!dir.isDirectory || PathSafety.isSymlink(dir)) continue
            if (PathSafety.isExcluded(dir.absolutePath, exclusions)) continue
            val size = PathSafety.safeDirSize(dir)
            if (size > 0L) {
                out.add(junkEntry(label, dir.absolutePath, size, "app_media_cache", false))
            }
        }
        return out.sortedByDescending { (it["sizeBytes"] as Long) }
    }

    private fun uniqueOutputFile(parent: File, baseName: String, ext: String): File =
        PathSafety.uniqueOutputFile(parent, baseName, ext)

    private fun copyExifMetadata(src: File, dst: File): Boolean {
        val tags = listOf(
            ExifInterface.TAG_ORIENTATION,
            ExifInterface.TAG_DATETIME,
            ExifInterface.TAG_DATETIME_ORIGINAL,
            ExifInterface.TAG_DATETIME_DIGITIZED,
            ExifInterface.TAG_MAKE,
            ExifInterface.TAG_MODEL,
            ExifInterface.TAG_GPS_LATITUDE,
            ExifInterface.TAG_GPS_LATITUDE_REF,
            ExifInterface.TAG_GPS_LONGITUDE,
            ExifInterface.TAG_GPS_LONGITUDE_REF
        )
        return try {
            val inExif = ExifInterface(src.absolutePath)
            val outExif = ExifInterface(dst.absolutePath)
            var changed = false
            for (tag in tags) {
                val value = inExif.getAttribute(tag)
                if (value != null) {
                    outExif.setAttribute(tag, value)
                    changed = true
                }
            }
            if (changed) outExif.saveAttributes()
            true
        } catch (e: Throwable) {
            Log.w("TuyaSqueeze", "Failed to copy EXIF metadata for ${dst.extension}: ${e.message}")
            false
        }
    }

    // -------------------------------------------------------------------------
    // 8. Swiper: MediaStore candidate list + reversible createTrashRequest
    // -------------------------------------------------------------------------
    private fun listMediaForSwiper(
        sortOrder: String,
        fileTypeFilter: String,
        limit: Int,
        exclusions: List<String>
    ): List<Map<String, Any>> {
        val uri = when (fileTypeFilter.uppercase()) {
            "IMAGES" -> MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            "VIDEOS" -> MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            else -> MediaStore.Files.getContentUri("external")
        }
        val orderSql = when (sortOrder.uppercase()) {
            "NEWEST_FIRST" -> "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"
            "LARGEST_FIRST" -> "${MediaStore.MediaColumns.SIZE} DESC"
            else -> "${MediaStore.MediaColumns.DATE_MODIFIED} ASC"
        }
        val proj = arrayOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.DATA,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_MODIFIED,
            MediaStore.MediaColumns.MIME_TYPE
        )
        val out = mutableListOf<Map<String, Any>>()
        try {
            context.contentResolver.query(uri, proj, null, null, orderSql)?.use { c ->
                val idIdx = c.getColumnIndex(MediaStore.MediaColumns._ID)
                val nameIdx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                val dataIdx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                val sizeIdx = c.getColumnIndex(MediaStore.MediaColumns.SIZE)
                val modIdx = c.getColumnIndex(MediaStore.MediaColumns.DATE_MODIFIED)
                val mimeIdx = c.getColumnIndex(MediaStore.MediaColumns.MIME_TYPE)
                while (c.moveToNext() && out.size < limit) {
                    val path = (if (dataIdx >= 0) c.getString(dataIdx) else null) ?: continue
                    val size = if (sizeIdx >= 0) c.getLong(sizeIdx) else 0L
                    val mime = (if (mimeIdx >= 0) c.getString(mimeIdx) else null).orEmpty()
                    if (fileTypeFilter.uppercase() == "ALL" && !mime.startsWith("image/") && !mime.startsWith("video/")) {
                        continue
                    }
                    if (size <= 0L || PathSafety.isExcluded(path, exclusions)) continue
                    val id = if (idIdx >= 0) c.getLong(idIdx) else -1L
                    val contentUri = if (id >= 0L) Uri.withAppendedPath(uri, id.toString()).toString() else ""
                    out.add(
                        mapOf(
                            "uri" to contentUri,
                            "name" to ((if (nameIdx >= 0) c.getString(nameIdx) else null) ?: File(path).name),
                            "path" to path,
                            "sizeBytes" to size,
                            "modifiedMs" to ((if (modIdx >= 0) c.getLong(modIdx) else 0L) * 1000L),
                            "mimeType" to mime
                        )
                    )
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        }
        return out
    }

    private fun listLargeVideos(minSizeBytes: Long, exclusions: List<String>): List<Map<String, Any>> {
        val out = mutableListOf<Map<String, Any>>()
        val uri = MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        val proj = arrayOf(
            MediaStore.MediaColumns.DATA,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_MODIFIED
        )
        try {
            context.contentResolver.query(uri, proj, null, null, "${MediaStore.MediaColumns.SIZE} DESC")?.use { c ->
                val dataIdx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                val nameIdx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                val sizeIdx = c.getColumnIndex(MediaStore.MediaColumns.SIZE)
                val modIdx = c.getColumnIndex(MediaStore.MediaColumns.DATE_MODIFIED)
                while (c.moveToNext()) {
                    val path = (if (dataIdx >= 0) c.getString(dataIdx) else null) ?: continue
                    val size = if (sizeIdx >= 0) c.getLong(sizeIdx) else 0L
                    if (size < minSizeBytes || PathSafety.isExcluded(path, exclusions)) continue
                    val file = File(path)
                    if (!file.isFile || PathSafety.isSymlink(file)) continue
                    out.add(
                        mapOf(
                            "name" to ((if (nameIdx >= 0) c.getString(nameIdx) else null) ?: file.name),
                            "path" to path,
                            "sizeBytes" to size,
                            "modifiedMs" to ((if (modIdx >= 0) c.getLong(modIdx) else 0L) * 1000L),
                            "isVideo" to true
                        )
                    )
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        }
        return out
    }

    private fun getVideoThumbnail(path: String): ByteArray? {
        val file = File(path)
        if (!file.isFile || PathSafety.isSymlink(file)) return null
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            val frame = retriever.getScaledFrameAtTime(
                0L,
                MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                480,
                480
            ) ?: return null
            val baos = ByteArrayOutputStream()
            frame.compress(Bitmap.CompressFormat.JPEG, 75, baos)
            frame.recycle()
            baos.toByteArray()
        } catch (_: Throwable) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Throwable) {
                // Ignore release error
            }
        }
    }

    private fun deleteSafUri(uriStr: String, exclusions: List<String>): Map<String, Any> {
        if (uriStr.isBlank()) return mapOf("ok" to false, "deletedBytes" to 0L)
        return try {
            val uri = uriStr.toUri()
            if (uri.scheme != "content" || !DocumentsContract.isDocumentUri(context, uri)) {
                return mapOf("ok" to false, "deletedBytes" to 0L)
            }
            val docId = DocumentsContract.getDocumentId(uri)
            val relativePath = docId.substringAfter(':', docId)
                .replace('\\', '/')
                .trimStart('/')
            val effectiveExclusions = PathSafety.mergeDefaultExclusions(exclusions)
            if (relativePath.isBlank() ||
                PathSafety.isExcluded(relativePath, effectiveExclusions) ||
                PathSafety.isExcluded(docId, effectiveExclusions)
            ) {
                mapOf("ok" to false, "deletedBytes" to 0L)
            } else {
                val sizeBytes = context.contentResolver.query(
                    uri,
                    arrayOf(DocumentsContract.Document.COLUMN_SIZE),
                    null,
                    null,
                    null
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val sizeIndex = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)
                        if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) cursor.getLong(sizeIndex).coerceAtLeast(0L) else 0L
                    } else 0L
                } ?: 0L
                val deleted = DocumentsContract.deleteDocument(context.contentResolver, uri)
                mapOf("ok" to deleted, "deletedBytes" to if (deleted) sizeBytes else 0L)
            }
        } catch (_: Throwable) {
            mapOf("ok" to false, "deletedBytes" to 0L)
        }
    }

    private fun trashMediaByPathsDetailed(
        paths: List<String>,
        exclusions: List<String>,
        result: MethodChannel.Result
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R || paths.isEmpty() || executor.isShutdown) {
            result.success(
                mapOf(
                    "ok" to false,
                    "trashedCount" to 0,
                    "trashedPaths" to emptyList<String>(),
                    "skippedPaths" to paths
                )
            )
            return
        }
        val effectiveExclusions = PathSafety.mergeDefaultExclusions(exclusions)
        executor.execute {
            val uris = mutableListOf<Uri>()
            val matchedPaths = mutableListOf<String>()
            val skippedPaths = mutableListOf<String>()
            val filesUri = MediaStore.Files.getContentUri("external")
            val allowedRoots = mediaConsentAllowedRoots()

            for (path in paths) {
                val file = File(path)
                val eligible = PathSafety.isMediaFile(path) &&
                    !PathSafety.isSymlink(file) &&
                    PathSafety.isSafeDeletionTarget(file, allowedRoots, effectiveExclusions) &&
                    !PathSafety.isExcluded(path, effectiveExclusions)
                if (!eligible) {
                    skippedPaths.add(path)
                    continue
                }
                var foundUri: Uri? = null
                try {
                    context.contentResolver.query(
                        filesUri,
                        arrayOf(MediaStore.MediaColumns._ID),
                        "${MediaStore.MediaColumns.DATA} = ?",
                        arrayOf(path),
                        null
                    )?.use { c ->
                        if (c.moveToFirst()) {
                            foundUri = Uri.withAppendedPath(filesUri, c.getLong(0).toString())
                        }
                    }
                } catch (_: SecurityException) {
                    foundUri = null
                }
                if (foundUri != null) {
                    uris.add(foundUri!!)
                    matchedPaths.add(path)
                } else {
                    skippedPaths.add(path)
                }
            }

            mainHandler.post {
                val act = activity
                if (uris.isEmpty() || act == null || act.isFinishing || act.isDestroyed) {
                    result.success(
                        mapOf(
                            "ok" to false,
                            "trashedCount" to 0,
                            "trashedPaths" to emptyList<String>(),
                            "skippedPaths" to paths
                        )
                    )
                } else {
                    try {
                        pendingTrashDetailed = PendingTrashDetailed(
                            callback = result,
                            matchedPaths = matchedPaths,
                            skippedPaths = skippedPaths
                        )
                        val pi = MediaStore.createTrashRequest(context.contentResolver, uris, true)
                        @Suppress("DEPRECATION")
                        act.startIntentSenderForResult(pi.intentSender, REQ_TRASH_MEDIA_DETAILED, null, 0, 0, 0)
                    } catch (_: Throwable) {
                        pendingTrashDetailed = null
                        result.success(
                            mapOf(
                                "ok" to false,
                                "trashedCount" to 0,
                                "trashedPaths" to emptyList<String>(),
                                "skippedPaths" to paths
                            )
                        )
                    }
                }
            }
        }
    }

    private fun trashMediaByPaths(paths: List<String>, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            result.success(false)
            return
        }
        val allowedRoots = mediaConsentAllowedRoots()
        val mediaPaths = paths.filter {
            PathSafety.isMediaFile(it) &&
                !PathSafety.isSymlink(File(it)) &&
                PathSafety.isSafeDeletionTarget(File(it), allowedRoots, PathSafety.DEFAULT_PROTECTED_EXCLUSIONS) &&
                !PathSafety.isExcluded(it, PathSafety.DEFAULT_PROTECTED_EXCLUSIONS)
        }
        if (mediaPaths.isEmpty() || executor.isShutdown) {
            result.success(false)
            return
        }
        executor.execute {
            val uris = mutableListOf<Uri>()
            val filesUri = MediaStore.Files.getContentUri("external")
            for (path in mediaPaths) {
                try {
                    context.contentResolver.query(
                        filesUri,
                        arrayOf(MediaStore.MediaColumns._ID),
                        "${MediaStore.MediaColumns.DATA} = ?",
                        arrayOf(path),
                        null
                    )?.use { c ->
                        if (c.moveToFirst()) {
                            val id = c.getLong(0)
                            uris.add(Uri.withAppendedPath(filesUri, id.toString()))
                        }
                    }
                } catch (_: SecurityException) {
                    // Ignore unreadable entry
                }
            }
            mainHandler.post {
                val act = activity
                if (uris.isEmpty() || act == null || act.isFinishing || act.isDestroyed) {
                    result.success(false)
                } else {
                    try {
                        pendingTrash = result
                        val pi = MediaStore.createTrashRequest(context.contentResolver, uris, true)
                        @Suppress("DEPRECATION")
                        act.startIntentSenderForResult(pi.intentSender, REQ_TRASH_MEDIA, null, 0, 0, 0)
                    } catch (_: Throwable) {
                        pendingTrash = null
                        result.success(false)
                    }
                }
            }
        }
    }

    private fun trashMedia(uriStrings: List<String>, exclusions: List<String>, result: MethodChannel.Result) {
        val effectiveExclusions = PathSafety.mergeDefaultExclusions(exclusions)
        val uris = uriStrings.mapNotNull { raw ->
            runCatching {
                val uri = raw.toUri()
                val path = if (uri.scheme == "file") uri.path.orEmpty() else {
                    context.contentResolver.query(
                        uri,
                        arrayOf(
                            MediaStore.MediaColumns.DATA,
                            MediaStore.MediaColumns.RELATIVE_PATH
                        ),
                        null,
                        null,
                        null
                    )?.use { cursor ->
                        if (!cursor.moveToFirst()) return@use ""
                        val dataIndex = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                        val dataPath = if (dataIndex >= 0) cursor.getString(dataIndex).orEmpty() else ""
                        if (dataPath.isNotBlank()) {
                            dataPath
                        } else {
                            val relativeIndex = cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                            if (relativeIndex >= 0) cursor.getString(relativeIndex).orEmpty() else ""
                        }
                    }.orEmpty()
                }
                if (path.isBlank() || PathSafety.isExcluded(path, effectiveExclusions)) null else uri
            }.getOrNull()
        }
        if (uris.isEmpty()) {
            result.success(false)
            return
        }
        val act = activity
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && act != null) {
            pendingTrash = result
            val pi = MediaStore.createTrashRequest(context.contentResolver, uris, true)
            @Suppress("DEPRECATION")
            act.startIntentSenderForResult(pi.intentSender, REQ_TRASH_MEDIA, null, 0, 0, 0)
        } else {
            result.success(false)
        }
    }

    // -------------------------------------------------------------------------
    // 9. SAF Tree Picker & Fast DocumentsContract Cursor Scanner
    // -------------------------------------------------------------------------
    private fun pickSafFolder(result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.success(null)
            return
        }
        pendingSafPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        @Suppress("DEPRECATION")
        act.startActivityForResult(intent, REQ_PICK_SAF)
    }

    private fun scanSafFolder(treeUriStr: String, exclusions: List<String>): List<Map<String, Any>> {
        if (treeUriStr.isBlank()) return emptyList()
        val treeUri = treeUriStr.toUri()
        val out = mutableListOf<Map<String, Any>>()
        val stack = ArrayDeque<String>()
        stack.add(DocumentsContract.getTreeDocumentId(treeUri))
        val proj = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE
        )
        var visited = 0
        while (stack.isNotEmpty() && visited < 5000) {
            val parentId = stack.removeLast()
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentId)
            try {
                context.contentResolver.query(childrenUri, proj, null, null, null)?.use { c ->
                    while (c.moveToNext() && visited < 5000) {
                        visited++
                        val docId = c.getString(0) ?: continue
                        val name = c.getString(1) ?: continue
                        val mime = c.getString(2) ?: ""
                        val size = c.getLong(3).coerceAtLeast(0L)
                        val relativePath = docId.substringAfter(':', docId)
                            .replace('\\', '/')
                            .trimStart('/')
                        val effectiveExclusions = PathSafety.mergeDefaultExclusions(exclusions)
                        if (PathSafety.isExcluded(relativePath, effectiveExclusions) ||
                            PathSafety.isExcluded(docId, effectiveExclusions) ||
                            PathSafety.isExcluded(name, effectiveExclusions)
                        ) {
                            continue
                        }
                        if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                            stack.add(docId)
                        } else {
                            out.add(
                                mapOf(
                                    "name" to name,
                                    "docId" to docId,
                                    "uri" to DocumentsContract.buildDocumentUriUsingTree(treeUri, docId).toString(),
                                    "sizeBytes" to size,
                                    "mimeType" to mime
                                )
                            )
                        }
                    }
                }
            } catch (_: SecurityException) {
                break
            }
        }
        return out.sortedByDescending { (it["sizeBytes"] as Long) }
    }

    // -------------------------------------------------------------------------
    // 10. Safe Deletion (Standard + Shizuku Android/data/obb/media)
    // -------------------------------------------------------------------------
    @android.annotation.TargetApi(Build.VERSION_CODES.R)
    private fun deleteMediaFilesWithSystemConsent(
        paths: List<String>,
        exclusions: List<String>,
        expectedMeta: Map<String, Pair<Long, Long>>?,
        result: MethodChannel.Result
    ) {
        if (executor.isShutdown) {
            result.success(
                mapOf(
                    "deletedCount" to 0,
                    "freedBytes" to 0L,
                    "deletedPaths" to emptyList<String>(),
                    "failedPaths" to paths,
                    "skippedProtected" to emptyList<String>(),
                    "skippedChanged" to emptyList<String>()
                )
            )
            return
        }
        val effectiveExclusions = PathSafety.mergeDefaultExclusions(exclusions)
        val allowedRoots = mediaConsentAllowedRoots()
        executor.execute {
            val fileSizes = linkedMapOf<String, Long>()
            val uris = mutableListOf<Uri>()
            val failed = mutableListOf<String>()
            val protected = mutableListOf<String>()
            val changed = mutableListOf<String>()
            for (raw in paths) {
                val file = File(raw)
                if (raw.contains("..") || PathSafety.isExcluded(raw, effectiveExclusions) ||
                    PathSafety.isSymlink(file) || !PathSafety.isSafeDeletionTarget(file, allowedRoots, effectiveExclusions)
                ) {
                    Log.w("TuyaDelete", "Media delete rejected by path safety")
                    protected.add(raw)
                    continue
                }
                if (!file.isFile) {
                    Log.w("TuyaDelete", "Media delete target is not a file")
                    failed.add(raw)
                    continue
                }
                val expected = expectedMeta?.get(raw)
                if (expected != null && (file.length() != expected.first ||
                        (expected.second > 0L && kotlin.math.abs(file.lastModified() - expected.second) > 2000L))
                ) {
                    changed.add(raw)
                    continue
                }
                val collectionUri = when (file.extension.lowercase()) {
                    "jpg", "jpeg", "png", "webp", "heic", "heif", "gif", "bmp", "avif" ->
                        MediaStore.Images.Media.getContentUri("external")
                    "mp4", "mkv", "mov", "webm", "avi", "3gp" ->
                        MediaStore.Video.Media.getContentUri("external")
                    "mp3", "m4a", "wav", "flac", "ogg", "opus", "aac" ->
                        MediaStore.Audio.Media.getContentUri("external")
                    else -> null
                }
                val uri = try {
                    if (collectionUri == null) {
                        null
                    } else {
                        context.contentResolver.query(
                            collectionUri,
                            arrayOf(MediaStore.MediaColumns._ID),
                            "${MediaStore.MediaColumns.DATA} = ?",
                            arrayOf(file.absolutePath),
                            null
                        )?.use { cursor ->
                            if (cursor.moveToFirst()) {
                                Uri.withAppendedPath(
                                    collectionUri,
                                    cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)).toString()
                                )
                            } else null
                        }
                    }
                } catch (_: SecurityException) {
                    null
                }
                if (uri == null) {
                    Log.w("TuyaDelete", "MediaStore row was not found for a delete target")
                    failed.add(raw)
                } else {
                    uris.add(uri)
                    fileSizes[raw] = file.length()
                }
            }

            mainHandler.post {
                val act = activity
                if (failed.isNotEmpty() || protected.isNotEmpty() || changed.isNotEmpty() ||
                    uris.size != paths.size || act == null || act.isFinishing || act.isDestroyed
                ) {
                    Log.w(
                        "TuyaDelete",
                        "Delete consent preflight stopped: failed=${failed.size}, protected=${protected.size}, " +
                            "changed=${changed.size}, matched=${uris.size}, requested=${paths.size}, activityReady=${act != null && !act.isFinishing && !act.isDestroyed}"
                    )
                    result.success(
                        mapOf(
                            "deletedCount" to 0,
                            "freedBytes" to 0L,
                            "deletedPaths" to emptyList<String>(),
                            "failedPaths" to (failed + if (act == null || act.isFinishing || act.isDestroyed) paths else emptyList()),
                            "skippedProtected" to protected,
                            "skippedChanged" to changed
                        )
                    )
                    return@post
                }
                try {
                    pendingPermanentMediaDelete = PendingPermanentMediaDelete(result, fileSizes)
                    val pendingIntent = MediaStore.createDeleteRequest(context.contentResolver, uris)
                    @Suppress("DEPRECATION")
                    act.startIntentSenderForResult(
                        pendingIntent.intentSender,
                        REQ_DELETE_MEDIA_PERMANENT,
                        null,
                        0,
                        0,
                        0
                    )
                } catch (error: Throwable) {
                    pendingPermanentMediaDelete = null
                    Log.e("TuyaDelete", "Unable to create Android delete consent request", error)
                    result.success(
                        mapOf(
                            "deletedCount" to 0,
                            "freedBytes" to 0L,
                            "deletedPaths" to emptyList<String>(),
                            "failedPaths" to paths,
                            "skippedProtected" to emptyList<String>(),
                            "skippedChanged" to emptyList<String>()
                        )
                    )
                }
            }
        }
    }

    private fun deleteFiles(
        paths: List<String>,
        exclusions: List<String>,
        useShizuku: Boolean,
        expectedMeta: Map<String, Pair<Long, Long>>? = null
    ): Map<String, Any> {
        val effectiveExclusions = PathSafety.mergeDefaultExclusions(exclusions)
        val allowedRoots = listOf(Environment.getExternalStorageDirectory().absolutePath) +
            mountedRemovableRoots().map { it.absolutePath } + context.cacheDir.absolutePath
        val deletedPaths = mutableListOf<String>()
        val failedPaths = mutableListOf<String>()
        val skippedProtected = mutableListOf<String>()
        val skippedChanged = mutableListOf<String>()
        val shizukuQueue = mutableListOf<String>()
        var freedBytes = 0L

        for (raw in paths) {
            if (raw.contains("..") || PathSafety.isExcluded(raw, effectiveExclusions)) {
                skippedProtected.add(raw)
                continue
            }
            val file = File(raw)
            if (PathSafety.isSymlink(file)) {
                skippedProtected.add(raw)
                continue
            }
            if (PathSafety.isProtectedStandardDir(file) && file.isDirectory) {
                skippedProtected.add(raw)
                continue
            }
            if (!PathSafety.isSafeDeletionTarget(file, allowedRoots, effectiveExclusions)) {
                if (useShizuku && (raw.contains("/Android/data/") || raw.contains("/Android/obb/"))) {
                    shizukuQueue.add(raw)
                } else {
                    failedPaths.add(raw)
                }
                continue
            }
            if (!file.exists()) {
                if (useShizuku && (raw.contains("/Android/data/") || raw.contains("/Android/obb/"))) {
                    shizukuQueue.add(raw)
                } else {
                    failedPaths.add(raw)
                }
                continue
            }
            if (file.isFile && expectedMeta != null) {
                val expected = expectedMeta[raw]
                if (expected != null) {
                    val (expSize, expMtime) = expected
                    val sizeMismatch = file.length() != expSize
                    val mtimeMismatch = expMtime > 0L && kotlin.math.abs(file.lastModified() - expMtime) > 2000L
                    if (sizeMismatch || mtimeMismatch) {
                        skippedChanged.add(raw)
                        continue
                    }
                }
            }
            val outcome = try {
                PathSafety.safeDeleteDetailed(file, effectiveExclusions, allowedRoots)
            } catch (_: Exception) {
                PathSafety.DeleteOutcome(false, 0, listOf(raw), emptyList(), emptyList(), 0L)
            }
            freedBytes += outcome.freedBytes
            if (outcome.allSucceeded) {
                deletedPaths.add(raw)
            } else if (outcome.skippedUnsafe.isNotEmpty()) {
                skippedProtected.addAll(outcome.skippedUnsafe)
            } else if (outcome.skippedMissing.isNotEmpty() && outcome.deletedCount == 0 && outcome.failedPaths.isEmpty()) {
                failedPaths.add(raw)
            } else if (useShizuku && (raw.contains("/Android/data/") || raw.contains("/Android/obb/") || raw.contains("/Android/media/"))) {
                shizukuQueue.add(raw)
            } else {
                failedPaths.add(raw)
            }
        }

        if (shizukuQueue.isNotEmpty() && useShizuku) {
            val service = shizukuOps.ensureService()
            if (service != null) {
                try {
                    val installedPkgs = loadInstalledVersionCodes().keys
                        .map { it.lowercase() }
                        .toMutableSet()
                    try {
                        val um = context.getSystemService(Context.USER_SERVICE) as UserManager
                        val la = context.getSystemService(Context.LAUNCHER_APPS_SERVICE) as LauncherApps
                        for (profile in um.userProfiles) {
                            for (actInfo in la.getActivityList(null, profile)) {
                                installedPkgs.add(actInfo.applicationInfo.packageName.lowercase())
                            }
                        }
                    } catch (_: Throwable) {
                        // Non-fatal
                    }
                    val resp = JSONObject(
                        service.deleteAndroidPaths(
                            JSONArray(shizukuQueue).toString(),
                            JSONArray(effectiveExclusions).toString(),
                            JSONArray(installedPkgs.toList()).toString()
                        )
                    )
                    val dArr = resp.optJSONArray("deletedPaths")
                    if (dArr != null) {
                        for (i in 0 until dArr.length()) deletedPaths.add(dArr.optString(i))
                    }
                    val fArr = resp.optJSONArray("failedPaths")
                    if (fArr != null) {
                        for (i in 0 until fArr.length()) failedPaths.add(fArr.optString(i))
                    }
                    freedBytes += resp.optLong("freedBytes", 0L)
                } catch (_: Throwable) {
                    failedPaths.addAll(shizukuQueue)
                }
            } else {
                failedPaths.addAll(shizukuQueue)
            }
        }

        return mapOf(
            "deletedCount" to deletedPaths.size,
            "freedBytes" to freedBytes,
            "deletedPaths" to deletedPaths,
            "failedPaths" to failedPaths,
            "skippedProtected" to skippedProtected,
            "skippedChanged" to skippedChanged
        )
    }

    // -------------------------------------------------------------------------
    // 11. Backup Export / Import (SAF)
    // -------------------------------------------------------------------------
    private fun exportBackupJson(json: String, fileName: String, result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.success(false)
            return
        }
        pendingExportContent = json
        pendingExportResult = result
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        @Suppress("DEPRECATION")
        act.startActivityForResult(intent, REQ_EXPORT_BACKUP)
    }

    private fun importBackupJson(result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.success(null)
            return
        }
        pendingImportResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
        }
        @Suppress("DEPRECATION")
        act.startActivityForResult(intent, REQ_IMPORT_BACKUP)
    }

    // -------------------------------------------------------------------------
    // 12. One-Tap Sweep Summary
    // -------------------------------------------------------------------------
    private fun runOneTapSweep(
        exclusionsByModule: Map<String, List<String>>,
        customRules: List<Map<String, Any>>
    ): Map<String, Any> {
        val junk = scanSystemJunkInternal(exclusionsByModule["systemCleaner"] ?: emptyList(), customRules)
        val corpses = scanCorpseFolders(exclusionsByModule["corpseFinder"] ?: emptyList())
        val caches = scanAppCaches(exclusionsByModule["appCleaner"] ?: emptyList())

        val junkBytes = junk.sumOf { (it["sizeBytes"] as Long) }
        val corpseList = (corpses["folders"] as? List<*>) ?: emptyList<Any>()
        val corpseBytes = corpseList.sumOf { ((it as? Map<*, *>)?.get("sizeBytes") as? Long) ?: 0L }
        val cacheList = (caches["entries"] as? List<*>) ?: emptyList<Any>()
        val cacheBytes = cacheList.sumOf { ((it as? Map<*, *>)?.get("cacheBytes") as? Long) ?: 0L }

        return mapOf(
            "junkCount" to junk.size,
            "junkBytes" to junkBytes,
            "corpseCount" to corpseList.size,
            "corpseBytes" to corpseBytes,
            "appCacheCount" to cacheList.size,
            "appCacheBytes" to cacheBytes,
            "shizukuUsed" to ((corpses["shizukuUsed"] as? Boolean) == true || (caches["shizukuUsed"] as? Boolean) == true),
            "junkItems" to junk,
            "corpseFolders" to corpseList,
            "appCaches" to cacheList
        )
    }

    // -------------------------------------------------------------------------
    // Optional GitHub Releases update check (strict repo validation)
    // -------------------------------------------------------------------------
    private fun getLatestRelease(repo: String): Map<String, Any> {
        val currentVersion = try {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: "1.0.0"
        } catch (_: Exception) {
            "1.0.0"
        }
        val safeRepo = if (PathSafety.isSafeUpdateRepo(repo)) {
            repo.trim()
        } else {
            "sahaya-savari/tuya-cleaner"
        }
        val conn = (URL("https://api.github.com/repos/$safeRepo/releases/latest").openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 8000
            readTimeout = 8000
            setRequestProperty("Accept", "application/vnd.github+json")
            setRequestProperty("User-Agent", "Tuya-Android-App")
        }
        return try {
            val code = conn.responseCode
            if (code !in 200..299) {
                if (code == HttpURLConnection.HTTP_NOT_FOUND) {
                    mapOf(
                        "ok" to false,
                        "noPublishedRelease" to true,
                        "currentVersion" to currentVersion,
                        "releaseUrl" to "https://github.com/$safeRepo/releases",
                        "message" to "No published release yet. Check the Releases page for future builds."
                    )
                } else {
                    mapOf("ok" to false, "currentVersion" to currentVersion, "message" to "HTTP $code")
                }
            } else {
                val body = conn.inputStream.bufferedReader().use { it.readText() }
                val json = JSONObject(body)
                val tag = json.optString("tag_name", "")
                val htmlUrl = json.optString("html_url", "https://github.com/$safeRepo/releases")
                var apkUrl = htmlUrl
                val assets = json.optJSONArray("assets")
                if (assets != null) {
                    for (i in 0 until assets.length()) {
                        val asset = assets.optJSONObject(i) ?: continue
                        val name = asset.optString("name", "")
                        if (name.endsWith(".apk", ignoreCase = true)) {
                            apkUrl = asset.optString("browser_download_url", htmlUrl)
                            break
                        }
                    }
                }
                mapOf(
                    "ok" to true,
                    "currentVersion" to currentVersion,
                    "latestTag" to tag,
                    "releaseUrl" to htmlUrl,
                    "apkUrl" to apkUrl
                )
            }
        } catch (e: Exception) {
            mapOf(
                "ok" to false,
                "currentVersion" to currentVersion,
                "message" to (e.message ?: "Network error")
            )
        } finally {
            conn.disconnect()
        }
    }

    private fun getVideoPreviewThumbnail(rawPath: String): ByteArray? {
        val file = File(rawPath)
        if (!file.isFile || PathSafety.isSymlink(file)) return null
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            val bitmap = retriever.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                ?: return null
            val scaled = if (bitmap.width > 1600 || bitmap.height > 1600) {
                val ratio = minOf(1600.0 / bitmap.width, 1600.0 / bitmap.height)
                Bitmap.createScaledBitmap(bitmap, (bitmap.width * ratio).toInt(), (bitmap.height * ratio).toInt(), true)
            } else bitmap
            ByteArrayOutputStream().use { output ->
                scaled.compress(Bitmap.CompressFormat.JPEG, 84, output)
                if (scaled !== bitmap) scaled.recycle()
                bitmap.recycle()
                output.toByteArray()
            }
        } catch (_: Throwable) {
            null
        } finally {
            try { retriever.release() } catch (_: Throwable) { }
        }
    }

    private fun openPreviewFile(rawPath: String): Boolean {
        val file = File(rawPath)
        if (!file.isFile || PathSafety.isSymlink(file)) return false
        return try {
            val collection = MediaStore.Files.getContentUri("external")
            val uri = context.contentResolver.query(
                collection,
                arrayOf(MediaStore.Files.FileColumns._ID),
                "${MediaStore.Files.FileColumns.DATA} = ?",
                arrayOf(file.absolutePath),
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns._ID))
                    Uri.withAppendedPath(collection, id.toString())
                } else null
            } ?: return false
            val mime = android.webkit.MimeTypeMap.getSingleton()
                .getMimeTypeFromExtension(file.extension.lowercase()) ?: "*/*"
            val view = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(Intent.createChooser(view, "Open file with").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (_: Throwable) {
            false
        }
    }

    companion object {
        private const val REQ_PICK_SAF = 5101
        private const val REQ_TRASH_MEDIA = 5102
        private const val REQ_EXPORT_BACKUP = 5103
        private const val REQ_IMPORT_BACKUP = 5104
        private const val REQ_EXPORT_APK = 5105
        private const val REQ_RUNTIME_PERMS = 5106
        private const val REQ_TRASH_MEDIA_DETAILED = 5107
        private const val REQ_DELETE_MEDIA_PERMANENT = 5108
    }
}
