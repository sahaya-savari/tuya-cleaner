# Release Readiness

Current automated checks and device evidence are recorded in [FINAL_VERIFICATION_2026-12-27.md](../FINAL_VERIFICATION_2026-12-27.md).

**Decision: NOT READY for production release.** The source and debug build pass current automated checks, but production signing continuity and several hardware journeys are unverified.

**Source version:** `1.0.5+2005`

**Release artifact:** none; the verified APK is debug-signed

**Device smoke checks:** API 28 emulator, OnePlus CPH2569 / API 35, and API 37 emulator

## Acceptance checklist

- [x] Current checkout and requested baseline identified; existing source history preserved on the audit branch.
- [x] Exact duplicate selection keeps at least one copy and similar-photo groups require manual review.
- [x] Media Trash path is primary in the review queue; cancellation does not fall back to permanent deletion.
- [x] Permanent delete dialogs show all selected paths and remaining duplicate copies.
- [x] Native delete policy uses canonical paths, exclusions, allowed-root checks, symlink checks, bounded traversal, and per-node revalidation.
- [x] Missing targets are not reported as full success after preflight.
- [x] Media Squeeze preflights image decode memory and verifies encoded output.
- [x] Schedule copy distinguishes local cleanup plans from the real scan-only JobScheduler.
- [x] Release packaging fails closed without production credentials.
- [x] Flutter tests, analyzer, Dart formatting, Kotlin tests, Android lint, and debug build pass.
- [x] OSV and secret scans completed; findings are recorded.
- [x] Current debug APK launched on API 28, API 35 physical phone, and API 37; physical APK hash matches the local artifact.
- [ ] Production signing fingerprint and upgrade continuity verified.
- [ ] Disposable-file cleanup, Trash cancellation/partial failure, Shizuku, and low-space device tests completed.
- [ ] Synthetic codec fixtures and timed notification/widget actions verified on hardware.
- [ ] TalkBack, large text scale, and full Android/OEM matrix completed.
- [ ] Owner reviewed automatic GitHub release workflow behavior before any release-triggering push or dispatch.

## Why release status is blocked

The release key is absent, so the build cannot establish the production certificate or upgrade continuity. The phone pass deliberately did not run cleanup against personal files; it covered launch, navigation, tutorial, and shortcuts only. API 28/37 emulators also received launch smoke checks, not full behavior coverage. `ISSUE_TRACKER.md` records the remaining verification work.

## 2026-12-28 update

- Flutter analyze and all 39 Flutter tests pass. Android unit tests pass (29). Android Lint passes with seven non-blocking warnings.
- Current debug APK version `1.0.5+2005` installed on Realme RMX2001 / Android 11 / API 30 and matches the installed `base.apk` byte-for-byte. Main navigation, Settings and Advanced Access were captured in both themes; the saved user theme was restored to Dark.
- A fresh Settings capture exposed a storage/status text collision; the card now displays those values on separate rows, covered by a widget assertion.
- Release packaging was attempted and intentionally failed closed with: `Release packaging requires a configured production keystore`. No `.jks`, `.keystore`, `.p12`, `.pfx`, `android/key.properties`, or signing environment variables were found in the project or the named project workspace. Do not publish a production release until the original signing identity is supplied and upgrade continuity is tested.
- Device destructive operations, Shizuku, video codec fixtures, notifications, widgets, accessibility stress, and the broad Android/OEM matrix remain unverified.

## 2026-12-28 continuation

- Optional user-app freeze/restore is now implemented through Advanced Access and compiled. The ordinary App Control page only shows enabled/disabled state. System apps, Tuya, the current launcher, and keyboard are blocked. No app was frozen during verification; Shizuku was not exercised.
- Latest policy build: 208,009,827 bytes; SHA-256 `724EC7FE88F250065ADCF8980B53F20696CD45224C7377A971A6D4A819A31F68`. Installed base APK on RMX2001 / API 30 matches byte-for-byte. The phone display was asleep, so this build was not freshly launched.
- Flutter test suite: 40 passed; Flutter analyzer: clean. Android `:app:testDebugUnitTest` passed 32 tests; `:app:lintDebug` passed with 7 warnings.
- SAF provider verification did not complete: automated input did not advance the Android 11 folder picker. The disposable text fixture was removed by exact path before any Tuya deletion was submitted.
- Production signing and all previously listed device-specific gates remain open.

## 2026-12-28 SAF result reporting

- SAF deletion results now include provider-reported pre-delete sizes and show the sum for successful removals. Flutter regression coverage verifies result parsing; no SAF provider deletion was run on the locked phone.
- Flutter suite: 42 passed; analyzer clean. Android unit tests: 32 passed. Forced lint passed with seven warnings.
- Latest debug APK `1.0.5+2005` installed on RMX2001 / API 30; the pulled APK hash matches the local build (`548660F570BCEEDAA46F68D855AD08D158263BEA737254431DC1EB1D9C7AE122`). The phone remained locked during the latest launch attempt.
- Release decision remains **NOT READY** because production signing continuity and physical feature journeys are still unverified.

