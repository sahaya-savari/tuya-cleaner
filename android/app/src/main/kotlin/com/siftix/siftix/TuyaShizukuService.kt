package com.siftix.siftix

import android.os.Environment
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.system.exitProcess

/**
 * Shizuku UserService running with ADB shell (UID 2000) privileges — no root required.
 * Provides safe, direct Kotlin File access to Android/data, Android/obb, and Android/media
 * on Android 13–16 while reusing [PathSafety] for canonicalization, symlink checks,
 * default protected paths, and two-phase atomic deletion (zero partial deletions).
 */
class TuyaShizukuService : ITuyaShizukuService.Stub() {

    private val allowedAndroidRoots: List<String> by lazy {
        val base = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
        (
            listOf(
                "$base/Android/data",
                "$base/Android/obb",
                "$base/Android/media",
                "/storage/emulated/0/Android/data",
                "/storage/emulated/0/Android/obb",
                "/storage/emulated/0/Android/media"
            ) + PathSafety.androidRootsForMountedStorageVolumes(
                File("/storage"),
                base,
                mountedStorageVolumeRoots()
            )
        ).distinct()
    }

    private fun mountedStorageVolumeRoots(): Set<String> {
        val mountInfo = File("/proc/self/mountinfo")
        val lines = try {
            mountInfo.readLines()
        } catch (_: Throwable) {
            return emptySet()
        }
        return lines.mapNotNull { line ->
            val fields = line.split(' ')
            val rawMountPath = fields.getOrNull(4) ?: return@mapNotNull null
            val mountPath = rawMountPath
                .replace("\\040", " ")
                .replace("\\011", "\t")
                .replace("\\012", "\n")
                .replace("\\134", "\\")
            val normalized = PathSafety.normalizePath(mountPath)
            val volumeName = File(normalized).name
            if (normalized.startsWith("/storage/") && volumeName.matches(Regex("[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}"))) {
                normalized
            } else {
                null
            }
        }.toSet()
    }

    override fun destroy() {
        exitProcess(0)
    }

    override fun listChildren(dirPath: String): String {
        val result = JSONArray()
        val dir = File(dirPath)
        if (!dir.isDirectory || !isInsideAllowedRoot(dirPath, includeRootItself = true)) {
            return result.toString()
        }
        val children = try {
            dir.listFiles()
        } catch (_: Throwable) {
            null
        } ?: return result.toString()

        for (child in children) {
            if (PathSafety.isSymlink(child)) continue
            val obj = JSONObject()
                .put("path", child.absolutePath)
                .put("name", child.name)
                .put("isDirectory", child.isDirectory)
                .put(
                    "sizeBytes",
                    if (child.isDirectory) {
                        PathSafety.safeDirSize(child, maxDepth = 8, maxFiles = 25_000)
                    } else {
                        child.length().coerceAtLeast(0L)
                    }
                )
            result.put(obj)
        }
        return result.toString()
    }

    override fun dirSizeBytes(path: String): Long {
        if (!isInsideAllowedRoot(path, includeRootItself = true)) return 0L
        val file = File(path)
        if (!file.exists() || PathSafety.isSymlink(file)) return 0L
        return if (file.isDirectory) {
            PathSafety.safeDirSize(file, maxDepth = 8, maxFiles = 25_000)
        } else {
            file.length().coerceAtLeast(0L)
        }
    }

    override fun scanAndroidDataCaches(exclusionsJson: String): String {
        val exclusions = PathSafety.mergeDefaultExclusions(parseStringList(exclusionsJson))
        val result = JSONArray()
        val pathsByPackage = mutableMapOf<String, MutableList<Pair<String, Long>>>()

        for (dataRootPath in allowedAndroidRoots.filter { it.endsWith("/Android/data") }) {
            val dataRoot = File(dataRootPath)
            val pkgDirs = try {
                dataRoot.listFiles()
            } catch (_: Throwable) {
                null
            } ?: continue

            for (pkgDir in pkgDirs) {
                if (!pkgDir.isDirectory || PathSafety.isSymlink(pkgDir)) continue
                val pkg = pkgDir.name
                if (!PathSafety.isLikelyPackageName(pkg)) continue
                val packagePaths = pathsByPackage.getOrPut(pkg) { mutableListOf() }
                for (relativePath in listOf("cache", "files/cache")) {
                    val cacheDir = File(pkgDir, relativePath)
                    if (!cacheDir.isDirectory || PathSafety.isSymlink(cacheDir)) continue
                    val path = PathSafety.normalizePath(cacheDir.absolutePath)
                    if (PathSafety.isExcluded(path, exclusions) || packagePaths.any { it.first == path }) continue
                    val size = PathSafety.safeDirSize(cacheDir, maxDepth = 8, maxFiles = 25_000)
                    if (size > 0L) packagePaths.add(path to size)
                }
            }
        }

        for ((pkg, cachePaths) in pathsByPackage) {
            if (cachePaths.isEmpty()) continue
            val paths = JSONArray()
            cachePaths.forEach { paths.put(it.first) }
            result.put(
                JSONObject()
                    .put("packageName", pkg)
                    .put("path", cachePaths.first().first)
                    .put("paths", paths)
                    .put("sizeBytes", cachePaths.sumOf { it.second })
            )
        }
        return result.toString()
    }

