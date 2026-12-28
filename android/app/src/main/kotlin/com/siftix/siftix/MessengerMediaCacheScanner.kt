package com.siftix.siftix

import java.io.File

/** Resolves explicitly known Android/media cache candidates across accessible shared volumes. */
internal object MessengerMediaCacheScanner {
    internal data class Candidate(
        val label: String,
        val path: String,
        val sizeBytes: Long
    )

    fun scan(
        primaryRoot: File,
        scanRoots: List<File>,
        candidateSubpaths: List<Pair<String, String>>,
        exclusions: List<String>
    ): List<Candidate> {
        val primary = PathSafety.normalizePath(primaryRoot.absolutePath)
        val seen = mutableSetOf<String>()
        val candidates = mutableListOf<Candidate>()
        for (root in scanRoots) {
            for ((relativePath, label) in candidateSubpaths) {
                val directory = File(root, relativePath)
                if (!directory.isDirectory || PathSafety.isSymlink(directory)) continue
                val path = PathSafety.normalizePath(directory.absolutePath)
                if (!seen.add(path) || PathSafety.isExcluded(path, exclusions)) continue
                val size = PathSafety.safeDirSize(directory)
                if (size <= 0L) continue
                val volumeLabel = if (PathSafety.normalizePath(root.absolutePath) == primary) {
                    label
                } else {
                    "$label (${root.name})"
                }
                candidates.add(Candidate(volumeLabel, directory.absolutePath, size))
            }
        }
        return candidates.sortedByDescending { it.sizeBytes }
    }
}