## 2026-12-28 large-text layout continuation

- Flutter suite: **43 tests passed**; analyzer clean. A new widget case checks Home, Clean, Schedule, and Settings at 360Ã—800 and 2Ã— text scale, and responsive layout fixes address the reported overflows.
- Android unit tests: **32 passed**. Android lint: **0 errors, 7 warnings** after correcting ignored machine-local `android/local.properties` path escaping. Debug APK: 208,009,944 bytes; SHA-256 `737A855E6852058F355724C3273EE618109FA4FE38091D9103A5F5C468A87B4E`.
- The APK installed in place on Realme RMX2001 / Android 11 / API 30 and the pulled package hash matches. An ADB activity-start request succeeded and the app process appeared, but the display stayed asleep, so this checkpoint has no visible launch or screenshot evidence.
- Release remains **NOT READY**: the production signing identity is unavailable and the open device/feature verification gates above remain open.

## 2026-12-28 complete result review

- Flutter suite: **44 passed**; analyzer clean. The new lazy review sheet test checks item selection and access to the last row in an 80-item list at 2Ã— text scale.
- Android unit tests: **32 passed**, zero failures/errors. Android lint: **0 errors, 7 warnings**. Debug APK: 208,012,759 bytes; SHA-256 `6DD017B8C9CA617227BE3FAE327FD106E02808A53EEF2F4D24A1D9C40537FD5A`.
- APK installed in place on Realme RMX2001 / Android 11 / API 30 and pulled package hash matches. The screen remained asleep, so UI interaction and screenshot evidence are absent.
- Release remains **NOT READY** due to unavailable production signing identity and outstanding capability/device verification.

## 2026-12-28 Storage Analyzer continuation

- Storage Analyzer folder review now exposes all immediate entries and allows folder drill-down; its previous 100-entry cap is removed.
- Flutter: **44 tests passed**, analyzer clean. Android: **32 unit tests passed**, lint reports **0 errors and 7 warnings**, debug build passed.
- Latest debug APK: 208,014,080 bytes, SHA-256 `A1EB842C8B60C98925E631A5DAA6F3DC98AA5BB55B206D6500787857D6CC9F1D`. Installed and byte-matched on Realme RMX2001 / API 30; phone display remained asleep.
- Production remains **NOT READY**. Signing and physical feature verification remain outstanding.

## 2026-12-28 guided cache batch continuation

- Queue state and progress now checkpoint to local preferences and restore after helper process restart; failed Retry launches keep notification actions available. State-machine coverage includes exactly-once completion, sequential skips, pending-stop, retry selection, and restoration.
- Android unit suite: **40 passed**. Lint: **0 errors, 7 warnings**. The refreshed debug APK installed on RMX2001 / API 30 and its pulled package hash matches the built artifact. Display remained asleep; Accessibility and notification interactions were not device-verified.
- Production remains **NOT READY**: signing continuity and the remaining physical feature journeys are still outstanding.

## 2026-12-28 zero-byte System Cleaner regression

- Empty OS-clutter folders no longer appear as cleanup candidates when measured contents are 0 B. Android unit tests and a live API 37 emulator scan verify the behavior.
- Flutter: **44 passing tests**, analyzer clean. Android: **41 passing unit tests**; lint **0 errors, 7 warnings**; debug APK assembled and installed on RMX2001 / Android 11 / API 30 with matching pulled-package hash.
- Physical Home, Clean, Settings, and read-only scan smoke checks passed. No destructive cleanup was run.
- Release remains **NOT READY**: production signing credentials are unavailable and device, provider, codec, Shizuku, notification, widget, and accessibility journeys remain open.

## 2026-12-28 controlled emulator cleanup

- A generated 21 B System Cleaner canary on API 37 was reviewed and removed through the app. The confirmation displayed the full path and size; the result sheet reported one deletion and 21 B freed. ADB confirmed the canary folder was removed.
- The emulator-only all-files app-op was restored to default. No personal file or physical-device file was deleted.
- This closes one synthetic cleanup journey only. Physical destructive flows and the broader release gates remain open.

## 2026-12-28 App Cleaner inventory smoke check

- Usage Access returned cache estimates for 268 installed packages on API 37 emulator. No cache operation was executed, and the temporary app-op was restored to default.
- Physical/OEM Settings and Accessibility batch clearing remain unverified; this evidence does not close the App Cleaner parity or release gate.

## 2026-12-28 App Cleaner progress feedback

