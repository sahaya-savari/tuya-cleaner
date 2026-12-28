package com.siftix.siftix

/** Groups perceptual hashes without comparing every image pair. */
internal object SimilarPhotoGrouping {
    /**
     * Returns disjoint groups whose members are within [maxDistance] bits of
     * the group's first hash. A null result means the caller cancelled.
     */
    fun groupIndices(
        hashes: List<Long>,
        maxDistance: Int,
        isCancelled: () -> Boolean = { false },
        onProgress: (Int) -> Unit = {}
    ): List<List<Int>>? {
        if (hashes.size < 2) return emptyList()
        val distance = maxDistance.coerceIn(1, 16)
        val chunkCount = distance + 1
        val chunkWidths = List(chunkCount) { index ->
            64 / chunkCount + if (index < 64 % chunkCount) 1 else 0
        }
        val chunkOffsets = IntArray(chunkCount)
        var offset = 0
        for (index in chunkWidths.indices) {
            chunkOffsets[index] = offset
            offset += chunkWidths[index]
        }
        val buckets = HashMap<Long, MutableList<Int>>()
        val used = BooleanArray(hashes.size)
        val groups = ArrayList<List<Int>>()

        // Index every hash first. Grouping only against later indices then
        // preserves the previous earliest-file-as-anchor keeper behavior.
        for (index in hashes.indices) {
            if (isCancelled()) return null
            for (chunk in 0 until chunkCount) {
                val width = chunkWidths[chunk]
                val mask = (1L shl width) - 1L
                val part = (hashes[index] ushr chunkOffsets[chunk]) and mask
                val key = (chunk.toLong() shl 32) or part
                buckets.getOrPut(key) { ArrayList() }.add(index)
            }
            if (index % 16 == 0) onProgress(index)
        }

        for (index in hashes.indices) {
            if (isCancelled()) return null
            if (index % 16 == 0) onProgress(hashes.size + index)
            if (used[index]) continue
            val candidates = LinkedHashSet<Int>()
            for (chunk in 0 until chunkCount) {
                val width = chunkWidths[chunk]
                val mask = (1L shl width) - 1L
                val part = (hashes[index] ushr chunkOffsets[chunk]) and mask
                val key = (chunk.toLong() shl 32) or part
                buckets[key]?.let(candidates::addAll)
            }
            val members = ArrayList<Int>()
            members.add(index)
            for (candidate in candidates.sorted()) {
                if (candidate <= index || used[candidate]) continue
                if (java.lang.Long.bitCount(hashes[index] xor hashes[candidate]) <= distance) {
                    used[candidate] = true
                    members.add(candidate)
                }
            }
            if (members.size > 1) {
                used[index] = true
                groups.add(members)
            }
        }
        onProgress(hashes.size * 2)
        return groups
    }
}
