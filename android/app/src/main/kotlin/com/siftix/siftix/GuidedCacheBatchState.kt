package com.siftix.siftix

/** Process-local state for the explicitly user-started guided cache queue. */
internal class GuidedCacheBatchState {
    data class Snapshot(
        val active: Boolean,
        val index: Int,
        val total: Int,
        val cleared: Int,
        val skipped: Int,
        val completionPending: Boolean,
        val currentPackage: String?,
        val packages: List<String>
    )

    private var packages: List<String> = emptyList()
    private var index = 0
    private var cleared = 0
    private var skipped = 0
    private var active = false
    private var completionPending = false

    @Synchronized
    fun start(packages: List<String>): Snapshot {
        this.packages = packages.toList()
        index = 0
        cleared = 0
        skipped = 0
        active = this.packages.isNotEmpty()
        completionPending = false
        return snapshot()
    }

    @Synchronized
    fun restore(packages: List<String>, index: Int, cleared: Int, skipped: Int): Snapshot {
        this.packages = packages.toList()
        this.index = index.coerceIn(0, this.packages.size)
        this.cleared = cleared.coerceIn(0, this.index)
        this.skipped = skipped.coerceIn(0, this.index - this.cleared)
        active = this.index < this.packages.size
        // A delayed completion callback cannot survive process recreation.
        completionPending = false
        return snapshot()
    }

    @Synchronized
    fun markCompletionPending(): Boolean {
        if (!active || currentPackage() == null || completionPending) return false
        completionPending = true
        return true
    }

    @Synchronized
    fun completeCurrent(): Boolean {
        if (!active || !completionPending || currentPackage() == null) return false
        completionPending = false
        cleared++
        index++
        active = index < packages.size
        return true
    }

    @Synchronized
    fun skipCurrent(): Boolean {
        if (!active || completionPending || currentPackage() == null) return false
        skipped++
        index++
        active = index < packages.size
        return true
    }

    @Synchronized
    fun retryCurrent(): String? =
        if (active && !completionPending) currentPackage() else null

    @Synchronized
    fun stop(): Snapshot {
        active = false
        completionPending = false
        return snapshot()
    }

    @Synchronized
    fun snapshot(): Snapshot = Snapshot(
        active = active,
        index = index,
        total = packages.size,
        cleared = cleared,
        skipped = skipped,
        completionPending = completionPending,
        currentPackage = currentPackage(),
        packages = packages.toList()
    )

    private fun currentPackage(): String? =
        if (active) packages.getOrNull(index) else null
}
