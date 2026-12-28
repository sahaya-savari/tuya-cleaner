# Audit Issue Tracker

> This tracker records the original audit findings. Follow-up verification on 2026-12-27 is summarized in [FINAL_VERIFICATION_2026-12-27.md](../FINAL_VERIFICATION_2026-12-27.md); the API 37 emulator check reduces the current-source evidence gap but does not close the physical-device gate.

Audit baseline is the clean local checkout at `d595d5d2a27d589a4db1498ef9f24ac82585d5e8`, on `codex/production-audit-fixes-2026-12-26`. The requested `b189b0e` is present as an ancestor. No release or remote repository action was performed.

## Fixed in this branch

### TUYA-DEL-001 — Missing target could be reported as successful

- **Severity / confidence:** P1 / High
- **Affected code:** `android/app/src/main/kotlin/com/siftix/siftix/PathSafety.kt`, `deleteCollectedVerified`
- **Reproduction:** Collect a directory tree, then have another actor remove one collected file immediately before its delete iteration.
- **Impact:** Native callers could receive `allSucceeded=true` despite an item disappearing and being skipped.
- **Root cause:** `skippedMissing` was omitted from the final success predicate.
- **Fix:** Any missing node makes `allSucceeded=false`; outcome lists retain the exact missing path.
- **Regression test:** `safeDeleteDetailed_reportsTargetThatDisappearsAfterPreflightAsIncomplete`.
- **Result:** Gradle test task passed after this fix; see `TEST_MATRIX.md`.
- **Remaining risk:** TOCTOU cannot be eliminated with Java `File` operations alone.

### TUYA-DEL-002 — Deduplicator confirmation did not identify targets

- **Severity / confidence:** P1 / High
- **Affected code:** `lib/screens/deduplicator_screen.dart`, `_removeSelected`
- **Reproduction:** Select duplicate copies and choose permanent deletion; the old dialog listed only a count and warning.
- **Impact:** A user could not inspect names, folders, metadata, or which copy remained at the final destructive confirmation.
- **Root cause:** Confirmation content was static copy.
- **Fix:** Scrollable dialog lists all selected and remaining copies with names, paths, file types, sizes, and timestamps where scan metadata exists. Busy state prevents repeated submission.
- **Regression test:** Existing duplicate keep-one model test passes. Dedicated rendered confirmation test is still needed.
- **Result:** Flutter tests and analysis pass; see `TEST_MATRIX.md`.
- **Remaining risk:** Verify long lists, TalkBack focus, and large font scale on-device.

### TUYA-DEL-003 — Destructive review lists were truncated

- **Severity / confidence:** P1 / High
- **Affected code:** `lib/screens/cleaner_screen.dart`, queue confirmation; `lib/widgets/modules_panel.dart`, deep-clean and SAF confirmations
- **Reproduction:** Select more than six deep-clean paths or eight SAF entries; the old dialog showed an abbreviated list.
- **Impact:** The user could not inspect every target before a permanent action.
- **Root cause:** Dialog previews used `take(6)` / `take(8)`.
- **Fix:** Queue now shows all targets in a scrollable list; deep-clean and SAF dialogs include every selected path.
- **Regression test:** Existing queue cancellation widget test passes. A focused overflow test with many entries remains open.
- **Result:** Flutter suite passes; see `TEST_MATRIX.md`.
- **Remaining risk:** Android layout review for unusually large selections.

### TUYA-SQZ-001 — Unbounded full-resolution bitmap decode

- **Severity / confidence:** P1 / High
- **Affected code:** `android/app/src/main/kotlin/com/siftix/siftix/StorageBridge.kt`, `squeezeImage`; new `SqueezeMemoryPolicy.kt`
- **Reproduction:** Request original-resolution compression for a high-resolution image on a device with limited available heap.
- **Impact:** OOM or process death could interrupt a compression operation.
- **Root cause:** Decode was attempted before comparing estimated peak bitmap memory with available heap.
- **Fix:** Estimate decoded plus resize bitmap memory, reserve heap headroom, and refuse unsafe work before decode. Verify compressed output dimensions before publishing.
- **Regression test:** `squeezeMemoryPolicy_boundsFullResolutionAndExplicitDownscaleEstimates` covers 12 MP, 48 MP, and a very large explicit downscale.
- **Result:** Gradle test task passed; physical encoder fixtures remain open.
- **Remaining risk:** Memory estimates are conservative estimates, not a guarantee across vendor codec implementations.

### TUYA-REL-001 — Release build could use debug signing

