package com.siftix.siftix

import android.os.Build
import java.io.File
import java.nio.file.Files

/**
 * Shared filesystem safety utilities used by every scanner and deleter.
 *
 * Security notes:
 * - Java/Android File operations are NOT atomic across directory trees (TOCTOU limits exist
 *   if another process mutates the directory concurrently).
 * - All traversal is strictly iterative and bounded (no recursion -> no StackOverflowError).
 * - Paths are canonicalized, checked against allowed roots, checked for symlinks, and
 *   checked against mandatory default exclusions immediately before every single delete().
 */
object PathSafety {

    const val DEFAULT_MAX_DELETE_DEPTH = 64
    const val DEFAULT_MAX_DELETE_ENTRIES = 25_000

    data class DeleteOutcome(
        val allSucceeded: Boolean,
        val deletedCount: Int,
        val failedPaths: List<String>,
        val skippedUnsafe: List<String>,
        val skippedMissing: List<String>,
        val freedBytes: Long
    )

    val PROTECTED_STANDARD_DIRS: Set<String> = setOf(
        "android", "alarms", "audiobooks", "backup", "backups", "camera",
        "dcim", "documents", "download", "downloads", "movies", "music",
        "notifications", "photos", "pictures", "podcasts", "recordings",
        "recover", "recovery", "ringtones", "screenshots", "telegram",
        "twrp", "video", "whatsapp", "instagram", "chatgpt", ".slogan",
        ".stfolder", "asec", "cache", "data", "files", "media", "mnt",
        "obb", "secure", "shell"
    )

    val BACKUP_DIR_KEYWORDS: Set<String> = setOf(
        "backup", "backups", "recover", "recovery", "twrp"
    )

    /**
     * Clean-room allowlist of OS/vendor/shared namespaces that CorpseFinder
     * must never flag as orphaned even if package visibility differs across profiles.
     */
    val PROTECTED_CORPSE_PREFIXES: Set<String> = setOf(
        "android.",
        "com.android.",
        "com.google.android.gms",
        "com.google.android.gsf",
        "com.samsung.android.",
        "com.sec.android.",
        "com.miui.system",
        "com.miui.core",
        "com.qualcomm.",
        "com.mediatek."
    )

    /**
     * Mandatory default protected paths enforced at the native & Shizuku layers
     * even if a caller passes an empty exclusion list.
     */
    val DEFAULT_PROTECTED_EXCLUSIONS: List<String> = listOf(
        "WhatsApp/Databases",
        "Documents"
    )

    val MEDIA_EXTENSIONS: Set<String> = setOf(
        "jpg", "jpeg", "png", "webp", "heic", "heif", "gif", "bmp", "avif",
        "mp4", "mkv", "mov", "webm", "avi", "3gp",
        "mp3", "m4a", "wav", "flac", "ogg", "opus", "aac"
    )

    private val PACKAGE_NAME_REGEX = Regex("^[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+$")
    private val ANDROID_PKG_REGEX = Regex("/android/(?:data|obb|media)/([^/]+)")
    private val ANDROID_DATA_CACHE_REGEX = Regex("/android/data/[^/]+/(?:files/)?cache$")
    private val REPO_REGEX = Regex("^[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$")
    private val DRIVE_PREFIX_REGEX = Regex("^[a-z]:/")

    fun mergeDefaultExclusions(exclusions: List<String>): List<String> {
        val merged = linkedSetOf<String>()
        merged.addAll(DEFAULT_PROTECTED_EXCLUSIONS)
        for (rule in exclusions) {
            val trimmed = rule.trim()
            if (trimmed.isNotEmpty()) merged.add(trimmed)
        }
        return merged.toList()
    }

    fun extractAndroidPkgName(rawPath: String): String? {
        val normLower = normalizePath(rawPath).lowercase()
        return ANDROID_PKG_REGEX.find(normLower)?.groupValues?.get(1)
    }

