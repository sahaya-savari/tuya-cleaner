package com.siftix.siftix

/** Explains how strongly a package-shaped public folder resembles an uninstall leftover. */
internal object CorpseConfidence {
    data class Assessment(val level: String, val reason: String)

    fun assess(path: String, source: String): Assessment {
        val normalized = PathSafety.normalizePath(path).lowercase()
        return when {
            source == "shizuku" &&
                (normalized.contains("/android/data/") || normalized.contains("/android/obb/")) ->
                Assessment(
                    "likely",
                    "The folder name matches a package, and that package was not found in the visible Android profiles during this scan. Confirm it is an app leftover before removing it."
                )

            normalized.contains("/android/media/") ->
                Assessment(
                    "possible",
                    "This is a package-shaped Android/media folder. That location can also contain user media, so inspect its contents before removal."
                )

            else ->
                Assessment(
                    "possible",
                    "The folder name looks like a package name, but the available scan could not establish that it belongs to an uninstalled app. Review its contents."
                )
        }
    }
}