- **Severity / confidence:** P1 / High
- **Affected code:** `android/app/build.gradle.kts`, release build type
- **Reproduction:** Run a release packaging task without configured release credentials.
- **Impact:** A debug-signed APK could be named and distributed as a release, breaking update continuity and misleading users.
- **Root cause:** Missing signing configuration fell back to the debug keystore.
- **Fix:** No fallback signing config; release package tasks throw with the required environment variable names.
- **Regression test:** `gradlew :app:packageRelease '-Pkotlin.incremental=false'` with no signing credentials.
- **Result:** Passed; failed at `:app:packageReleaseResources` with the explicit production-keystore error and created no release APK.
- **Remaining risk:** Valid credentials, certificate fingerprint, and upgrade continuity must be checked by the owner.

### TUYA-UX-001 — Restricted category guidance clipped

- **Severity / confidence:** P2 / High
- **Affected code:** `lib/widgets/modules_panel.dart`, storage analyzer restricted category row
- **Reproduction:** Narrow phone width with “Needs All-Files Access to inspect” beside “Restricted”.
- **Impact:** The action guidance could be truncated.
- **Root cause:** Guidance copy was too long for the trailing status.
- **Fix:** Shortened copy to “Grant All-Files Access in Settings”.
- **Regression test:** Existing narrow-width widget test passes; screenshot recapture remains pending.
- **Result:** Flutter suite passes.
- **Remaining risk:** Verify at 360 dp and 2.0x text scale on Android.

### TUYA-SCH-001 — In-app plans could be mistaken for scheduled execution

- **Severity / confidence:** P2 / High
- **Affected code:** `lib/widgets/quick_action_sheet.dart`, `showAddScheduleDialog`; `lib/screens/schedule_screen.dart`
- **Reproduction:** Create a calendar entry with selected categories; the saved entry is local UI state and does not execute a cleanup job.
- **Impact:** A user could expect automatic cleaning or reminders that are not implemented.
- **Root cause:** “Scan Reminder” language described a stored plan, while a separate native scheduler handles periodic scans.
- **Fix:** Calendar entries are labeled as cleanup plans. The real JobScheduler remains “Auto-Scan” and states it never deletes.
- **Regression test:** Existing schedule persistence tests pass; Android scheduler journey remains pending.
- **Result:** Flutter suite passes.
- **Remaining risk:** Add a dedicated user journey test for both plan and native scan controls.

## Open findings and release gates

### TUYA-REL-003 — Remote tags and public release assets differ

- **Severity / confidence:** P2 / High
- **Affected code / configuration:** GitHub tags, `.github/workflows/build-android.yml`, and historical release reports
- **Reproduction:** Read-only remote inspection on 2026-12-26 shows tags `v1.0.1`–`v1.0.4`; the public GitHub Releases page shows no releases.
- **Impact:** Existing tags do not provide users with APK release assets; the in-app latest-release endpoint may have no release to return.
- **Root cause:** Tags and GitHub Releases are separate GitHub objects; historical reports treated older release state as current.
- **Fix:** Historical reports now carry a banner. No tags or releases were changed. Owner should choose the next version and release workflow behavior before publication.
- **Test:** Read-only `git ls-remote --heads --tags origin` and GitHub Releases page inspection.
- **Result:** Confirmed on the audit date.
- **Remaining risk:** Remote state can change; do not infer that the next workflow run will publish the intended version.

### TUYA-REL-002 — Production signing continuity is not evidenced

- **Severity / confidence:** P1 / High
- **Affected code:** release signing configuration and release workflow
- **Reproduction:** Not reproducible without the owner’s release key and credentials.
- **Impact:** Cannot establish that a future APK upgrades an existing production installation.
- **Root cause:** No production keystore or certificate fingerprint was supplied to this workspace.
- **Fix:** No local source change can prove continuity. Owner must build with the original key and compare fingerprints.
- **Test:** Pending owner credentials and a safe test device.
- **Result:** Not run.
- **Remaining risk:** Do not publish a release until signing identity matches the installed/public app.

### TUYA-QA-001 — Current-source device and compatibility evidence is missing

- **Severity / confidence:** P1 / High
- **Affected code:** storage, MediaStore, Shizuku, JobScheduler, permissions, and UI
- **Reproduction:** Not attempted on a device using this branch’s source.
- **Impact:** Scoped storage, Trash, codec, large-media, accessibility, and reboot behavior remain unverified.
- **Root cause:** Only historical Android 15 screenshots are supplied; they identify `b189b0e`, not current HEAD.
- **Fix:** Run the matrix in `ANDROID_COMPATIBILITY_MATRIX.md` using synthetic disposable files and recapture UI.
- **Test:** Pending.
- **Result:** Not run.
- **Remaining risk:** Release candidate criteria are not met.