    fun isAndroidDataCacheDir(rawPath: String): Boolean {
        val normLower = normalizePath(rawPath).lowercase()
        return ANDROID_DATA_CACHE_REGEX.containsMatchIn(normLower)
    }

    fun isLikelyPackageName(name: String): Boolean {
        if (name.startsWith(".") || name.endsWith(".")) return false
        return PACKAGE_NAME_REGEX.matches(name)
    }

    fun isProtectedCorpseName(pkgName: String): Boolean {
        val lower = pkgName.lowercase()
        return PROTECTED_CORPSE_PREFIXES.any { lower == it.trimEnd('.') || lower.startsWith(it) }
    }

    fun isMediaFile(path: String): Boolean {
        val ext = File(path).extension.lowercase()
        return ext in MEDIA_EXTENSIONS
    }

    fun normalizePath(rawPath: String): String {
        val trimmed = rawPath.trim()
        if (trimmed.isEmpty()) return ""
        return try {
            File(trimmed).canonicalPath
        } catch (_: Exception) {
            File(trimmed).absolutePath
        }.replace('\\', '/').trimEnd('/').ifEmpty { "/" }
    }

    /** Build Android/data, obb, and media roots only for mounted UUID-style volumes under /storage. */
    fun androidRootsForMountedStorageVolumes(
        storageDirectory: File,
        primaryRoot: String,
        mountedVolumeRoots: Set<String>
    ): List<String> {
        if (!storageDirectory.isDirectory || isSymlink(storageDirectory)) return emptyList()
        val primary = normalizePath(primaryRoot)
        val mounted = mountedVolumeRoots.map(::normalizePath).toSet()
        val children = try {
            storageDirectory.listFiles()
        } catch (_: SecurityException) {
            null
        } ?: return emptyList()
        return children.asSequence()
            .filter { it.isDirectory && !isSymlink(it) && STORAGE_VOLUME_ID.matches(it.name) }
            .map { normalizePath(it.absolutePath) }
            .filter { it.isNotEmpty() && it != primary && it in mounted }
            .flatMap { root ->
                sequenceOf("$root/Android/data", "$root/Android/obb", "$root/Android/media")
            }
            .toList()
    }

    private val STORAGE_VOLUME_ID = Regex("[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}")

    /** Resolve the shared-storage root from Context.getExternalFilesDirs() paths. */
    fun sharedRootFromAppSpecificExternalPath(rawPath: String): String? {
        val normalized = rawPath.trim().replace('\\', '/').trimEnd('/')
        if (normalized.isEmpty()) return null
        if (normalized.split('/').any { it == ".." }) return null
        val lower = normalized.lowercase()
        val marker = "/android/data/"
        val markerIndex = lower.indexOf(marker)
        if (markerIndex <= 0) return null
        val tail = normalized.substring(markerIndex + marker.length).split('/')
        if (tail.size < 2 || tail[0].isBlank() || !tail[1].equals("files", ignoreCase = true)) {
            return null
        }
        return normalized.substring(0, markerIndex).trimEnd('/').ifEmpty { null }
    }

    fun isSymlink(file: File): Boolean {
        return try {
            Files.isSymbolicLink(file.toPath())
        } catch (_: Exception) {
            true
        }
    }

    fun isProtectedStandardDir(file: File): Boolean {
        val name = file.name.lowercase()
        return name in PROTECTED_STANDARD_DIRS
    }

    fun isUnderBackupDir(file: File): Boolean {
        val segments = normalizePath(file.absolutePath).lowercase().split('/')
        return segments.any { it in BACKUP_DIR_KEYWORDS }
    }

