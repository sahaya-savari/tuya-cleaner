package com.siftix.siftix

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SimilarPhotoGroupingTest {
    @Test
    fun returnsEveryGroupBeyondTheFormerFortyGroupLimit() {
        val hashes = buildList {
            repeat(45) { index ->
                val base = index.toLong() * -7046029254386353131L
                add(base)
                add(base xor 1L)
            }
        }

        val groups = SimilarPhotoGrouping.groupIndices(hashes, maxDistance = 1)

        assertEquals(45, groups?.size)
        assertEquals(List(45) { 2 }, groups?.map { it.size })
    }

    @Test
    fun chunkIndexFindsHashesWithinTheConfiguredDistance() {
        val left = 0L
        val right = (1L shl 1) or (1L shl 5) or (1L shl 17) or (1L shl 42)

        val groups = SimilarPhotoGrouping.groupIndices(
            listOf(left, right),
            maxDistance = 4,
        )

        assertEquals(listOf(listOf(0, 1)), groups)
    }

    @Test
    fun cancelledGroupingReturnsNoPartialResult() {
        val groups = SimilarPhotoGrouping.groupIndices(
            listOf(0L, 1L),
            maxDistance = 1,
            isCancelled = { true },
        )

        assertNull(groups)
    }
}