### TUYA-OPS-001 — Release workflow has publication capability

- **Severity / confidence:** P2 / High
- **Affected code:** `.github/workflows/build-android.yml`
- **Reproduction:** A qualifying `main` push or workflow dispatch executes the non-PR release job and creates a GitHub Release.
- **Impact:** A source push can publish a signed APK and move the latest release pointer.
- **Root cause:** Workflow trigger and `contents: write` permission are configured for release creation.
- **Fix:** No workflow publication behavior was changed in this local audit because release/tag behavior requires owner review.
- **Test:** Workflow configuration reviewed; no dispatch or remote write performed.
- **Result:** Open pending owner decision about automatic versus explicitly dispatched releases.
- **Remaining risk:** Local changes do not affect the remote workflow until merged.

### TUYA-MEDIA-001 — EXIF and codec behavior lacks synthetic fixture evidence

- **Severity / confidence:** P1 / Medium
- **Affected code:** `StorageBridge.copyExifMetadata`, image and video compression paths
- **Reproduction:** Test rotated/mirrored JPEG, HEIC, unsupported metadata, corrupt input, and encoder failure cases on supported devices.
- **Impact:** Metadata or output correctness could vary by format and Android vendor.
- **Root cause:** Current evidence is code inspection and pure memory-policy tests, not encoded fixture testing.
- **Fix:** Add synthetic fixture tests and document unsupported metadata per format.
- **Test:** Pending.
- **Result:** Not run.
- **Remaining risk:** Keep replacement disabled for HEIC; do not claim universal metadata preservation.

## Follow-up verification — 2026-12-27

This section supersedes the original TUYA-QA-001 result above for launch and basic navigation evidence. Version `1.0.5+2005` was installed and launched on a OnePlus CPH2569 / Android 15 / API 35; the pulled installed APK matched the local artifact by SHA-256. The four-step tour, Home/Clean/Schedule/Settings, Home-to-Clean swipe, and Clean long-press shortcuts passed. API 28 and API 37 emulator install/launch checks also passed. No cleanup or deletion was performed against personal files.

The following TUYA-QA-001 scope remains open: disposable-file cleanup and Trash behavior, permission edge cases, Shizuku, reboot, codecs, widgets, notification delivery, TalkBack, large text scales, and the full Android/OEM matrix. Android lint now passes, and OSV found zero findings across 56 Pub packages and 109 Maven artifacts; the secret scan had three reviewed metadata/identifier false positives and no actual secret. See [final verification](../FINAL_VERIFICATION_2026-12-27.md) for command-level evidence.

## Latest source follow-up — 2026-12-27

The latest source pass closes several previously untracked implementation gaps: leading-slash storage-relative exclusion matching and prefix-boundary tests; `Android/data/<package>/files/cache` recognition; SAF scan/delete exclusions at the native boundary; refusal of mixed media/file deletion batches; explicit Trash consent for all-media batches; and cached package-list fail-closed behavior for CorpseFinder. Large Files now clamps skipped counts. The full details and 29-test Android / 39-test Flutter evidence are in [final verification](../FINAL_VERIFICATION_2026-12-27.md).

Deduplicator rows now expose media previews. Swiper states its left/right actions and persists its candidate snapshot and undo history. Standard App Control no longer presents Shizuku force-stop; optional access is under Advanced Access. Custom rules include pattern mode, file/folder targeting, minimum size, and JSON import/export. The previous 80-result caps for app-cache and duplicate groups have been removed. Guided cache batches now publish app-by-app notification progress and offer Retry, Skip app, and Stop actions.

These changes do not close TUYA-QA-001 or release gates. Device verification of guided cache batch progression, SAF providers, Trash cancellation/partial failure, compression codecs, Shizuku, schedules, notifications, widgets, accessibility, and the complete compatibility matrix remains open. Guided cache batch progress and skip/retry are implemented but unverified on target OEMs; video quality/resolution controls are implemented but codec behavior is unverified. Broader SD-card operations now cover direct-access System Cleaner, consented MediaStore cleanup, Corpse Finder, Shizuku roots, and Messenger Junk. Physical SD/provider verification, app disable/freeze verification, and automatic scheduled cleanup remain open; Tuya intentionally keeps scheduled jobs scan-only for deletion safety.