- App Cleaner now streams checked/total package counts to a progress indicator. Flutter tests: 44 passed; analysis clean. Android unit tests: 41 passed; lint reports zero errors and eight warnings.
- API 37 emulator observed progress through 269 packages and a final count of 268 measurable-cache packages; no cache was cleared and Usage Access was restored to default.
- APK `1.0.5+2005`, 180,491,063 bytes, SHA-256 `DCB09D11CAB98FE693D4980208C22B793E9A6E39E046BA804B014C60BE9AF7D9`, installed on RMX2001 / API 30. Pulled `base.apk` hash matched. The device remained locked during the visible-launch attempt, so this pass adds install identity evidence only.
- Release remains **NOT READY**: production signing is unavailable, and the guided cache flow plus the other listed OEM/device journeys remain unverified.


## 2026-12-28 removable storage continuation

- Removable mounted volumes now report path-specific access, participate in System Cleaner when authorized by Android, and are added to the native delete allowlist only under the same access check. The volume UI provides SAF folder selection when direct access is unavailable.
- API 37 emulator public volume synthetic scan/confirmation/delete/absence journey passed; no physical SD card was mounted. Realme RMX2001 / API 30 has the exact rebuilt APK installed (SHA-256 `3FCC727DD6AC9CB72BADE96CF65D1C5F995E0BA83378009BF393913AAD75A827`), but the phone remained locked during this pass.
- Flutter tests: 44 passed; analyzer clean. Android unit tests: 42 passed; lint: 0 errors and 8 warnings. Debug APK: 208,103,105 bytes.
- Release remains **NOT READY**. Production signing is unavailable; physical SD/SAF provider coverage and the other device/feature gates above remain open.


## 2026-12-28 removable MediaStore cleanup guard

- MediaStore Trash and permanent-delete consent flows now validate media files against primary and mounted removable roots. Canonical path, symlink, exclusion, MediaStore lookup, and Android consent checks remain required. Direct non-MediaStore deletion still uses the stricter all-files-access volume allowlist.
- Flutter suite: **44 passed**, analyzer clean. Android unit suite: **43 passed**; lint: **0 errors, 8 warnings**; debug APK: 208,103,105 bytes, SHA-256 `095B22F1DEA9D397C222AC2C4B784412727550AD5D8627B80FDE056DD0257448`. Version 1.0.5+2005 installed on API 37 emulator; no crash/ANR found in the sampled logcat.
- The removable-media MediaStore consent sheet was not exercised, and no physical SD card was available. Release remains **NOT READY** for the previously recorded signing and device verification blockers.


## 2026-12-28 Corpse Finder removable roots

- Standard Corpse Finder now includes directly accessible mounted removable volumes. The Shizuku service discovers UUID-style `/storage` volume directories confirmed in `/proc/self/mountinfo` and confines package leftovers/cache scans and deletes to each volume's Android/data, obb, and media roots.
- Android unit suite: **44 passed**; lint: **0 errors, 8 warnings**. APK `1.0.5+2005`, 208,103,105 bytes, SHA-256 `65A9588AB697A8CB368C64EB20AE93ABC664668EE8123A4D2A013778396F2691`, installed and byte-matched on API 37 emulator.
- Shizuku was not started, and no removable orphan fixture or physical SD card was available. Release remains **NOT READY**.


## 2026-12-28 Messenger Junk removable roots

- Messenger Junk now checks its configured Android/media candidates on directly accessible mounted removable roots, with canonical-path deduplication, exclusions, and volume-specific labels.
- Android unit tests: **45 passed**; lint: **0 errors, 8 warnings**. APK `1.0.5+2005`, 208,103,105 bytes, SHA-256 `A7A3E6C70D77D4A39D4E5FC368A01E4C1ECF594CAC00D50429864A086A6DA2EC`, installed and byte-matched on API 37 emulator.
- The emulator volume is read-only to shell and app UID; no live removable candidate scan or physical SD journey is claimed. Release remains **NOT READY**.


## 2026-12-28 scheduled scan notification

- A forced API 37 emulator JobScheduler run found a 27 B synthetic stale temporary file and posted NotificationManager entry 7002 (`Tuya found 1 cleanup item(s)`). Persisted scheduler status recorded one item / 27 B. No automatic cleanup occurred.
- The recurring job was disabled, temporary notification permission revoked, all-files app-op restored, and exact fixture removed. Physical notification delivery and widget actions remain open; production release remains **NOT READY**.


## 2026-12-28 scheduled custom-rule serialization

- Scheduled scans now retain every custom matcher field used by the interactive scanner. Android regression test passes (46 total).
- Debug APK built with `-Pkotlin.incremental=false` (208,103,105 bytes; SHA-256 `7C5D03C879830D380E4190C6DF8D1699BFEA56C18D2C33A7C25C020CC5C118DD`) and installed/launched on API 37; pulled `base.apk` hash matched. Release remains **NOT READY**; this does not change release signing or device coverage gates.
