package com.siftix.siftix

import android.app.AppOpsManager
import android.app.usage.StorageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.StatFs
import android.os.storage.StorageManager
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import org.json.JSONObject

/**
 * Independent FOSS storage cleaner bridge built strictly on standard public Android APIs.
 * Exposes all 6 modules over MethodChannel("com.tuya.cleaner/storage"):
 * 1. AppCleaner (StorageStatsManager + UsageAccess settings)
 * 2. Deduplicator (3-stage: exact size -> partial 64KB head/tail SHA-256 -> full SHA-256)
 * 3. CorpseFinder (Android/data, obb, media vs PackageManager installed packages)
 * 4. SystemCleaner (Rule-based .tmp, .log, .thumbnails, old .apk, empty dirs)
 * 5. StorageAnalyzer (StorageManager/StatFs volumes + MediaStore category totals)
 * 6. MediaSqueeze (BitmapFactory downsample + JPEG/WebP temp-verified compression)
 */
class StorageBridge(private val context: Context) : MethodChannel.MethodCallHandler {

    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getVolumes" -> runAsync(result) { getVolumes() }
            "getStorageBreakdown" -> runAsync(result) { getStorageBreakdown() }
            "scanSystemJunk" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { scanSystemJunk(exclusions) }
            }
            "scanDuplicates" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                val minBytes = (call.argument<Number>("minSizeBytes") ?: 102400L).toLong()
                runAsync(result) { scanDuplicates(exclusions, minBytes) }
            }
            "scanCorpseFolders" -> {
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { scanCorpseFolders(exclusions) }
            }
            "scanAppCaches" -> runAsync(result) { scanAppCaches() }
            "squeezeImage" -> {
                val path = call.argument<String>("path") ?: ""
                val quality = call.argument<Int>("quality") ?: 78
                val maxDimension = call.argument<Int>("maxDimension") ?: 1920
                val useWebP = call.argument<Boolean>("useWebP") ?: true
                runAsync(result) { squeezeImage(path, quality, maxDimension, useWebP) }
            }
            "deleteFiles" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                val exclusions = call.argument<List<String>>("exclusions") ?: emptyList()
                runAsync(result) { deleteFiles(paths, exclusions) }
            }
            "openUsageAccessSettings" -> {
                openUsageAccessSettings()
                result.success(true)
            }
            "openAppSettings" -> {
                val pkg = call.argument<String>("packageName") ?: context.packageName
                openAppDetailsSettings(pkg)
                result.success(true)
            }
            "getLatestRelease" -> {
                val repo = call.argument<String>("repo") ?: "sahaya-savari/tuya-cleaner"
                runAsync(result) { getLatestRelease(repo) }
            }
            "openUrl" -> {
                val url = call.argument<String>("url") ?: ""
                if (url.isNotBlank()) {
                    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    context.startActivity(intent)
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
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

    // -------------------------------------------------------------------------
    // 5. Storage Analyzer: Real volumes & MediaStore breakdown
    // -------------------------------------------------------------------------
    private fun getVolumes(): List<Map<String, Any>> {
        val output = mutableListOf<Map<String, Any>>()
        val storageManager = context.getSystemService(Context.STORAGE_SERVICE) as StorageManager

        val primary = Environment.getExternalStorageDirectory()
        addVolumeStat(output, "Internal Storage", primary.absolutePath, false)

        val externalDirs = context.getExternalFilesDirs(null)
        for (dir in externalDirs) {
            if (dir == null) continue
            val rootPath = dir.absolutePath.substringBefore("/Android/")
            if (rootPath.isEmpty() || rootPath == primary.absolutePath) continue
            val rootFile = File(rootPath)
            if (rootFile.exists()) {
                val isRemovable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    storageManager.getStorageVolume(rootFile)?.isRemovable ?: true
                } else {
                    true
                }
                addVolumeStat(output, rootFile.name.ifBlank { "SD Card" }, rootPath, isRemovable)
            }
        }
        return output
    }

    private fun addVolumeStat(
        target: MutableList<Map<String, Any>>,
        name: String,
        path: String,
        isRemovable: Boolean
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
                    "isRemovable" to isRemovable
                )
            )
        } catch (_: Exception) {
            // Skip unreadable mount point
        }
    }

    private fun getStorageBreakdown(): List<Map<String, Any>> {
        val categories = listOf(
            Triple("Images", MediaStore.Images.Media.EXTERNAL_CONTENT_URI, MediaStore.MediaColumns.SIZE),
            Triple("Videos", MediaStore.Video.Media.EXTERNAL_CONTENT_URI, MediaStore.MediaColumns.SIZE),
            Triple("Audio", MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, MediaStore.MediaColumns.SIZE),
        )
        return categories.map { (label, uri, sizeCol) ->
            var count = 0
            var totalBytes = 0L
            try {
                context.contentResolver.query(uri, arrayOf(sizeCol), null, null, null)?.use { cursor ->
                    val idx = cursor.getColumnIndex(sizeCol)
                    while (cursor.moveToNext()) {
                        count++
                        if (idx >= 0) totalBytes += cursor.getLong(idx).coerceAtLeast(0L)
                    }
                }
            } catch (_: SecurityException) {
                // Permission not granted yet; report zero cleanly
            }
            mapOf("category" to label, "count" to count, "totalBytes" to totalBytes)
        }
    }

    // -------------------------------------------------------------------------
    // 1. AppCleaner: UsageStatsManager + StorageStatsManager
    // -------------------------------------------------------------------------
    private fun hasUsageStatsPermission(): Boolean {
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

    private fun scanAppCaches(): Map<String, Any> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !hasUsageStatsPermission()) {
            return mapOf(
                "needsPermission" to true,
                "permission" to "PACKAGE_USAGE_STATS",
                "entries" to emptyList<Map<String, Any>>()
            )
        }

        val statsManager = context.getSystemService(Context.STORAGE_STATS_SERVICE) as StorageStatsManager
        val pm = context.packageManager
        val packages = pm.getInstalledApplications(PackageManager.GET_META_DATA)
        val entries = mutableListOf<Map<String, Any>>()

        for (app in packages) {
            try {
                val stats = statsManager.queryStatsForPackage(
                    StorageManager.UUID_DEFAULT,
                    app.packageName,
                    Process.myUserHandle()
                )
                if (stats.cacheBytes > 0L) {
                    entries.add(
                        mapOf(
                            "packageName" to app.packageName,
                            "appLabel" to pm.getApplicationLabel(app).toString(),
                            "cacheBytes" to stats.cacheBytes,
                            "dataBytes" to stats.dataBytes
                        )
                    )
                }
            } catch (_: Exception) {
                // Skip protected/system packages
            }
        }
        entries.sortByDescending { (it["cacheBytes"] as Long) }
        return mapOf(
            "needsPermission" to false,
            "entries" to entries.take(50)
        )
    }

    // -------------------------------------------------------------------------
    // 3. CorpseFinder: Orphaned Android/data, obb, media directories
    // -------------------------------------------------------------------------
    private fun scanCorpseFolders(exclusions: List<String>): Map<String, Any> {
        val pm = context.packageManager
        val installed = pm.getInstalledPackages(0).map { it.packageName }.toSet()
        val root = Environment.getExternalStorageDirectory()
        val candidates = listOf(
            File(root, "Android/data"),
            File(root, "Android/obb"),
            File(root, "Android/media")
        )
        val found = mutableListOf<Map<String, Any>>()
        var restricted = false

        for (parent in candidates) {
            val children = try {
                parent.listFiles()
            } catch (_: SecurityException) {
                restricted = true
                null
            }
            if (children == null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) restricted = true
                continue
            }
            for (dir in children) {
                if (!dir.isDirectory) continue
                if (isExcluded(dir.absolutePath, exclusions)) continue
                val name = dir.name
                // Only package-shaped folder names are candidates. A dot alone
                // is not evidence that a folder belongs to an uninstalled app.
                val lowerName = name.lowercase()
                val keeperNames = setOf(
                    ".thumbnails", "lost.dir", "dcim", "download", "downloads",
                    "documents", "pictures", "movies", "music", "android",
                    "backup", "backups", "recovery", "twrp"
                )
                val looksLikePackageName =
                    Regex("^[A-Za-z_][A-Za-z0-9_]*(?:\\.[A-Za-z_][A-Za-z0-9_]*)+$")
                        .matches(name)
                val isKeeper = lowerName in keeperNames ||
                    lowerName.startsWith("backup.") ||
                    lowerName.startsWith("recovery.")
                if (looksLikePackageName && !isKeeper && !installed.contains(name)) {
                    found.add(
                        mapOf(
                            "name" to name,
                            "path" to dir.absolutePath,
                            "sizeBytes" to safeDirSize(dir)
                        )
                    )
                }
            }
        }
        return mapOf(
            "scopedStorageRestricted" to restricted,
            "folders" to found.sortedByDescending { it["sizeBytes"] as Long }
        )
    }

    // -------------------------------------------------------------------------
    // 4. SystemCleaner: Rule-based filter engine
    // -------------------------------------------------------------------------
    private fun scanSystemJunk(exclusions: List<String>): List<Map<String, Any>> {
        val root = Environment.getExternalStorageDirectory()
        val results = mutableListOf<Map<String, Any>>()
        val now = System.currentTimeMillis()
        val sevenDaysMs = 7L * 24 * 60 * 60 * 1000
        val junkExtensions = setOf("tmp", "log", "bak", "cache", "chk", "temp")

        val stack = ArrayDeque<Pair<File, Int>>()
        stack.add(root to 0)
        var visited = 0

        while (stack.isNotEmpty() && visited < 4000) {
            val (dir, depth) = stack.removeLast()
            if (depth > 5 || isExcluded(dir.absolutePath, exclusions)) continue
            val children = dir.listFiles() ?: continue
            for (file in children) {
                visited++
                if (isExcluded(file.absolutePath, exclusions)) continue
                if (file.isDirectory) {
                    if (file.name == ".thumbnails" || file.name.equals("LOST.DIR", true)) {
                        results.add(
                            mapOf(
                                "name" to "${file.name} folder",
                                "path" to file.absolutePath,
                                "sizeBytes" to safeDirSize(file),
                                "rule" to "thumbnails"
                            )
                        )
                    } else if (file.name != "Android") {
                        stack.add(file to (depth + 1))
                    }
                } else {
                    val ext = file.extension.lowercase()
                    val isOldApk = ext == "apk" && (now - file.lastModified()) > sevenDaysMs
                    if (ext in junkExtensions || isOldApk) {
                        results.add(
                            mapOf(
                                "name" to file.name,
                                "path" to file.absolutePath,
                                "sizeBytes" to file.length(),
                                "rule" to if (isOldApk) "old_apk" else "temp_log"
                            )
                        )
                    }
                }
            }
        }
        return results.sortedByDescending { it["sizeBytes"] as Long }.take(100)
    }

    // -------------------------------------------------------------------------
    // 2. Deduplicator: 3-stage exact duplicate detection pipeline
    // -------------------------------------------------------------------------
    private fun scanDuplicates(
        exclusions: List<String>,
        minSizeBytes: Long
    ): List<Map<String, Any>> {
        val bySize = mutableMapOf<Long, MutableList<File>>()
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(MediaStore.MediaColumns.DATA, MediaStore.MediaColumns.SIZE)

        try {
            context.contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
                val dataIdx = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                val sizeIdx = cursor.getColumnIndex(MediaStore.MediaColumns.SIZE)
                while (cursor.moveToNext()) {
                    if (dataIdx < 0 || sizeIdx < 0) continue
                    val path = cursor.getString(dataIdx) ?: continue
                    val size = cursor.getLong(sizeIdx)
                    if (size < minSizeBytes || isExcluded(path, exclusions)) continue
                    val file = File(path)
                    if (file.isFile && file.canRead()) {
                        bySize.getOrPut(size) { mutableListOf() }.add(file)
                    }
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        }

        // Stage 2: Partial 64KB head + tail SHA-256 on size collisions
        val byPartial = mutableMapOf<String, MutableList<File>>()
        for ((size, files) in bySize) {
            if (files.size < 2) continue
            for (file in files) {
                val partial = sha256Partial(file, size) ?: continue
                byPartial.getOrPut("$size:$partial") { mutableListOf() }.add(file)
            }
        }

        // Stage 3: Full streaming SHA-256 on partial collisions
        val byFull = mutableMapOf<String, MutableList<String>>()
        for ((_, files) in byPartial) {
            if (files.size < 2) continue
            for (file in files) {
                val full = sha256Full(file) ?: continue
                byFull.getOrPut(full) { mutableListOf() }.add(file.absolutePath)
            }
        }

        return byFull.entries
            .filter { it.value.size >= 2 }
            .map { (hash, paths) ->
                val size = File(paths.first()).length()
                mapOf(
                    "hash" to hash.take(16),
                    "sizeBytes" to size,
                    "paths" to paths
                )
            }
            .sortedByDescending { (it["sizeBytes"] as Long) * ((it["paths"] as List<*>).size - 1) }
            .take(50)
    }

    private fun sha256Partial(file: File, size: Long): String? {
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            val chunk = 65536 // 64 KB
            val buffer = ByteArray(chunk)
            RandomAccessFile(file, "r").use { raf ->
                val headRead = raf.read(buffer)
                if (headRead > 0) digest.update(buffer, 0, headRead)
                if (size > chunk * 2L) {
                    raf.seek(size - chunk)
                    val tailRead = raf.read(buffer)
                    if (tailRead > 0) digest.update(buffer, 0, tailRead)
                }
            }
            digest.digest().joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
        }
    }

    private fun sha256Full(file: File): String? {
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            val buffer = ByteArray(65536)
            FileInputStream(file).use { input ->
                var read = input.read(buffer)
                while (read > 0) {
                    digest.update(buffer, 0, read)
                    read = input.read(buffer)
                }
            }
            digest.digest().joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
        }
    }

    // -------------------------------------------------------------------------
    // 6. Media Squeeze: Safe image compression verified smaller before keeping
    // -------------------------------------------------------------------------
    private fun squeezeImage(
        path: String,
        quality: Int,
        maxDimension: Int,
        useWebP: Boolean
    ): Map<String, Any> {
        val source = File(path)
        if (!source.isFile || !source.canRead()) {
            return mapOf("success" to false, "reason" to "Source file not accessible")
        }
        val originalBytes = source.length()
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.absolutePath, bounds)
        var sampleSize = 1
        while (bounds.outWidth / sampleSize > maxDimension || bounds.outHeight / sampleSize > maxDimension) {
            sampleSize *= 2
        }

        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        val bitmap = BitmapFactory.decodeFile(source.absolutePath, decodeOpts)
            ?: return mapOf("success" to false, "reason" to "Could not decode image")

        val ext = if (useWebP) "webp" else "jpg"
        val outFile = File(source.parentFile ?: context.cacheDir, "${source.nameWithoutExtension}_squeezed.$ext")
        val format = if (useWebP) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) Bitmap.CompressFormat.WEBP_LOSSY
            else @Suppress("DEPRECATION") Bitmap.CompressFormat.WEBP
        } else {
            Bitmap.CompressFormat.JPEG
        }

        FileOutputStream(outFile).use { out ->
            bitmap.compress(format, quality.coerceIn(30, 95), out)
        }
        bitmap.recycle()

        val compressedBytes = outFile.length()
        if (compressedBytes >= originalBytes || compressedBytes == 0L) {
            outFile.delete()
            return mapOf(
                "success" to false,
                "reason" to "Compressed file was not smaller",
                "originalBytes" to originalBytes,
                "compressedBytes" to compressedBytes
            )
        }
        return mapOf(
            "success" to true,
            "originalBytes" to originalBytes,
            "compressedBytes" to compressedBytes,
            "savedBytes" to (originalBytes - compressedBytes),
            "outputPath" to outFile.absolutePath
        )
    }

    // -------------------------------------------------------------------------
    // Safe Deletion & Settings Helpers
    // -------------------------------------------------------------------------
    private fun deleteFiles(paths: List<String>, exclusions: List<String>): Map<String, Any> {
        var deletedCount = 0
        var freedBytes = 0L
        for (raw in paths) {
            if (isExcluded(raw, exclusions)) continue
            val file = File(raw)
            if (!file.exists()) continue
            val size = if (file.isDirectory) safeDirSize(file) else file.length()
            if (file.deleteRecursively()) {
                deletedCount++
                freedBytes += size
            }
        }
        return mapOf("deletedCount" to deletedCount, "freedBytes" to freedBytes)
    }

    private fun safeDirSize(dir: File): Long {
        var total = 0L
        dir.walkTopDown().maxDepth(4).forEach { f ->
            if (f.isFile) total += f.length()
        }
        return total
    }

    private fun isExcluded(path: String, exclusions: List<String>): Boolean {
        val rawPath = path.replace('\\', '/')
        if (rawPath.split('/').any { it == "." || it == ".." }) return true

        val candidateFile = File(path)
        if (!candidateFile.isAbsolute) return true
        val lexicalPath = candidateFile.absoluteFile.path
            .trimEnd(File.separatorChar)
            .ifEmpty { File.separator }
        val candidate = try {
            candidateFile.canonicalPath
                .trimEnd(File.separatorChar)
                .ifEmpty { File.separator }
        } catch (_: Exception) {
            return true
        }

        // A lexical/canonical mismatch indicates a symlink or path traversal.
        // Skip it rather than inspecting through it.
        if (candidate != lexicalPath) return true

        val candidateSegments = candidate.split(File.separator)
            .filter { it.isNotEmpty() }

        for (rawRule in exclusions) {
            val rule = rawRule.trim().replace('\\', '/')
            if (rule.isEmpty()) continue
            val ruleSegmentsRaw = rule.split('/').filter { it.isNotEmpty() }
            if (ruleSegmentsRaw.any { it == "." || it == ".." }) return true

            if (File(rawRule.trim().replace('/', File.separatorChar)).isAbsolute) {
                val protected = try {
                    File(rawRule.trim()).canonicalPath
                        .trimEnd(File.separatorChar)
                        .ifEmpty { File.separator }
                } catch (_: Exception) {
                    return true
                }
                if (protected == File.separator ||
                    candidate == protected ||
                    candidate.startsWith(protected + File.separator)
                ) {
                    return true
                }
            } else {
                if (ruleSegmentsRaw.isNotEmpty() &&
                    candidateSegments.windowed(
                        size = ruleSegmentsRaw.size,
                        partialWindows = false
                    ).any { it == ruleSegmentsRaw }
                ) {
                    return true
                }
            }
        }
        return false
    }

    private fun openUsageAccessSettings() {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    private fun openAppDetailsSettings(packageName: String) {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName")
        ).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    private fun getLatestRelease(repo: String): Map<String, Any> {
        val currentVersion = try {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: "1.0.0"
        } catch (_: Exception) {
            "1.0.0"
        }
        val conn = (URL("https://api.github.com/repos/$repo/releases/latest").openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 8000
            readTimeout = 8000
            setRequestProperty("Accept", "application/vnd.github+json")
            setRequestProperty("User-Agent", "Tuya-Android-App")
        }
        return try {
            val code = conn.responseCode
            if (code !in 200..299) {
                mapOf("ok" to false, "currentVersion" to currentVersion, "message" to "HTTP $code")
            } else {
                val body = conn.inputStream.bufferedReader().use { it.readText() }
                val json = JSONObject(body)
                val tag = json.optString("tag_name", "")
                val htmlUrl = json.optString("html_url", "https://github.com/$repo/releases")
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
}
