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

    val MEDIA_EXTENSIONS: Set<String> = setOf(
        "jpg", "jpeg", "png", "webp", "heic", "heif", "gif", "bmp", "avif",
        "mp4", "mkv", "mov", "webm", "avi", "3gp",
        "mp3", "m4a", "wav", "flac", "ogg", "opus", "aac"
    )

    private val PACKAGE_NAME_REGEX = Regex("^[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+$")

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
