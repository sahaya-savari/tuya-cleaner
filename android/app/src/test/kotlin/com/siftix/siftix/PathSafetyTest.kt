package com.siftix.siftix

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class PathSafetyTest {

    @get:Rule
    val tempFolder = TemporaryFolder()

    @Test
    fun isLikelyPackageName_validatesPackageShape() {
        assertTrue(PathSafety.isLikelyPackageName("com.example.app"))
        assertTrue(PathSafety.isLikelyPackageName("org.telegram.messenger"))
        assertFalse(PathSafety.isLikelyPackageName("Downloads"))
        assertFalse(PathSafety.isLikelyPackageName(".hidden.pkg"))
        assertFalse(PathSafety.isLikelyPackageName("com.example."))
        assertFalse(PathSafety.isLikelyPackageName("../etc.passwd"))
    }

    @Test
    fun isProtectedCorpseName_protectsSystemNamespaces() {
        assertTrue(PathSafety.isProtectedCorpseName("com.android.systemui"))
        assertTrue(PathSafety.isProtectedCorpseName("com.google.android.gms"))
        assertTrue(PathSafety.isProtectedCorpseName("com.samsung.android.gallery"))
        assertTrue(PathSafety.isProtectedCorpseName("android.media"))
        assertFalse(PathSafety.isProtectedCorpseName("com.example.uninstalled"))
    }

    @Test
    fun isMediaFile_detectsKnownExtensionsCaseInsensitively() {
        assertTrue(PathSafety.isMediaFile("/DCIM/IMG_001.JPG"))
        assertTrue(PathSafety.isMediaFile("/Movies/clip.mp4"))
        assertTrue(PathSafety.isMediaFile("/Music/song.flac"))
        assertFalse(PathSafety.isMediaFile("/Download/app.apk"))
        assertFalse(PathSafety.isMediaFile("/Documents/notes.txt"))
    }

    @Test
    fun isExcluded_enforcesPathBoundaries() {
        val root = tempFolder.newFolder("excl_root")
        val docs = File(root, "Documents")
        val docsBackup = File(root, "DocumentsBackup")
        val rules = listOf(docs.absolutePath, "WhatsApp/Databases", ".nomedia_keep")
        assertTrue(PathSafety.isExcluded(File(docs, "report.pdf").absolutePath, rules))
        assertFalse(PathSafety.isExcluded(File(docsBackup, "tmp.log").absolutePath, rules))
        assertTrue(PathSafety.isExcluded("/Android/media/com.whatsapp/WhatsApp/Databases/msgstore.db", rules))
        assertTrue(PathSafety.isExcluded("/foo/.nomedia_keep/a.bin", rules))
        assertFalse(PathSafety.isExcluded("/foo/nomedia_keep_other/a.bin", rules))
    }

    @Test
    fun isExcluded_leadingSlashRuleMatchesStorageRelativePathWithoutPrefixCollision() {
        val rule = listOf("/DCIM/Camera")
        assertTrue(
            PathSafety.isExcluded(
                "/storage/emulated/0/DCIM/Camera/IMG_20261227.jpg",
                rule
            )
        )
        assertFalse(
            PathSafety.isExcluded(
                "/storage/emulated/0/DCIM/CameraBackup/IMG_20261227.jpg",
                rule
            )
        )
    }

    @Test
    fun isAndroidDataCacheDir_acceptsFilesCacheButRejectsSiblingPaths() {
        assertTrue(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/data/com.example.app/cache"))
        assertTrue(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/data/com.example.app/files/cache"))
        assertFalse(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/data/com.example.app/files/cache-backup"))
        assertFalse(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/media/com.example.app/files/cache"))
    }

    @Test
    fun androidRootsForMountedStorageVolumes_onlyAcceptsUuidDirectories() {
        val storage = tempFolder.newFolder("storage")
        tempFolder.newFolder("storage/ABCD-1234")
        tempFolder.newFolder("storage/ef01-2345")
        tempFolder.newFolder("storage/DEAD-BEEF")
        tempFolder.newFolder("storage/emulated")
        tempFolder.newFolder("storage/self")
        tempFolder.newFolder("storage/not-a-volume")

        val roots = PathSafety.androidRootsForMountedStorageVolumes(
            storage,
            File(storage, "ABCD-1234").absolutePath,
            setOf(File(storage, "ABCD-1234").absolutePath, File(storage, "ef01-2345").absolutePath)
        )

        assertEquals(
            listOf(
                PathSafety.normalizePath("${tempFolder.root.absolutePath}/storage/ef01-2345/Android/data"),
                PathSafety.normalizePath("${tempFolder.root.absolutePath}/storage/ef01-2345/Android/obb"),
                PathSafety.normalizePath("${tempFolder.root.absolutePath}/storage/ef01-2345/Android/media")
            ).sorted(),
            roots.sorted()
        )
    }

    @Test
    fun sharedRootFromAppSpecificExternalPath_extractsOnlyAndroidDataFilesRoots() {
        assertEquals(
            "/storage/ABCD-1234",
            PathSafety.sharedRootFromAppSpecificExternalPath(
                "/storage/ABCD-1234/Android/data/com.example.tuya/files"
            )
        )
        assertEquals(
            "/storage/ABCD-1234",
            PathSafety.sharedRootFromAppSpecificExternalPath(
                "/storage/ABCD-1234/Android/data/com.example.tuya/files/nested"
            )
        )
        assertEquals(null, PathSafety.sharedRootFromAppSpecificExternalPath("/storage/ABCD-1234/Android/obb/com.example.tuya"))
        assertEquals(null, PathSafety.sharedRootFromAppSpecificExternalPath("/storage/ABCD-1234/Android/data"))
        assertEquals(null, PathSafety.sharedRootFromAppSpecificExternalPath("/Android/data/com.example.tuya/files"))
    }

    @Test
    fun isSafeDeletionTarget_blocksTraversalOutsideRootAndExcluded() {
        val root = tempFolder.newFolder("storage")
        val safeFile = File(root, "temp/cache.tmp").apply {
            parentFile?.mkdirs()
            writeBytes(ByteArray(128))
        }
        val docsFile = File(root, "Documents/tax.pdf").apply {
            parentFile?.mkdirs()
            writeBytes(ByteArray(64))
        }
        val outside = tempFolder.newFile("outside.tmp")

        val allowedRoots = listOf(root.absolutePath)
        val exclusions = listOf("${root.absolutePath}/Documents")

        assertTrue(PathSafety.isSafeDeletionTarget(safeFile, allowedRoots, exclusions))
        assertFalse(PathSafety.isSafeDeletionTarget(docsFile, allowedRoots, exclusions))
        assertFalse(PathSafety.isSafeDeletionTarget(outside, allowedRoots, exclusions))
        assertFalse(
            PathSafety.isSafeDeletionTarget(
                File("${root.absolutePath}/temp/../outside.tmp"),
                allowedRoots,
                exclusions
            )
        )
        assertFalse(PathSafety.isSafeDeletionTarget(File("/"), allowedRoots, exclusions))
    }

    @Test
    fun isSafeDeletionTarget_acceptsMediaOnExplicitRemovableRootOnly() {
        val primary = tempFolder.newFolder("internal")
        val removable = tempFolder.newFolder("sd-card")
        val sdImage = File(removable, "DCIM/Camera/fixture.jpg").apply {
            parentFile?.mkdirs()
            writeBytes(byteArrayOf(1, 2, 3))
        }
        val roots = listOf(primary.absolutePath, removable.absolutePath)

        assertTrue(PathSafety.isSafeDeletionTarget(sdImage, roots, emptyList()))
        assertFalse(PathSafety.isSafeDeletionTarget(sdImage, listOf(primary.absolutePath), emptyList()))
        assertFalse(
            PathSafety.isSafeDeletionTarget(
                sdImage,
                roots,
                listOf("${removable.absolutePath}/DCIM")
            )
        )
    }

    @Test
    fun safeDirSize_computesNestedFilesAndIgnoresMissingDir() {
        val dir = tempFolder.newFolder("nested")
        File(dir, "a.bin").writeBytes(ByteArray(100))
        File(dir, "sub/b.bin").apply {
            parentFile?.mkdirs()
            writeBytes(ByteArray(250))
        }
        assertEquals(350L, PathSafety.safeDirSize(dir))
        assertEquals(0L, PathSafety.safeDirSize(File(dir, "does_not_exist")))
    }

    @Test
    fun uniqueOutputFile_avoidsCollisionsAndPreservesExtension() {
        val dir = tempFolder.newFolder("unique_out")
        val first = PathSafety.uniqueOutputFile(dir, "photo_squeezed", "webp")
        assertEquals("photo_squeezed.webp", first.name)
        first.writeBytes(ByteArray(10))

        val second = PathSafety.uniqueOutputFile(dir, "photo_squeezed", "webp")
        assertEquals("photo_squeezed_1.webp", second.name)
        second.writeBytes(ByteArray(10))

        val third = PathSafety.uniqueOutputFile(dir, "photo_squeezed", "webp")
        assertEquals("photo_squeezed_2.webp", third.name)
    }

    @Test
    fun moveOrCopyVerified_movesFileAndRejectsEmptySource() {
        val dir = tempFolder.newFolder("move_verify")
        val src = File(dir, "temp.webp").apply { writeBytes(ByteArray(128) { 7 }) }
        val dst = File(dir, "final.webp")

        assertTrue(PathSafety.moveOrCopyVerified(src, dst))
        assertFalse(src.exists())
        assertTrue(dst.isFile && dst.length() == 128L)

        val empty = File(dir, "empty.webp").apply { writeBytes(ByteArray(0)) }
        val badDst = File(dir, "should_not_exist.webp")
        assertFalse(PathSafety.moveOrCopyVerified(empty, badDst))
        assertFalse(badDst.exists())
    }

    @Test
    fun safeDeleteFileOrDir_blocksExcludedChildInsideParentDir() {
        val root = tempFolder.newFolder("del_parent")
        val safeChild = File(root, "cache.tmp").apply { writeBytes(ByteArray(32)) }
        val protectedSub = File(root, "Documents").apply { mkdirs() }
        val protectedFile = File(protectedSub, "keep.pdf").apply { writeBytes(ByteArray(64)) }

        assertFalse(PathSafety.safeDeleteFileOrDir(root, listOf(protectedSub.absolutePath)))
        assertTrue(protectedFile.exists())
        assertTrue(safeChild.exists()) // pre-check guarantees zero partial deletion!

        val disposable = tempFolder.newFolder("disposable")
        File(disposable, "a.tmp").writeBytes(ByteArray(16))
        File(disposable, "sub/b.tmp").apply {
            parentFile?.mkdirs()
            writeBytes(ByteArray(24))
        }
        assertTrue(PathSafety.safeDeleteFileOrDir(disposable, listOf(protectedSub.absolutePath)))
        assertFalse(disposable.exists())
    }

    @Test
    fun isSafeUpdateRepo_validatesOwnerRepoFormat() {
        assertTrue(PathSafety.isSafeUpdateRepo("sahaya-savari/tuya-cleaner"))
        assertTrue(PathSafety.isSafeUpdateRepo("owner_1/repo.name"))
        assertFalse(PathSafety.isSafeUpdateRepo("../evil/repo"))
        assertFalse(PathSafety.isSafeUpdateRepo("owner/repo/extra"))
        assertFalse(PathSafety.isSafeUpdateRepo("https://evil.example/a/b"))
        assertFalse(PathSafety.isSafeUpdateRepo(""))
    }

    @Test
    fun isSafeExternalUrl_allowsOnlyHttpAndHttps() {
        assertTrue(PathSafety.isSafeExternalUrl("https://github.com/sahaya-savari/tuya-cleaner"))
        assertTrue(PathSafety.isSafeExternalUrl("http://example.com"))
        assertFalse(PathSafety.isSafeExternalUrl("file:///etc/passwd"))
        assertFalse(PathSafety.isSafeExternalUrl("javascript:alert(1)"))
        assertFalse(PathSafety.isSafeExternalUrl("intent://scan/#Intent;end"))
        assertFalse(PathSafety.isSafeExternalUrl(""))
    }

    @Test
    fun mergeDefaultExclusions_alwaysProtectsWhatsAppDatabasesAndDocuments() {
        val merged = PathSafety.mergeDefaultExclusions(emptyList())
        assertTrue(PathSafety.isExcluded("/storage/emulated/0/WhatsApp/Databases/msgstore.db", merged))
        assertTrue(PathSafety.isExcluded("/storage/emulated/0/Documents/passport.pdf", merged))
        assertFalse(PathSafety.isExcluded("/storage/emulated/0/Android/data/com.example.old/cache/a.tmp", merged))
    }

    @Test
    fun isAndroidDataCacheDir_andExtractPkg_rejectSpoofedPaths() {
        assertTrue(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/data/com.example.app/cache"))
        assertFalse(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/media/foo/data/bar/cache"))
        assertFalse(PathSafety.isAndroidDataCacheDir("/storage/emulated/0/Android/data/com.example.app/files"))
        assertEquals("com.example.app", PathSafety.extractAndroidPkgName("/storage/emulated/0/Android/data/com.example.app/cache"))
        assertEquals("com.old.game", PathSafety.extractAndroidPkgName("/storage/emulated/0/Android/obb/com.old.game/main.obb"))
    }

    @Test
    fun safeDeleteChildren_preservesCacheDirAndPreventsPartialDeletion() {
        val cacheDir = tempFolder.newFolder("mock_cache_unsafe")
        val firstTmp = File(cacheDir, "aaa_first.tmp").apply { writeBytes(ByteArray(16)) }
        val nestedDocs = File(cacheDir, "zzz_nested/Documents").apply { mkdirs() }
        val docFile = File(nestedDocs, "important.pdf").apply { writeBytes(ByteArray(64)) }

        // Even with empty caller exclusions, default /Documents protection aborts BEFORE deleting aaa_first.tmp
        assertFalse(PathSafety.safeDeleteChildren(cacheDir, emptyList()))
        assertTrue(firstTmp.exists())
        assertTrue(docFile.exists())
        assertTrue(cacheDir.isDirectory)

        val cleanCache = tempFolder.newFolder("mock_cache_clean")
        File(cleanCache, "one.tmp").writeBytes(ByteArray(12))
        File(cleanCache, "sub/two.tmp").apply {
            parentFile?.mkdirs()
            writeBytes(ByteArray(20))
        }
        assertTrue(PathSafety.safeDeleteChildren(cleanCache, emptyList()))
        assertTrue(cleanCache.isDirectory) // cache folder itself preserved
        assertTrue(cleanCache.listFiles()?.isEmpty() == true)
    }

    @Test
    fun safeDeleteFileOrDir_blocksDefaultWhatsAppDatabasesEvenWithEmptyExclusions() {
        val parent = tempFolder.newFolder("orphan_wa")
        val sibling = File(parent, "a_junk.tmp").apply { writeBytes(ByteArray(10)) }
        val waDb = File(parent, "WhatsApp/Databases/msgstore.db").apply {
            parentFile?.mkdirs()
            writeBytes(ByteArray(128))
        }
        assertFalse(PathSafety.safeDeleteFileOrDir(parent, emptyList()))
        assertTrue(sibling.exists())
        assertTrue(waDb.exists())
    }

    @Test
    fun safeDeleteFileOrDir_abortsOnSymlinkDescendantWhenSupported() {
        val parent = tempFolder.newFolder("sym_parent")
        val victim = tempFolder.newFile("outside_victim.txt").apply { writeText("DO NOT DELETE") }
        val regular = File(parent, "a_regular.tmp").apply { writeBytes(ByteArray(10)) }
        val link = File(parent, "z_link").toPath()
        val created = try {
            java.nio.file.Files.createSymbolicLink(link, victim.toPath())
            true
        } catch (_: Throwable) {
            // Windows without Developer Mode / symlink privilege skips cleanly
            false
        }
        if (created) {
            assertFalse(PathSafety.safeDeleteFileOrDir(parent, emptyList()))
            assertTrue(regular.exists())
            assertTrue(victim.exists())
        }
    }

    @Test
    fun safeDeleteDetailed_abortsDeepDirectoryExceedingMaxDepthWithoutStackOverflow() {
        val base = tempFolder.newFolder("deep_over_limit")
        var cur = base
        for (i in 1..70) {
            cur = File(cur, "d$i").apply { mkdir() }
        }
        val leaf = File(cur, "leaf.tmp").apply { writeBytes(ByteArray(32)) }
        val topSibling = File(base, "top.tmp").apply { writeBytes(ByteArray(16)) }

        val outcome = PathSafety.safeDeleteDetailed(base, emptyList(), maxDepth = 64)
        assertFalse(outcome.allSucceeded)
        assertEquals(0, outcome.deletedCount)
        assertEquals(0L, outcome.freedBytes)
        assertTrue(outcome.skippedUnsafe.isNotEmpty())
        assertTrue(topSibling.exists())
        assertTrue(leaf.exists())
    }

    @Test
    fun safeDeleteDetailed_handlesDeepDirectoryWithinLimitAndReportsExactBytes() {
        val base = tempFolder.newFolder("deep_ok")
        var cur = base
        for (i in 1..25) {
            cur = File(cur, "d$i").apply { mkdir() }
        }
        File(cur, "leaf.tmp").writeBytes(ByteArray(40))
        File(base, "root.tmp").writeBytes(ByteArray(24))

        val outcome = PathSafety.safeDeleteDetailed(base, emptyList(), maxDepth = 64)
        assertTrue(outcome.allSucceeded)
        assertEquals(64L, outcome.freedBytes)
        assertFalse(base.exists())
    }

    @Test
    fun safeDeleteDetailed_reportsMissingTargetCleanly() {
        val missing = File(tempFolder.root, "does_not_exist.tmp")
        val outcome = PathSafety.safeDeleteDetailed(missing, emptyList())
        assertFalse(outcome.allSucceeded)
        assertEquals(0, outcome.deletedCount)
        assertEquals(0L, outcome.freedBytes)
        assertEquals(1, outcome.skippedMissing.size)
    }

    @Test
    fun safeDeleteDetailed_reportsTargetThatDisappearsAfterPreflightAsIncomplete() {
        val base = tempFolder.newFolder("disappears_after_scan")
        val vanished = File(base, "vanished.tmp").apply { writeBytes(ByteArray(12)) }
        val remaining = File(base, "remaining.tmp").apply { writeBytes(ByteArray(20)) }
        var removedByConcurrentActor = false

        val outcome = PathSafety.safeDeleteDetailed(base, emptyList()) { item ->
            if (!removedByConcurrentActor && item == vanished) {
                removedByConcurrentActor = vanished.delete()
            }
        }

        assertFalse(outcome.allSucceeded)
        assertEquals(1, outcome.skippedMissing.size)
        assertTrue(outcome.skippedMissing.single().endsWith("vanished.tmp"))
        assertTrue(remaining.exists().not())
        assertFalse(base.exists())
    }

    @Test
    fun safeDeleteDetailed_enforcesAllowedRootsAndPrefixCollisions() {
        val allowed = tempFolder.newFolder("allowed_root")
        val siblingPrefix = tempFolder.newFolder("allowed_root_extra")
        val outside = File(siblingPrefix, "keep.tmp").apply { writeBytes(ByteArray(50)) }
        val inside = File(allowed, "ok.tmp").apply { writeBytes(ByteArray(22)) }

        val bad = PathSafety.safeDeleteDetailed(outside, emptyList(), listOf(allowed.absolutePath))
        assertFalse(bad.allSucceeded)
        assertEquals(0, bad.deletedCount)
        assertTrue(outside.exists())

        val good = PathSafety.safeDeleteDetailed(inside, emptyList(), listOf(allowed.absolutePath))
        assertTrue(good.allSucceeded)
        assertEquals(22L, good.freedBytes)
        assertFalse(inside.exists())
    }

    @Test
    fun squeezeMemoryPolicy_boundsFullResolutionAndExplicitDownscaleEstimates() {
        val twelveMp = SqueezeMemoryPolicy.estimatedPeakBytes(4000, 3000, 1, 0)
        val fortyEightMp = SqueezeMemoryPolicy.estimatedPeakBytes(8000, 6000, 1, 0)
        val veryLargeDownscaled = SqueezeMemoryPolicy.estimatedPeakBytes(60000, 40000, 32, 1920)

        assertEquals(48_000_000L, twelveMp)
        assertEquals(192_000_000L, fortyEightMp)
        assertTrue(veryLargeDownscaled < twelveMp)
        assertTrue(SqueezeMemoryPolicy.fitsAvailableHeap(4000, 3000, 1, 0, 256_000_000L))
        assertFalse(SqueezeMemoryPolicy.fitsAvailableHeap(8000, 6000, 1, 0, 256_000_000L))
    }
}
