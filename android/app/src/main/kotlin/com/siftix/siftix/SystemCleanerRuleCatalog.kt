package com.siftix.siftix

/** Tuya-owned, offline explanations for shared-storage cleaner heuristics. */
internal object SystemCleanerRuleCatalog {
    const val VERSION = 1

    internal fun shouldReportOsClutter(sizeBytes: Long): Boolean = sizeBytes > 0L

    private const val STALE_PARTIAL_DOWNLOAD_AGE_MS = 7L * 24L * 60L * 60L * 1000L
    private const val STALE_TEMP_FILE_AGE_MS = 7L * 24L * 60L * 60L * 1000L
    private const val STALE_LOG_AGE_MS = 14L * 24L * 60L * 60L * 1000L

    internal data class RuleInfo(
        val title: String,
        val explanation: String,
        val provenance: String,
        val reviewRequired: Boolean
    )

    private const val TUYA_HEURISTIC = "Tuya-authored local filename/path heuristic; not a platform guarantee."

    private val rules = mapOf(
        "thumbnails" to RuleInfo(
            title = "Thumbnail cache",
            explanation = "A thumbnail folder can usually be rebuilt by the app or gallery that created it.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = false
        ),
        "lost_dir" to RuleInfo(
            title = "Recovery fragments",
            explanation = "LOST.DIR can contain recoverable user files. Review every match before removal.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        ),
        "ad_cache" to RuleInfo(
            title = "Possible advertising cache",
            explanation = "The folder name resembles a known advertising cache location; contents may still matter to its app.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        ),
        "os_clutter" to RuleInfo(
            title = "Operating-system metadata",
            explanation = "A known desktop or filesystem metadata name matched. Check the path before removal.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = false
        ),
        "trashed" to RuleInfo(
            title = "Trashed media marker",
            explanation = "This item appears to be in a media trash state. Review it before permanently removing it.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        ),
        "temp_files" to RuleInfo(
            title = "Old temporary file",
            explanation = "A temporary-file extension matched and the file is at least seven days old. It may still be user data.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        ),
        "partial_downloads" to RuleInfo(
            title = "Old incomplete download",
            explanation = "A common partial-download suffix matched and the file is at least seven days old. Confirm the download is abandoned.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        ),
        "log_files" to RuleInfo(
            title = "Old log file",
            explanation = "A log-like file is at least fourteen days old and is outside recognized browser database paths. Logs can still be useful.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        ),
        "superfluous_apk" to RuleInfo(
            title = "Possibly redundant installer",
            explanation = "Package/version metadata or age suggests this installer may be redundant. Review the file before removal.",
            provenance = "Tuya compares local APK metadata with installed package versions and applies an age heuristic.",
            reviewRequired = true
        ),
        "empty_dir" to RuleInfo(
            title = "Empty folder",
            explanation = "The folder appeared empty during scanning. Its contents can change before cleanup.",
            provenance = "Tuya checks the folder listing at scan time; deletion rechecks the target.",
            reviewRequired = false
        ),
        "app_media_cache" to RuleInfo(
            title = "Possible app media cache",
            explanation = "A known public media-cache location matched. Review the app and files before removal.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        )
    )

    fun info(ruleId: String): RuleInfo {
        if (ruleId.startsWith("custom:")) {
            return RuleInfo(
                title = "Your custom rule",
                explanation = "This candidate matched a rule you created. Check the path and match before removing it.",
                provenance = "User-created rule stored in Tuya settings.",
                reviewRequired = true
            )
        }
        return rules[ruleId] ?: RuleInfo(
            title = "Unclassified candidate",
            explanation = "No built-in explanation is available for this candidate. Review it before removal.",
            provenance = TUYA_HEURISTIC,
            reviewRequired = true
        )
    }

    fun isStalePartialDownload(fileName: String, ageMs: Long): Boolean =
        ageMs >= STALE_PARTIAL_DOWNLOAD_AGE_MS &&
            PARTIAL_DOWNLOAD_SUFFIXES.any { fileName.lowercase().endsWith(it) }

    fun isStaleTemporaryFile(ageMs: Long): Boolean = ageMs >= STALE_TEMP_FILE_AGE_MS

    fun isStaleLogFile(ageMs: Long): Boolean = ageMs >= STALE_LOG_AGE_MS

    private val PARTIAL_DOWNLOAD_SUFFIXES = setOf(".part", ".partial", ".download", ".crdownload")
}