    override fun scanOrphanedAndroidDirs(
        installedPackagesJson: String,
        exclusionsJson: String
    ): String {
        val installed = parseStringList(installedPackagesJson)
            .map { it.lowercase() }
            .toSet()
        if (installed.isEmpty()) return JSONArray().toString()
        val exclusions = PathSafety.mergeDefaultExclusions(parseStringList(exclusionsJson))
        val result = JSONArray()
        val seenPaths = mutableSetOf<String>()

        for (rootPath in allowedAndroidRoots) {
            val root = File(rootPath)
            val children = try {
                root.listFiles()
            } catch (_: Throwable) {
                null
            } ?: continue

            for (child in children) {
                if (!child.isDirectory || PathSafety.isSymlink(child)) continue
                val name = child.name
                if (!PathSafety.isLikelyPackageName(name)) continue
                if (PathSafety.isProtectedCorpseName(name)) continue
                if (installed.contains(name.lowercase())) continue
                val canon = PathSafety.normalizePath(child.absolutePath)
                if (!seenPaths.add(canon)) continue
                if (PathSafety.isExcluded(canon, exclusions)) continue
                val size = PathSafety.safeDirSize(child, maxDepth = 8, maxFiles = 25_000)
                result.put(
                    JSONObject()
                        .put("name", name)
                        .put("path", child.absolutePath)
                        .put("sizeBytes", size)
                        .put("source", "shizuku")
                )
            }
        }
        return result.toString()
    }

    override fun deleteAndroidPaths(
        pathsJson: String,
        exclusionsJson: String,
        installedPackagesJson: String
    ): String {
        val paths = parseStringList(pathsJson)
        val exclusions = PathSafety.mergeDefaultExclusions(parseStringList(exclusionsJson))
        val installed = parseStringList(installedPackagesJson)
            .map { it.lowercase() }
            .toSet()
        val deleted = JSONArray()
        val failed = JSONArray()
        var freedBytes = 0L

        for (raw in paths) {
            val file = File(raw)
            if (!file.exists() || !PathSafety.isSafeDeletionTarget(file, allowedAndroidRoots, exclusions)) {
                failed.put(raw)
                continue
            }

            // Extra safety guard: never delete non-cache files/folders of an INSTALLED app
            // or any protected OS/vendor namespace.
            val pkgMatch = PathSafety.extractAndroidPkgName(file.absolutePath)
            val isCacheTarget = PathSafety.isAndroidDataCacheDir(file.absolutePath)
            if (pkgMatch != null) {
                if (installed.isEmpty()) {
                    failed.put(raw)
                    continue
                }
                if (PathSafety.isProtectedCorpseName(pkgMatch)) {
                    failed.put(raw)
                    continue
                }
                if (installed.contains(pkgMatch.lowercase()) && !isCacheTarget) {
                    failed.put(raw)
                    continue
                }
            }

            val outcome = try {
                if (file.isDirectory && isCacheTarget) {
                    // Bounded iterative deletion with immediate pre-delete revalidation;
                    // preserves the cache directory itself and reports exact freed bytes.
                    PathSafety.safeDeleteChildrenDetailed(file, exclusions, allowedAndroidRoots)
                } else {
                    PathSafety.safeDeleteDetailed(file, exclusions, allowedAndroidRoots)
                }
            } catch (_: Throwable) {
                PathSafety.DeleteOutcome(
                    allSucceeded = false,
                    deletedCount = 0,
                    failedPaths = listOf(raw),
                    skippedUnsafe = emptyList(),
                    skippedMissing = emptyList(),
                    freedBytes = 0L
                )
            }
            freedBytes += outcome.freedBytes
            if (outcome.allSucceeded) {
                deleted.put(raw)
            } else {
                failed.put(raw)
            }
        }

        return JSONObject()
            .put("deletedPaths", deleted)
            .put("failedPaths", failed)
            .put("freedBytes", freedBytes)
            .toString()
    }

    override fun forceStopPackage(packageName: String): Boolean {
        if (!PathSafety.isLikelyPackageName(packageName)) return false
        return runShellCommand(listOf("am", "force-stop", packageName), 8L)
    }

    override fun trimAllCaches(): Boolean {
        return runShellCommand(listOf("pm", "trim-caches", "99999G"), 25L)
    }

    override fun setUserAppEnabled(packageName: String, enabled: Boolean, userId: Int): Boolean {
        if (!UserAppControlPolicy.isAllowedTarget(
                packageName = packageName,
                ownPackageName = "com.siftix.siftix",
                isSystemApp = false,
                userId = userId
            )
        ) return false
        val command = if (enabled) "enable" else "disable-user"
        return runShellCommand(listOf("pm", command, "--user", userId.toString(), packageName), 12L)
    }

    private fun runShellCommand(args: List<String>, timeoutSeconds: Long): Boolean {
        return try {
            val process = ProcessBuilder(args)
                .redirectOutput(File("/dev/null"))
                .redirectError(File("/dev/null"))
                .start()
            val finished = process.waitFor(timeoutSeconds, java.util.concurrent.TimeUnit.SECONDS)
            if (!finished) {
                process.destroyForcibly()
                false
            } else {
                process.exitValue() == 0
            }
        } catch (_: Throwable) {
            false
        }
    }

    private fun isInsideAllowedRoot(path: String, includeRootItself: Boolean): Boolean {
        if (path.contains("..")) return false
        val norm = PathSafety.normalizePath(path)
        return allowedAndroidRoots.any { root ->
            val r = PathSafety.normalizePath(root)
            if (includeRootItself) norm == r || norm.startsWith("$r/") else norm.startsWith("$r/")
        }
    }

    private fun parseStringList(json: String): List<String> {
        if (json.isBlank()) return emptyList()
        return try {
            val arr = JSONArray(json)
            List(arr.length()) { i -> arr.optString(i, "") }.filter { it.isNotEmpty() }
        } catch (_: Throwable) {
            emptyList()
        }
    }
}
