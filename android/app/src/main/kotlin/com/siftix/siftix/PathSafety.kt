package com.siftix.siftix

import android.os.Build
import java.io.File
import java.nio.file.Files

/**
 * Shared filesystem safety utilities used by every scanner and deleter.
 * All paths are normalized before exclusion matching to prevent traversal
 * and symlink escape bugs.
 */
object PathSafety {

    val PROTECTED_STANDARD_DIRS: Set<String> = setOf(
        "android", "alarms", "audiobooks", "backup", "backups", "camera",
        "dcim", "documents", "download", "downloads", "movies", "music",
        "notifications", "photos", "pictures", "podcasts", "recordings",
        "recover", "recovery", "ringtones", "twrp", "video", ".stfolder",
        "asec", "cache", "data", "files", "media", "mnt", "obb", "secure", "shell"
    )

    val BACKUP_DIR_KEYWORDS: Set<String> = setOf(
        "backup", "backups", "recover", "recovery", "twrp"
    )

    /**
     * Strict Android package-name pattern (e.g. com.example.app).
     * Prevents CorpseFinder from ever matching dotfiles like ".thumbnails"
     * or arbitrary user folders like "photos.2026".
     */
    private val PACKAGE_NAME_REGEX = Regex("^[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+$")

    fun isLikelyPackageName(name: String): Boolean {
        if (name.startsWith(".") || name.endsWith(".")) return false
        return PACKAGE_NAME_REGEX.matches(name)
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

    fun isSymlink(file: File): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Files.isSymbolicLink(file.toPath())
            } else {
                val canon = file.canonicalFile
                val abs = file.absoluteFile
                canon != abs
            }
        } catch (_: Exception) {
            // Fail closed: treat unreadable link targets as unsafe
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

    /**
     * Matches canonicalized paths against user exclusions:
     * - Full/prefix paths (starting with '/'): segment-safe prefix match.
     * - Plain keywords: case-insensitive path-segment match (or exact substring
     *   only when the rule itself contains '/').
     */
    fun isExcluded(rawPath: String, exclusions: List<String>): Boolean {
        if (exclusions.isEmpty()) return false
        val normalized = normalizePath(rawPath).lowercase()
        if (normalized.isEmpty()) return true
        val segments = normalized.split('/').filter { it.isNotEmpty() }

        for (rawRule in exclusions) {
            val rule = rawRule.trim().replace('\\', '/').trimEnd('/').lowercase()
            if (rule.isEmpty()) continue

            if (rule.startsWith("/")) {
                if (normalized == rule || normalized.startsWith("$rule/")) return true
            } else if (rule.contains("/")) {
                if (normalized.contains("/$rule/") || normalized.endsWith("/$rule")) return true
            } else {
                if (rule in segments) return true
            }
        }
        return false
    }

    /**
     * Rejects paths containing parent traversal segments or targeting root/system areas.
     */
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

    /**
     * Iterative directory size calculation with symlink & depth protection.
     */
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
