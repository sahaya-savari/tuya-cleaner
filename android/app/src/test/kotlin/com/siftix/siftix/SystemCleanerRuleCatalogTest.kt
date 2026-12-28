package com.siftix.siftix

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SystemCleanerRuleCatalogTest {
    @Test
    fun emptyOsClutterIsNotReportedAsReclaimable() {
        assertFalse(SystemCleanerRuleCatalog.shouldReportOsClutter(0L))
        assertFalse(SystemCleanerRuleCatalog.shouldReportOsClutter(-1L))
        assertTrue(SystemCleanerRuleCatalog.shouldReportOsClutter(1L))
    }

    @Test
    fun catalogExplainsBuiltInAndCustomRules() {
        val builtIn = SystemCleanerRuleCatalog.info("partial_downloads")
        assertEquals("Old incomplete download", builtIn.title)
        assertTrue(builtIn.explanation.isNotBlank())
        assertTrue(builtIn.provenance.contains("Tuya-authored"))
        assertTrue(builtIn.reviewRequired)

        val custom = SystemCleanerRuleCatalog.info("custom:crash-dumps")
        assertEquals("Your custom rule", custom.title)
        assertTrue(custom.reviewRequired)
    }

    @Test
    fun partialDownloadsNeedKnownSuffixAndSevenDaysOfAge() {
        val sevenDays = 7L * 24L * 60L * 60L * 1000L

        assertTrue(SystemCleanerRuleCatalog.isStalePartialDownload("photo.PART", sevenDays))
        assertTrue(SystemCleanerRuleCatalog.isStalePartialDownload("video.crdownload", sevenDays + 1))
        assertFalse(SystemCleanerRuleCatalog.isStalePartialDownload("photo.part", sevenDays - 1))
        assertFalse(SystemCleanerRuleCatalog.isStalePartialDownload("notes.txt", sevenDays * 2))
    }

    @Test
    fun temporaryAndLogRulesWaitForTheirAgeThresholds() {
        val sevenDays = 7L * 24L * 60L * 60L * 1000L
        val fourteenDays = 14L * 24L * 60L * 60L * 1000L

        assertFalse(SystemCleanerRuleCatalog.isStaleTemporaryFile(sevenDays - 1))
        assertTrue(SystemCleanerRuleCatalog.isStaleTemporaryFile(sevenDays))
        assertFalse(SystemCleanerRuleCatalog.isStaleLogFile(fourteenDays - 1))
        assertTrue(SystemCleanerRuleCatalog.isStaleLogFile(fourteenDays))
    }
}
