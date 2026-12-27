package com.siftix.siftix

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CorpseConfidenceTest {
    @Test
    fun shizukuPackageDirsAreLikelyButStillRequireReview() {
        val assessment = CorpseConfidence.assess(
            "/storage/emulated/0/Android/data/com.example.oldapp",
            "shizuku"
        )

        assertEquals("likely", assessment.level)
        assertTrue(assessment.reason.contains("visible Android profiles"))
    }

    @Test
    fun mediaAndUnclassifiedFoldersStayPossible() {
        val media = CorpseConfidence.assess(
            "/storage/emulated/0/Android/media/com.example.photos",
            "shizuku"
        )
        val unknown = CorpseConfidence.assess("/storage/emulated/0/Android/obb/com.example.old", "standard")

        assertEquals("possible", media.level)
        assertTrue(media.reason.contains("user media"))
        assertEquals("possible", unknown.level)
    }
}
