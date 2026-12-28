package com.siftix.siftix

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class MessengerMediaCacheScannerTest {
    @get:Rule
    val tempFolder = TemporaryFolder()

    @Test
    fun scanIncludesAccessibleRemovableCandidatesAndAppliesExclusions() {
        val primary = tempFolder.newFolder("primary")
        val removable = tempFolder.newFolder("ABCD-1234")
        val internalStatuses = File(primary, "Android/media/com.whatsapp/WhatsApp/Media/.Statuses")
            .apply { mkdirs() }
        File(internalStatuses, "internal.tmp").writeBytes(byteArrayOf(1, 2))
        val removableTelegram = File(
            removable,
            "Android/media/org.telegram.messenger/Telegram/Telegram Images"
        ).apply { mkdirs() }
        File(removableTelegram, "removable.tmp").writeBytes(byteArrayOf(1, 2, 3, 4))
        val excluded = File(removable, "Android/media/com.whatsapp/WhatsApp/Media/.Statuses")
            .apply { mkdirs() }
        File(excluded, "excluded.tmp").writeBytes(byteArrayOf(1))

        val results = MessengerMediaCacheScanner.scan(
            primaryRoot = primary,
            scanRoots = listOf(primary, removable),
            candidateSubpaths = listOf(
                "Android/media/com.whatsapp/WhatsApp/Media/.Statuses" to "WhatsApp cached statuses",
                "Android/media/org.telegram.messenger/Telegram/Telegram Images" to "Telegram cached images"
            ),
            exclusions = listOf(excluded.absolutePath)
        )

        assertEquals(2, results.size)
        assertTrue(results.any { it.path == internalStatuses.absolutePath })
        val sdResult = results.single { it.path == removableTelegram.absolutePath }
        assertEquals(4L, sdResult.sizeBytes)
        assertTrue(sdResult.label.contains("ABCD-1234"))
        assertTrue(results.none { it.path == excluded.absolutePath })
    }
}
