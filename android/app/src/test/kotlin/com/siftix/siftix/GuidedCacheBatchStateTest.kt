package com.siftix.siftix

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GuidedCacheBatchStateTest {
    @Test
    fun completionAdvancesOnlyOnceAndFinishesAtTheEnd() {
        val state = GuidedCacheBatchState()
        val started = state.start(listOf("app.one", "app.two"))

        assertTrue(started.active)
        assertEquals("app.one", started.currentPackage)
        assertTrue(state.markCompletionPending())
        assertFalse(state.markCompletionPending())
        assertNull(state.retryCurrent())
        assertTrue(state.completeCurrent())
        assertFalse(state.completeCurrent())

        val next = state.snapshot()
        assertEquals("app.two", next.currentPackage)
        assertEquals(1, next.cleared)
        assertTrue(state.markCompletionPending())
        assertTrue(state.completeCurrent())

        val finished = state.snapshot()
        assertFalse(finished.active)
        assertNull(finished.currentPackage)
        assertEquals(2, finished.cleared)
    }

    @Test
    fun skipAndRetryRespectCurrentQueueState() {
        val state = GuidedCacheBatchState()
        state.start(listOf("app.one", "app.two", "app.three"))

        assertEquals("app.one", state.retryCurrent())
        assertTrue(state.skipCurrent())
        assertTrue(state.skipCurrent())
        assertEquals("app.three", state.retryCurrent())

        val progress = state.snapshot()
        assertEquals(2, progress.skipped)
        assertEquals(2, progress.index)
        assertEquals(3, progress.total)
    }

    @Test
    fun stoppingInvalidatesPendingCompletionAndPreservesCounts() {
        val state = GuidedCacheBatchState()
        state.start(listOf("app.one", "app.two"))
        state.markCompletionPending()

        val stopped = state.stop()

        assertFalse(stopped.active)
        assertFalse(stopped.completionPending)
        assertEquals(0, stopped.cleared)
        assertFalse(state.completeCurrent())
        assertNull(state.retryCurrent())
    }

    @Test
    fun restoreResumesAtSavedAppAndDropsStalePendingCompletion() {
        val state = GuidedCacheBatchState()
        state.start(listOf("app.one", "app.two", "app.three"))
        state.skipCurrent()
        state.markCompletionPending()

        val recovered = GuidedCacheBatchState()
        val snapshot = state.snapshot()
        val restored = recovered.restore(
            packages = snapshot.packages,
            index = snapshot.index,
            cleared = snapshot.cleared,
            skipped = snapshot.skipped
        )

        assertTrue(restored.active)
        assertEquals("app.two", restored.currentPackage)
        assertFalse(restored.completionPending)
        assertEquals("app.two", recovered.retryCurrent())
        assertEquals(1, restored.skipped)
    }

    @Test
    fun emptyQueueIsImmediatelyInactive() {
        val state = GuidedCacheBatchState()

        val empty = state.start(emptyList())

        assertFalse(empty.active)
        assertEquals(0, empty.total)
        assertNull(empty.currentPackage)
    }
}
