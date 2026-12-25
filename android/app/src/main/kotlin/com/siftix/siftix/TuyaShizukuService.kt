package com.siftix.siftix

import android.os.Environment
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.nio.file.Files
import kotlin.system.exitProcess

/**
 * Shizuku UserService running with ADB shell (UID 2000) privileges — no root required.
 * Provides safe, direct Kotlin File access to Android/data, Android/obb, and Android/media
 * on Android 13–16 without spawning shell pipelines or risking command injection.
 */
class TuyaShizukuService : ITuyaShizukuService.Stub() {

    private val allowedAndroidRoots: List<String> by lazy {
        val base = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
        listOf(
            "$base/Android/data",
            "$base/Android/obb",
            "$base/Android/media",
            "/storage/emulated/0/Android/data",
            "/storage/emulated/0/Android/obb",
            "/storage/emulated/0/Android/media"
        ).distinct()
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
            if (isSymlink(child)) continue
            val obj = JSONObject()
                .put("path", child.absolutePath)
                .put("name", child.name)
                .put("isDirectory", child.isDirectory)
                .put("sizeBytes", if (child.isDirectory) safeDirSize(child) else child.length().coerceAtLeast(0L))
            result.put(obj)
        }
        return result.toString()
    }

    override fun dirSizeBytes(path: String): Long {
        if (!isInsideAllowedRoot(path, includeRootItself = true)) return 0L
        val file = File(path)
        if (!file.exists() || isSymlink(file)) return 0L
        return if (file.isDirectory) safeDirSize(file) else file.length().coerceAtLeast(0L)
    }

    override fun scanAndroidDataCaches(exclusionsJson: String): String {
        val exclusions = parseStringList(exclusionsJson)
        val result = JSONArray()
        val seen = mutableSetOf<String>()

        for (dataRootPath in allowedAndroidRoots.filter { it.endsWith("/Android/data") }) {
            val dataRoot = File(dataRootPath)
            val pkgDirs = try {
                dataRoot.listFiles()
            } catch (_: Throwable) {
                null
            } ?: continue

            for (pkgDir in pkgDirs) {
                if (!pkgDir.isDirectory || isSymlink(pkgDir)) continue
                val pkg = pkgDir.name
                if (!PathSafety.isLikelyPackageName(pkg)) continue
                if (!seen.add(pkg)) continue
                val cacheDir = File(pkgDir, "cache")
                if (!cacheDir.isDirectory || isSymlink(cacheDir)) continue
                if (PathSafety.isExcluded(cacheDir.absolutePath, exclusions)) continue
                val size = safeDirSize(cacheDir)
                if (size > 0L) {
                    result.put(
                        JSONObject()
                            .put("packageName", pkg)
                            .put("path", cacheDir.absolutePath)
                            .put("sizeBytes", size)
                    )
                }
            }
        }
        return result.toString()
    }

    override fun scanOrphanedAndroidDirs(
        installedPackagesJson: String,
        exclusionsJson: String
    ): String {
        val installed = parseStringList(installedPackagesJson).toSet()
        val exclusions = parseStringList(exclusionsJson)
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
                if (!child.isDirectory || isSymlink(child)) continue
                val name = child.name
                if (!PathSafety.isLikelyPackageName(name)) continue
                if (PathSafety.isProtectedCorpseName(name)) continue
                if (installed.contains(name)) continue
                val canon = normalize(child.absolutePath)
                if (!seenPaths.add(canon)) continue
                if (PathSafety.isExcluded(canon, exclusions)) continue
                val size = safeDirSize(child)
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
        val exclusions = parseStringList(exclusionsJson)
        val installed = parseStringList(installedPackagesJson).toSet()
        val deleted = JSONArray()
        val failed = JSONArray()
        var freedBytes = 0L

        for (raw in paths) {
            if (raw.contains("..") || !isInsideAllowedRoot(raw, includeRootItself = false)) {
                failed.put(raw)
                continue
            }
            val file = File(raw)
            if (!file.exists() || isSymlink(file)) {
                failed.put(raw)
                continue
            }
            if (PathSafety.isExcluded(file.absolutePath, exclusions)) {
                failed.put(raw)
                continue
            }
            // Extra safety guard: never delete non-cache files/folders of an INSTALLED app!
            val normLower = normalize(file.absolutePath).lowercase()
            val pkgMatch = Regex("/android/(?:data|obb|media)/([^/]+)").find(normLower)?.groupValues?.get(1)
            if (pkgMatch != null) {
                if (PathSafety.isProtectedCorpseName(pkgMatch)) {
                    failed.put(raw)
                    continue
                }
                val isCacheTarget = file.name == "cache" && file.parentFile?.parentFile?.name == "data"
                if (installed.contains(pkgMatch) && !isCacheTarget) {
                    failed.put(raw)
                    continue
                }
            }
            val size = if (file.isDirectory) safeDirSize(file) else file.length().coerceAtLeast(0L)
            val ok = try {
                if (file.isDirectory) {
                    // For cache directories themselves, delete contents cleanly so the app doesn't fail on recreate.
                    if (file.name == "cache" && file.parentFile?.parentFile?.name == "data") {
                        file.listFiles()?.all { child ->
                            !isSymlink(child) && child.deleteRecursively()
                        } ?: false
                    } else {
                        file.deleteRecursively()
                    }
                } else {
                    file.delete()
                }
            } catch (_: Throwable) {
                false
            }
            if (ok) {
                deleted.put(raw)
                freedBytes += size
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
        return try {
            val process = ProcessBuilder("am", "force-stop", packageName)
                .redirectErrorStream(true)
                .start()
            process.waitFor() == 0
        } catch (_: Throwable) {
            false
        }
    }

    override fun trimAllCaches(): Boolean {
        return try {
            val process = ProcessBuilder("pm", "trim-caches", "99999G")
                .redirectErrorStream(true)
                .start()
            process.waitFor() == 0
        } catch (_: Throwable) {
            false
        }
    }

    private fun isInsideAllowedRoot(path: String, includeRootItself: Boolean): Boolean {
        if (path.contains("..")) return false
        val norm = normalize(path)
        return allowedAndroidRoots.any { root ->
            val r = normalize(root)
            if (includeRootItself) norm == r || norm.startsWith("$r/") else norm.startsWith("$r/")
        }
    }

    private fun normalize(path: String): String {
        return try {
            File(path).canonicalPath
        } catch (_: Throwable) {
            File(path).absolutePath
        }.replace('\\', '/').trimEnd('/')
    }

    private fun isSymlink(file: File): Boolean {
        return try {
            Files.isSymbolicLink(file.toPath())
        } catch (_: Throwable) {
            true
        }
    }

    private fun safeDirSize(dir: File): Long {
        var total = 0L
        var visited = 0
        val stack = ArrayDeque<Pair<File, Int>>()
        stack.add(dir to 0)
        while (stack.isNotEmpty() && visited < 25_000) {
            val (cur, depth) = stack.removeLast()
            if (depth > 8) continue
            val children = try {
                cur.listFiles()
            } catch (_: Throwable) {
                null
            } ?: continue
            for (child in children) {
                visited++
                if (isSymlink(child)) continue
                if (child.isDirectory) {
                    stack.add(child to (depth + 1))
                } else {
                    total += child.length().coerceAtLeast(0L)
                }
            }
        }
        return total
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