    fun isExcluded(rawPath: String, exclusions: List<String>): Boolean {
        if (exclusions.isEmpty()) return false
        val normalized = normalizePath(rawPath).lowercase()
        if (normalized.isEmpty()) return true
        val segments = normalized.split('/').filter { it.isNotEmpty() }

        for (rawRule in exclusions) {
            val rule = rawRule.trim().replace('\\', '/').trimEnd('/').lowercase()
            if (rule.isEmpty()) continue

            val isDriveAbsolute = DRIVE_PREFIX_REGEX.containsMatchIn(rule)
            val isAndroidAbsolute = rule.startsWith("/storage/") ||
                rule.startsWith("/mnt/") ||
                rule.startsWith("/data/") ||
                rule == "/sdcard" || rule.startsWith("/sdcard/")
            val isAbsolute = isDriveAbsolute || isAndroidAbsolute
            if (isAbsolute) {
                if (normalized == rule || normalized.startsWith("$rule/")) return true
            } else {
                val relativeRule = rule.trimStart('/')
                if (relativeRule.isEmpty()) continue
                if (relativeRule.contains("/")) {
                    if (normalized.contains("/$relativeRule/") || normalized.endsWith("/$relativeRule")) return true
                } else if (relativeRule in segments) {
                    return true
                }
            }
        }
        return false
    }

    fun isSafeDeletionTarget(file: File, allowedRoots: List<String>, exclusions: List<String>): Boolean {
        val raw = file.path
        if (raw.contains("..")) return false
        if (isSymlink(file)) return false
        val canon = normalizePath(raw)
        if (canon == "/" || canon.isEmpty()) return false
        if (isExcluded(canon, exclusions)) return false

        val normalizedRoots = allowedRoots.map { normalizePath(it) }.filter { it.isNotEmpty() }
        if (normalizedRoots.isNotEmpty()) {
            val insideAllowed = normalizedRoots.any { root ->
                canon.startsWith("$root/")
            }
            if (!insideAllowed) return false
        }
        return true
    }

    fun isSafeUpdateRepo(repo: String): Boolean {
        if (repo.contains("..")) return false
        return REPO_REGEX.matches(repo.trim())
    }

    fun isSafeExternalUrl(url: String): Boolean {
        val lower = url.trim().lowercase()
        return lower.startsWith("https://") || lower.startsWith("http://")
    }

    fun uniqueOutputFile(parent: File, baseName: String, ext: String): File {
        var candidate = File(parent, "$baseName.$ext")
        var counter = 1
        while (candidate.exists() && counter < 10_000) {
            candidate = File(parent, "${baseName}_$counter.$ext")
            counter++
        }
        return candidate
    }

    fun moveOrCopyVerified(src: File, dst: File): Boolean {
        if (!src.isFile || src.length() <= 0L) return false
        if (src.renameTo(dst) && dst.isFile && dst.length() > 0L) return true
        return try {
            src.inputStream().use { input ->
                dst.outputStream().use { output -> input.copyTo(output) }
            }
            if (dst.isFile && dst.length() == src.length()) {
                src.delete()
                true
            } else {
                dst.delete()
                false
            }
        } catch (_: Throwable) {
            dst.delete()
            false
        }
    }

    /**
     * Collects a bounded, iterative post-order list of descendants (children before parents)
     * while verifying no node exceeds [maxDepth]/[maxEntries], no node is a symlink,
     * no node is excluded, and every directory is readable.
     *
     * Returns null if any safety bound or check fails so callers abort before deleting anything.
     * Note: This pre-check reduces risk but is NOT an OS-level atomic guarantee; callers must
     * still revalidate each node immediately before calling delete().
     */
    private fun collectVerifiedPostOrder(
        roots: List<File>,
        effectiveExclusions: List<String>,
        allowedRoots: List<String>,
        maxDepth: Int,
        maxEntries: Int
    ): List<File>? {
        val stack = ArrayDeque<Pair<File, Int>>()
        val postOrder = ArrayList<File>()
        var visited = 0

        for (r in roots) {
            stack.addLast(r to 0)
        }

        while (stack.isNotEmpty()) {
            val (cur, depth) = stack.removeLast()
            visited++
            if (depth > maxDepth || visited > maxEntries) return null
            if (cur.path.contains("..") || isSymlink(cur)) return null
            if (!isSafeDeletionTarget(cur, allowedRoots, effectiveExclusions)) return null

            postOrder.add(cur)
            if (cur.isDirectory) {
                val children = try {
                    cur.listFiles()
                } catch (_: SecurityException) {
                    null
                } ?: return null
                for (child in children) {
                    stack.addLast(child to (depth + 1))
                }
            }
        }

        // Reverse gives strict post-order (deepest children deleted before parent dirs).
        postOrder.reverse()
        return postOrder
    }