### TUYA-STO-004 - MediaStore cleanup rejected removable-volume paths

- **Severity / confidence:** P1 / High
- **Affected code:** `StorageBridge.trashMediaByPathsDetailed`, `trashMediaByPaths`, and `deleteMediaFilesWithSystemConsent`
- **Reproduction:** A media file indexed on a mounted removable volume could fail the pre-consent allowlist because these flows only listed primary internal storage.
- **Impact:** Users could review media found on removable storage but be unable to request Android Trash or permanent-delete consent for it.
- **Fix:** Consent flows now include roots resolved from mounted removable volumes. They still require canonical-root checks, reject symlinks and excluded paths, resolve the MediaStore row, and invoke Android's consent request. Ordinary direct filesystem deletion retains its per-volume all-files-access requirement.
- **Regression test:** `isSafeDeletionTarget_acceptsMediaOnExplicitRemovableRootOnly` verifies allowed-root, internal-only, and exclusion cases.
- **Result:** Android unit suite passed 43 tests; lint passed with zero errors and eight warnings; debug APK built and installed on API 37 emulator.
- **Remaining risk:** No physical SD media was available and the Android MediaStore consent sheet was not driven against the emulator's removable volume.


### TUYA-COR-001 - Corpse Finder and cache inventory omitted removable roots

- **Severity / confidence:** P2 / High
- **Affected code:** `StorageBridge.scanCorpseFolders`, `TuyaShizukuService.allowedAndroidRoots`
- **Reproduction:** Standard Corpse Finder only inspected primary storage, and the Shizuku service's allowed roots were hard-coded to the primary emulated volume. Package leftovers and app cache directories on a mounted SD volume were therefore omitted.
- **Impact:** Reviewable orphan and cache findings could be missed on secondary storage.
- **Fix:** Standard scans include mounted volumes with direct path access. The Shizuku service discovers only UUID-style, non-symlink `/storage` children confirmed by `/proc/self/mountinfo`, then limits its data/obb/media operations to those roots.
- **Regression test:** `androidRootsForMountedStorageVolumes_onlyAcceptsUuidDirectories` checks mount-confirmed UUID roots, primary-root exclusion, unmounted UUID rejection, and standard pseudo-root/malformed-name rejection.
- **Result:** Android unit suite passed 44 tests; forced lint passed with zero errors and eight warnings; debug build installed and byte-matched on API 37 emulator.
- **Remaining risk:** Shizuku and orphan/cache behavior on a removable fixture and physical SD card were not exercised.


### TUYA-STO-005 - Messenger Junk omitted removable media candidates

- **Severity / confidence:** P2 / High
- **Affected code:** `StorageBridge.scanMessengerJunk`
- **Reproduction:** The scanner resolved its known Android/media candidate directories only beneath primary shared storage.
- **Impact:** Reviewable messenger media candidates present on an SD volume were omitted.
- **Fix:** Candidate resolution now scans primary plus directly accessible removable roots, labels removable results with the volume ID, deduplicates canonical paths, and applies tool exclusions.
- **Regression test:** `MessengerMediaCacheScannerTest.scanIncludesAccessibleRemovableCandidatesAndAppliesExclusions` covers primary/removable candidates, size reporting, volume labeling, and exclusions.
- **Result:** Android unit suite passed 45 tests; forced lint passed with zero errors and eight warnings; debug APK installed and byte-matched on API 37 emulator.
- **Remaining risk:** The emulator public volume is read-only to both ADB shell and app UID, preventing creation of a live removable candidate fixture. No physical SD test was available.


### TUYA-SCH-002 - Scheduled scans dropped advanced custom-rule matchers

- **Severity / confidence:** P1 / High
- **Affected code:** ndroid/app/src/main/kotlin/com/siftix/siftix/ScheduledSweepJobService.kt, syncConfig custom-rule serialization
- **Impact:** Scheduled scans could apply only basic rule fields and ignore filename pattern, pattern mode, or file/folder target, producing findings different from the configured interactive rule.
- **Fix:** Scheduled serialization now retains filename pattern, contains/glob mode, target type, minimum size/age, extension list, and enabled state.
- **Regression test:** scheduledCustomRuleSerializationPreservesAdvancedMatcherFields.
- **Result:** Android unit tests pass (46); lint has 0 errors and 8 warnings; debug APK installed and hash-matched on API 37 emulator. See [test matrix](TEST_MATRIX.md).
- **Remaining risk:** Physical scheduled execution for advanced custom rules still needs verification on an Android device; scheduled jobs remain scan-only and never delete.