    private fun deleteCollectedVerified(
        items: List<File>,
        effectiveExclusions: List<String>,
        allowedRoots: List<String>,
        beforeEachDelete: ((File) -> Unit)? = null
    ): DeleteOutcome {
        var deletedCount = 0
        var freedBytes = 0L
        val failedPaths = mutableListOf<String>()
        val skippedUnsafe = mutableListOf<String>()
        val skippedMissing = mutableListOf<String>()

        for (item in items) {
            beforeEachDelete?.invoke(item)
            // Immediate pre-delete revalidation to narrow concurrent-mutation (TOCTOU) window.
            if (!item.exists()) {
                skippedMissing.add(item.absolutePath)
                continue
            }
            if (item.path.contains("..") ||
                !isSafeDeletionTarget(item, allowedRoots, effectiveExclusions)
            ) {
                skippedUnsafe.add(item.absolutePath)
                // Stop immediately instead of continuing past a runtime safety failure.
                return DeleteOutcome(
                    allSucceeded = false,
                    deletedCount = deletedCount,
                    failedPaths = failedPaths,
                    skippedUnsafe = skippedUnsafe,
                    skippedMissing = skippedMissing,
                    freedBytes = freedBytes
                )
            }
            val sizeBefore = if (item.isFile) item.length().coerceAtLeast(0L) else 0L
            val ok = try {
                item.delete()
            } catch (_: Throwable) {
                false
            }
            if (ok) {
                deletedCount++
                freedBytes += sizeBefore
            } else {
                failedPaths.add(item.absolutePath)
                // Stop on partial failure so callers surface the exact stopping point.
                return DeleteOutcome(
                    allSucceeded = false,
                    deletedCount = deletedCount,
                    failedPaths = failedPaths,
                    skippedUnsafe = skippedUnsafe,
                    skippedMissing = skippedMissing,
                    freedBytes = freedBytes
                )
            }
        }

        return DeleteOutcome(
            allSucceeded = failedPaths.isEmpty() && skippedUnsafe.isEmpty() && skippedMissing.isEmpty(),
            deletedCount = deletedCount,
            failedPaths = failedPaths,
            skippedUnsafe = skippedUnsafe,
            skippedMissing = skippedMissing,
            freedBytes = freedBytes
        )
    }

    /**
     * Safely deletes a file or directory tree using bounded iterative traversal,
     * pre-validation, and immediate per-item pre-delete revalidation.
     * Reports exact freed bytes (files actually deleted) and exact failure/skip lists.
     */
    fun safeDeleteDetailed(
        target: File,
        exclusions: List<String>,
        allowedRoots: List<String> = emptyList(),
        maxDepth: Int = DEFAULT_MAX_DELETE_DEPTH,
        maxEntries: Int = DEFAULT_MAX_DELETE_ENTRIES,
        beforeEachDelete: ((File) -> Unit)? = null
    ): DeleteOutcome {
        val effective = mergeDefaultExclusions(exclusions)
        if (!target.exists()) {
            return DeleteOutcome(
                allSucceeded = false,
                deletedCount = 0,
                failedPaths = emptyList(),
                skippedUnsafe = emptyList(),
                skippedMissing = listOf(target.absolutePath),
                freedBytes = 0L
            )
        }
        val items = collectVerifiedPostOrder(
            roots = listOf(target),
            effectiveExclusions = effective,
            allowedRoots = allowedRoots,
            maxDepth = maxDepth,
            maxEntries = maxEntries
        ) ?: return DeleteOutcome(
            allSucceeded = false,
            deletedCount = 0,
            failedPaths = emptyList(),
            skippedUnsafe = listOf(target.absolutePath),
            skippedMissing = emptyList(),
            freedBytes = 0L
        )
        return deleteCollectedVerified(items, effective, allowedRoots, beforeEachDelete)
    }

    fun safeDeleteFileOrDir(
        target: File,
        exclusions: List<String>,
        allowedRoots: List<String> = emptyList(),
        maxDepth: Int = DEFAULT_MAX_DELETE_DEPTH,
        maxEntries: Int = DEFAULT_MAX_DELETE_ENTRIES
    ): Boolean = safeDeleteDetailed(target, exclusions, allowedRoots, maxDepth, maxEntries).allSucceeded

    /**
     * Safely empties a directory's contents (e.g. Android/data/<pkg>/cache) while preserving
     * the directory itself. Uses bounded iterative traversal and immediate per-item revalidation.
     */
    fun safeDeleteChildrenDetailed(
        dir: File,
        exclusions: List<String>,
        allowedRoots: List<String> = emptyList(),
        maxDepth: Int = DEFAULT_MAX_DELETE_DEPTH,
        maxEntries: Int = DEFAULT_MAX_DELETE_ENTRIES
    ): DeleteOutcome {
        val effective = mergeDefaultExclusions(exclusions)
        if (!dir.isDirectory || !isSafeDeletionTarget(dir, allowedRoots, effective)) {
            return DeleteOutcome(
                allSucceeded = false,
                deletedCount = 0,
                failedPaths = emptyList(),
                skippedUnsafe = listOf(dir.absolutePath),
                skippedMissing = emptyList(),
                freedBytes = 0L
            )
        }
        val children = try {
            dir.listFiles()
        } catch (_: SecurityException) {
            null
        } ?: return DeleteOutcome(
            allSucceeded = false,
            deletedCount = 0,
            failedPaths = listOf(dir.absolutePath),
            skippedUnsafe = emptyList(),
            skippedMissing = emptyList(),
            freedBytes = 0L
        )
        if (children.isEmpty()) {
            return DeleteOutcome(true, 0, emptyList(), emptyList(), emptyList(), 0L)
        }
        val items = collectVerifiedPostOrder(
            roots = children.toList(),
            effectiveExclusions = effective,
            allowedRoots = allowedRoots,
            maxDepth = maxDepth,
            maxEntries = maxEntries
        ) ?: return DeleteOutcome(
            allSucceeded = false,
            deletedCount = 0,
            failedPaths = emptyList(),
            skippedUnsafe = listOf(dir.absolutePath),
            skippedMissing = emptyList(),
            freedBytes = 0L
        )
        return deleteCollectedVerified(items, effective, allowedRoots)
    }

    fun safeDeleteChildren(
        dir: File,
        exclusions: List<String>,
        allowedRoots: List<String> = emptyList(),
        maxDepth: Int = DEFAULT_MAX_DELETE_DEPTH,
        maxEntries: Int = DEFAULT_MAX_DELETE_ENTRIES
    ): Boolean = safeDeleteChildrenDetailed(dir, exclusions, allowedRoots, maxDepth, maxEntries).allSucceeded

    fun safeDirSize(dir: File, maxDepth: Int = 8, maxFiles: Int = 20_000): Long {
        if (!dir.isDirectory || isSymlink(dir)) return 0L
        var total = 0L
        var visited = 0
        val stack = ArrayDeque<Pair<File, Int>>()
        stack.add(dir to 0)
        while (stack.isNotEmpty() && visited < maxFiles) {
            val (current, depth) = stack.removeLast()
            if (depth > maxDepth) continue
            val children = try {
                current.listFiles()
            } catch (_: SecurityException) {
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
}
