# Final Verification — 2026-12-27

This report records the current audit branch at source version `1.0.5+2005`. It supersedes older test counts and device statements in historical reports.

## Automated checks

| Check | Result |
|---|---|
| Flutter tests, Flutter 3.50.4 / Dart 3.14.4 | **Pass — 37 tests** |
| Flutter analyzer (`flutter analyze --no-pub`) | **Pass — no issues found** |
| Dart formatting (`lib/` and `test/`) | **Pass — 33 files checked, no changes needed** |
| Kotlin Android unit tests (`:app:testDebugUnitTest`) | **Pass — 27 tests** |
| Android lint (`:app:lintDebug`) | **Pass — no issues found** |
| Android debug build (`:app:assembleDebug`) | **Pass** |
| `git diff --check` | **Pass** |

The release signing guard was checked without production credentials. Release packaging fails closed before creating an artifact. A production-signed APK is not available from this workspace.

## Device checks

| Device | Build | Result |
|---|---|---|
| OnePlus CPH2569, Android 15 / API 35, 1080×2412, 360 dp, font scale 1.15 | `1.0.5+2005`, code 2005 | **Pass:** installed package and workspace APK have identical SHA-256; app launched and remained foregrounded |
| Android emulator, API 28 | `1.0.5+2005`, code 2005 | **Pass:** installed and launched |
| Android emulator, API 37 | `1.0.5+2005`, code 2005 | **Pass:** installed and launched |

On the CPH2569, the four-step tour advanced through all pages and completed. Home, Clean, Schedule, and Settings rendered; a left swipe moved Home to Clean; holding the Clean tab opened its shortcut sheet. Settings showed Android 15 and device storage. The schedule screen described the background job as scan-and-notify only. Android reports `POST_NOTIFICATIONS` granted, but timed notification delivery was not tested. Recent logcat contained no matching fatal exception, ANR, or Flutter error.

No cleanup scan or deletion was run against personal files. This device pass therefore does not verify scan results, Trash behavior, cleanup result counts, or destructive flows. Screenshots and UI hierarchy captures are local under ignored `build/` output and are not committed.

## Artifact identity

- File: `build/app/outputs/flutter-apk/app-debug.apk`
- Size: 180,352,169 bytes
- SHA-256: `270272315EC6F64FB4820A6C16997830C1451D0476AAD429E2181739D10E79C2`
- Package: `com.siftix.siftix`
- Version: `1.0.5`, code `2005`; min SDK 28, target SDK 36, compile SDK 37
- Signing: debug certificate; this is not a production release artifact
- Physical install comparison: pulled `base.apk` on CPH2569 had the same size and SHA-256 as the workspace APK

## Dependency and secret checks

- OSV scan: **56 hosted Pub packages and 109 Maven runtime artifacts; zero findings** after raising Guava to `33.8.0-android` to address the earlier advisory.
- `detect-secrets` 1.5.0: **three false positives only** (Flutter revision metadata and Xcode scheme identifiers); no actual secret was identified.

## Remaining release gates

- Production signing key fingerprint and upgrade continuity are not verified; release remains **NOT READY**.
- Physical testing covered launch, navigation, tour, and shortcuts only. Synthetic cleanup, Trash cancellation/partial failure, Shizuku, revoked permissions, reboot, low storage, media codecs, and widget actions remain unverified on hardware.
- Scheduled notification delivery was not waited for or asserted. Large text scales, TalkBack, and the full supported Android/OEM matrix remain open.
- Gradle/AGP still emits toolchain deprecation/configuration notices even though Android lint reports no issues.


## Follow-up verification: previews, schedule controls, and updater

- Flutter 3.50.4 / Dart 3.14.4: **37 tests passed**, analyzer clean, and 33 Dart files pass the format check.
- Android Gradle follow-up: `:app:testDebugUnitTest` passed (27 tests), `:app:lintDebug` passed, and `:app:assembleDebug` passed after the preview bridge and UI changes.
- Final APK: `build/app/outputs/flutter-apk/app-debug.apk`, version `1.0.5+2005`, SHA-256 `6F6545F86DF8F388D1197BC7734572FF8D6ED6944216DDD73473E8822DD1B19D`.
- The final APK installed and launched on OnePlus CPH2569 (API 35), API 28 emulator, and API 37 emulator. The installed `base.apk` pulled from CPH2569 has the same SHA-256 as the workspace APK. No fatal, ANR, or Flutter error appeared in the sampled device log after launch.
- OnePlus CPH2569 / Android 15 / API 35: installed and launched the updated debug APK. Dark-mode Settings and tool text rendered. The update check returned the empty-release state and showed the Releases action. The custom interval selector and 1-720 hour field rendered; the dialog was cancelled without changing the saved schedule.
- A generated duplicate PNG pair was scanned and reviewed. The shared sheet showed a large image, keep state, full path, modified time, and file size. Open with Android opened the system app chooser. The generated fixtures were then removed directly; no personal files were deleted or compressed.
- Video poster extraction, actual media transcode, Trash/delete flows, notification timing, widget actions, Shizuku operations, accessibility/TalkBack, large text, and API 28/37 feature journeys remain unverified.
- The physical phone was connected during this follow-up. Build screenshots and UI hierarchy files remain under ignored `build/` output.

## Follow-up verification: scoped exclusions

- Flutter suite: **37 tests passed**, including backward-compatible exclusion serialization and module selection behavior. Analyzer is clean; formatting passes for 33 Dart files.
- Scoped exclusions now apply to System Cleaner, App Cleaner, Corpse Finder, Storage Analyzer, Deduplicator, Media Squeeze, Large Files, Swiper, and Messenger Junk. One-Tap passes separate scopes to the system, app-cache, and corpse scans. Scheduled sweeps use the System Cleaner scope. A union of active exclusions is still applied to destructive confirmation paths as a conservative guard.
- Android Gradle: `:app:testDebugUnitTest` passed (27 tests), `:app:lintDebug` passed, and `:app:assembleDebug` passed.
- Version `1.0.5+2005` installed and launched on OnePlus CPH2569 (API 35), API 28 emulator, and API 37 emulator. The pulled physical `base.apk` matches the workspace APK SHA-256 above; no fatal, ANR, or Flutter error appeared in the sampled post-launch log.
- Physical per-tool exclusion journeys remain pending.

## Follow-up: OnePlus UX and permanent-delete edge case

- Flutter formatting checked 33 files with no changes. Flutter analysis passed with no issues, and all 37 Flutter tests passed.
- Android `:app:testDebugUnitTest`, `:app:lintDebug`, and `:app:assembleDebug` passed after adding scoped-storage permanent deletion through Android's MediaStore consent flow. The native unit suite passed 27 tests.
- The latest debug APK is 207,905,041 bytes, version `1.0.5+2005`, SHA-256 `2B861F6A440DDE69520DDE6B63FA23F439C09EF14C025B845E47674E698B2E7F`. The installed OnePlus CPH2569 `base.apk` was pulled and had the same SHA-256.
- On the OnePlus at 1.15 text scale in dark mode, the Clean filter fade matched the dark canvas, the Access & diagnostics panel opened collapsed, and the Schedule navigation label fit. Android 12+ splash now shows the broom on a light rounded tile with a warm outline.
- Deduplicator review named only the generated `fixture_b.png` for permanent deletion and named `fixture_a.png` as the remaining copy. Android displayed its system photo-delete consent prompt. After approval, Tuya reported 1 deleted, 0 trashed, 0 skipped, 0 failed, and 3.2 MB freed; the keeper remained. The generated fixture folder and audit captures were removed afterward. No personal media was deleted or compressed.
- At this checkpoint, the final APK's API 37 emulator check was interrupted. The follow-up below closes that launch check. This pass does not establish complete feature parity or 10/10 release readiness. Trash cancellation and partial failures, compression on diverse real codecs, notification timing, widget actions, permission revocation, Shizuku, TalkBack, large text, and the broader OEM matrix remain unverified.

## Follow-up: Realme Android 11 and final API 37 launch

- The latest debug APK (`1.0.5+2005`, 207,905,041 bytes, SHA-256 `2B861F6A440DDE69520DDE6B63FA23F439C09EF14C025B845E47674E698B2E7F`) was installed in place on Realme RMX2001 / Android 11 / API 30, preserving app data. Home and the Clean hub rendered; AppControl opened. Schedule configuration opened and was cancelled without saving. Settings rendered in light and dark modes, and was restored to System appearance.
- On the Realme, the media permission gate appeared when permission was denied. After granting media access, a read-only duplicate scan found 9 existing groups. A generated exact duplicate pair increased the result to 10 groups and showed a keep/remove choice for the fixture. Personal selections were also present, so no delete or trash action was submitted. The generated pair and its empty folder were removed by exact path; the original denied media permission was restored in Android Settings.
- The same final APK was installed and launched on the API 37 emulator. Home rendered after the Flutter surface finished startup. Sampled logcat showed no fatal exception, ANR, or Flutter error.
- This adds device coverage but does not verify Realme destructive operations, Shizuku, notifications, widgets, codecs, TalkBack, or the broader OEM matrix. No personal files were changed on the Realme.

## Latest follow-up: preview identity before removal

- Flutter 3.50.4 / Dart 3.14.4: **38 tests passed** with `--concurrency=1`; analyzer reports no issues. `git diff --check` passes.
- Removal confirmation presents names, full paths, sizes, and a per-item visual. Image files show thumbnails, videos show video identity and can open the shared preview, installed apps show native launcher icons, and duplicate keepers are labeled `KEEP`. SAF image content URIs request a bounded native thumbnail when the document provider supports image decoding.
- The fresh debug APK built successfully and was installed in place on Realme RMX2001 / Android 11 / API 30. The main activity resumed and sampled logcat contained no fatal exception or ANR. The device pass was launch-only; no personal-file scan, deletion, or Trash request was submitted, and preview rendering was not exercised on-device.
- Latest APK: 207,929,764 bytes, SHA-256 `5C38065DFB0054783234E7697ADDC00266FDA0D1180E58EE6A9F92EDD5C03654`; version `1.0.5+2005`, debug signed. The pulled Realme `base.apk` matches byte-for-byte.
- Android lint was not rerun after this change. On this Windows checkout, the prior lint attempt was blocked by `PropertyEscape` errors from machine-local `android/local.properties`; it is ignored and not part of the source diff. The successful APK build compiled the changed Kotlin bridge.
- Physical preview interaction, SAF provider-specific thumbnail behavior, Android Trash cancellation/partial failure, and deletion outcomes remain unverified on hardware. Use disposable fixtures for those checks.

## Follow-up: project relocation check

- Repository moved to `D:\PROJECTS\tuya-cleaner`. Git history, branch tracking, and the clean working tree were verified at commit `e8525e7`.
- From the new location, Flutter analysis passed, all **38 tests passed**, and `flutter build apk --debug --no-pub` completed successfully.
- Latest post-move APK: 180,408,315 bytes, SHA-256 `780E51C6234660D66F0079B0455801B6AF5BB13B09A6369A661387094F52ED72`, version `1.0.5+2005`, debug signed. No Android device was connected to install or compare this rebuilt artifact.
- No tracked source or documentation contains the old repository path. Ignored historical CMake/build metadata and device capture files still contain old-path records; they are retained as local audit/build artifacts.

## Latest follow-up: preview, access controls, and deletion safety

- Flutter 3.50.4: analyzer clean; **39 Flutter tests passed** with `--concurrency=1`, including custom-rule pattern fields and Swiper snapshot/undo restoration.
- Android: `:app:testDebugUnitTest` passed **29 tests**. The latest debug APK built successfully after the native SAF/media safety changes.
- APK: 208,004,301 bytes, version `1.0.5+2005`, SHA-256 `EFAC5203BCC3D0E3EA7BE1248F018D723611AFB04B2C14B4C1EFAE818924ADE3`. Installed in place on Realme RMX2001 / Android 11 / API 30 without clearing app data; pulled installed `base.apk` matched byte-for-byte and `MainActivity` resumed.
- Dark-mode device captures confirmed readable Home, Settings, and Advanced Access screens. No personal-file scan or destructive operation was submitted during this pass.
- Implemented since the prior report: duplicate-row image/video preview affordances; explicit Swiper direction guidance and persisted candidate order/undo history; Android App Info handoff in App Control with Shizuku moved to Advanced Access; user-started guided cache helper opt-in; custom rule name patterns, file/folder targeting, minimum size, and JSON import/export; bounded scheduler cancellation; corrected leading-slash exclusion handling; `files/cache` recognition; removed app-cache and duplicate-group result caps; and safer empty installed-package handling in Corpse Finder.
- Deletion boundaries now reject mixed media/file batches before acting, check effective exclusions for SAF delete/scan and MediaStore Trash, and require all-media batches to use Android's system consent flow. Large-file result counts are clamped and report skipped paths.
- Storage Analyzer now exposes Android's folder picker to scan a user-granted SD card or folder via SAF; provider visibility still depends on the grant and Android version.
- Local build note: Gradle's Kotlin incremental cache failed to close in a dependency module. The build and unit tests passed with temporary `kotlin.incremental=false` and in-process compilation settings; those temporary lines were removed from the repository's Gradle properties afterward.
- Still not verified on device at this checkpoint: light theme in this pass, the actual guided accessibility batch, SAF providers, deletion/Trash cancellation and partial-failure journeys, compression codecs, Shizuku, scheduled notification delivery, widgets, TalkBack, and the wider OEM/API matrix. The guided cache batch had not yet gained visible per-app progress and explicit skip/retry controls at this historical checkpoint. This pass did not establish full SD Maid feature parity or release readiness.

## Follow-up: guided cache batch controls — 2026-12-28

- Added a user-started guided batch notification with per-app progress and Retry, Skip app, and Stop actions. The Accessibility service still targets only the cache-clearing control, never Clear storage/data, uninstall, or confirmation controls. The UI requests notification permission before starting a batch when Android requires it.
- Standard App Control continues to use Android App Info; Shizuku actions remain under Advanced Access. The Storage Analyzer folder picker and SAF scan path are available for user-granted SD-card/folder access.
- Flutter analysis is clean and **39 Flutter tests passed**. Android `:app:testDebugUnitTest` passed **29 tests**. Debug APK build succeeded.
- APK: 208,001,825 bytes, version `1.0.5+2005`, SHA-256 `EA33F1F3BAEFCCE26C0EA4D263C37B23522003B12F895838BBA1302CD8E90EE5`. Installed in place on Realme RMX2001 / Android 11 / API 30 without clearing app data; pulled `base.apk` matched byte-for-byte and `MainActivity` resumed.
- The cache batch notification actions were not exercised on-device because the Accessibility service is user-opt-in and would clear real apps' caches. Their behavior is source- and compile-verified; an explicitly opted-in disposable-device journey remains required. Broader SD-card provider behavior, video quality/resolution controls, app disable/freeze, automatic scheduled cleanup, and the remaining feature matrix are still open.

## Follow-up: video compression controls and Android build — 2026-12-28

- Media Squeeze now exposes a target bitrate percentage and maximum output dimension for video. The native Media3 transcode requests those settings and applies downscaling only when the selected dimension is below the source long side; smaller inputs are not upscaled.
- Flutter analysis is clean and all **39 Flutter tests passed**. Android unit task completed successfully (**29 tests**, previously executed at this source checkpoint); Android debug build succeeded and compiled the current Kotlin bridge.
- APK: 208,003,838 bytes, version `1.0.5+2005`, SHA-256 `856B425584123687F08614933D778D77223E335BD635B5ED0E4886E7BCA3EC37`. Installed on Realme RMX2001 / Android 11 / API 30; the app process was running and `MainActivity` was resumed after launch.
- The video controls and media codecs were not exercised with a synthetic fixture on-device. Compression ratio, orientation/metadata preservation, unsupported encoder handling, cancellation, and low-storage behavior remain unverified.

## Follow-up: Settings layout and current device evidence — 2026-12-28

- A fresh RMX2001 capture showed the storage-used label and scan-status label colliding in the Settings device card. They now render as separate rows, and the widget test checks both labels.
- Flutter analysis reports no issues; all **39 Flutter tests passed**. Android unit tests: **29 passed**. Android Lint completed successfully with **seven non-blocking warnings** (two KTX suggestions, two `/sdcard` alias warnings, one `TargetApi` suggestion, and two obsolete API guards). A first lint attempt used a stale report from malformed machine-local `android/local.properties`; the local properties file was corrected and the forced lint run passed.
- Rebuilt debug APK: 208,005,269 bytes, version `1.0.5+2005`, SHA-256 `B00AC9F74B9F118B3724F10E41EBD1FEC76B125ADB7A1FDF35800045DD5E66A0`. Installed in place on RMX2001 / Android 11 / API 30; the pulled installed APK matched byte-for-byte and `MainActivity` resumed.
- Home, Clean, Schedule, Settings, and Advanced Access were revisited and captured after installation. Light-theme Home and Settings were also reviewed; Dark mode was restored afterward. A read-only Deduplicator scan completed with nine groups on the owner's media; no delete, trash, or compression action was taken. That populated view was excluded from the shareable screenshot ZIP.
- Screenshot ZIP: `artifacts/real-device-RMX2001-2026-12-28/Tuya-Real-Device-Screenshots-RMX2001-2026-12-28.zip` (seven main/theme screenshots; local, Git-ignored).
- Physical validation is still a smoke pass. It does not verify cache clearing, Trash behavior, video codecs, Shizuku, schedules, widgets, accessibility, or Android/OEM coverage beyond this device.

## Continuation: app freeze controls and final install â€” 2026-12-28

- App Control now shows disabled state in its user-app inventory. A separate Advanced Access page provides optional Shizuku freeze/restore for user-installed apps, with confirmation. The native bridge blocks system apps, Tuya, the active launcher, and current keyboard; the Shizuku service invokes `pm` with an argument array for the current Android user. No app was frozen, so Shizuku behavior remains unverified on hardware.
- Flutter 3.50.4 / Dart 3.14.4: **40 tests passed** and analyzer clean. Android `:app:testDebugUnitTest` passed **32 tests**; a forced `:app:lintDebug` run passed with seven warnings. Three new policy tests cover ordinary user apps, blocked packages, and invalid user IDs.
- Latest policy debug APK: 208,009,827 bytes, version `1.0.5+2005`, SHA-256 `724EC7FE88F250065ADCF8980B53F20696CD45224C7377A971A6D4A819A31F68`. Installed in place on Realme RMX2001 / Android 11 / API 30; pulled `base.apk` matched byte-for-byte. The display was asleep and this build was not freshly launched.
- SAF provider verification did not complete because automated input did not advance Android's folder picker from the storage root. The exact text-only fixture under Downloads was removed before any Tuya scan or delete request; no personal file was changed.
- Production signing, Shizuku execution, media codec fixtures, Trash cancellation/partial failure, notifications, widgets, accessibility stress, and broad device coverage remain unverified.

## Continuation: SAF cleanup result bytes — 2026-12-28

- SAF deletion now returns the document-provider-reported size captured before deletion together with the success flag. The result sheet sums bytes only for successful document deletions; this avoids the former always-zero byte result. Provider byte metadata is not a measurement of physical storage blocks reclaimed.
- Flutter 3.50.4 / Dart 3.14.4: **42 tests passed** and analyzer clean. Android `:app:testDebugUnitTest`: **32 tests passed**, 0 failures/errors. Forced Android lint passed with **7 warnings** after temporarily correcting and restoring the machine-local property file. Android debug assembly succeeded with `kotlin.incremental=false` and in-process compilation after the normal Flutter wrapper hit the known local Kotlin cache-close failure.
- Debug APK: 208,010,714 bytes, version `1.0.5+2005`, SHA-256 `548660F570BCEEDAA46F68D855AD08D158263BEA737254431DC1EB1D9C7AE122`. Installed in place on Realme RMX2001 / Android 11 / API 30; pulled installed `base.apk` matched byte-for-byte.
- The phone was locked during the launch attempt. The screen capture contained a personal lock-screen photo and was deleted immediately; no unlock or SAF file operation was attempted. Install identity is verified, but visible launch, routes, and physical SAF result reporting remain unverified.

## 2026-12-28: large-text responsive layout continuation

- Home, Schedule, and the floating main navigation were adjusted after a widget test exposed overflows at 360×800 logical pixels and 2× text scale. Home now gives the device/status row its own line, Schedule wraps its selector and task metadata, and the floating navigation uses a smaller icon/gap.
- Flutter 3.50.4 / Dart 3.14.4: **43 tests passed**; `flutter analyze --no-pub` reports no issues. The new widget test visits Home, Clean, Schedule, and Settings at 2× text scale. Formatting check on the four edited Dart files reports no changes; a whole-repo check still identifies ten unrelated pre-existing files that would reformat.
- Android `:app:testDebugUnitTest`: **32 tests passed**, zero failures/errors. Android `:app:lintDebug`: **0 errors, 7 warnings**. The first lint attempt reported ignored Windows `android/local.properties` path escaping; after correcting that local-only file, a forced lint run passed. The warnings are existing deprecation/API/style findings listed in the generated local lint report.
- Debug build: `build/app/outputs/flutter-apk/app-debug.apk`, version `1.0.5+2005`, 208,009,944 bytes, SHA-256 `737A855E6852058F355724C3273EE618109FA4FE38091D9103A5F5C468A87B4E`. It installed in place on Realme RMX2001 / Android 11 / API 30; pulled `base.apk` has the same SHA-256.
- The phone display was asleep after installation. An ADB activity-start request succeeded and the app process appeared, but no visible launch, layout check, or screenshot was performed, and the phone was not unlocked. This is source/widget-test coverage plus package-install identity only.
- Production signing, complete feature parity, SAF provider behavior, Shizuku/device operations, cleanup failure journeys, codecs, timed notifications/widgets, TalkBack, and broader Android/OEM coverage remain open.

## 2026-12-28 complete result review

- System Cleaner, Corpse Finder, and SAF scan results now have a lazy `View all` review sheet. Selection and rule/confidence details remain available for rows beyond the compact overview. The native System Cleaner result cap of 250 and SAF result cap of 200 were removed; traversal remains bounded to 15,000 filesystem entries and 5,000 SAF documents respectively.
- Flutter 3.50.4 / Dart 3.14.4: **44 tests passed**; analyzer clean. A new widget regression test opens an 80-result review list, selects an item, scrolls to the last item, and checks layout at 2× text scale.
- Android `:app:testDebugUnitTest`: **32 passed**, zero failures/errors. Android lint: **0 errors, 7 warnings**. Debug build succeeded.
- Debug APK: `build/app/outputs/flutter-apk/app-debug.apk`, version `1.0.5+2005`, 208,012,759 bytes, SHA-256 `6DD017B8C9CA617227BE3FAE327FD106E02808A53EEF2F4D24A1D9C40537FD5A`. Installed in place on Realme RMX2001 / Android 11 / API 30; pulled `base.apk` has the same SHA-256.
- The phone display stayed asleep. Installation and package identity are verified; visible UI, SAF behavior, and full-list interaction remain unverified on hardware. No personal file was opened or modified.
- Production signing and the remaining capability/device parity gates remain open.

## 2026-12-28 Storage Analyzer continuation

- Storage Analyzer folder review exposes all immediate entries in a lazy list and supports folder drill-down from that list. The native per-directory result cap of 100 entries was removed.
- Flutter 3.50.4 / Dart 3.14.4: **44 tests passed**, analyzer clean. Android unit tests: **32 passed**, zero failures/errors. Android lint: **0 errors, 7 warnings**. Debug assembly succeeded.
- APK: `build/app/outputs/flutter-apk/app-debug.apk`, version `1.0.5+2005`, 208,014,080 bytes, SHA-256 `A1EB842C8B60C98925E631A5DAA6F3DC98AA5BB55B206D6500787857D6CC9F1D`. Installed in place on Realme RMX2001 / Android 11 / API 30; pulled package hash matches.
- Phone screen remained asleep. The install identity is verified, but visible launch, listing, and drill-down remain unverified on-device. Production signing and other parity/device gates remain open.

## 2026-12-28 Deduplicator scan continuation

- Similar-photo scanning no longer stops at 400 MediaStore images or truncates results to 40 groups. A chunk index narrows Hamming-distance comparisons; grouping preserves the previous earliest-file keeper order and checks cancellation during indexing and grouping. Large Files also no longer truncates large photos/videos to 60/40 results; its UI list is lazy.
- Compact duplicate summaries now link to every result through lazy lists. Group rows include media thumbnails, and the exact-duplicate thumbnail opens the shared preview sheet with full path and file metadata. Similar-photo deletion remains manual review only.
- Flutter 3.50.4 / Dart 3.14.4: **44 tests passed**; analyzer clean. Android unit tests: **35 passed**, zero failures/errors, including 3 new grouping tests for the former 40-group limit, distance matching, and cancellation. Android lint passed with **0 errors and 7 warnings**; debug assembly passed.
- Debug APK: `build/app/outputs/flutter-apk/app-debug.apk`, version `1.0.5+2005`, 208,015,466 bytes, SHA-256 `3FE52522C6FE68F06AFCE40A1E044D14C713CDD9E2CECAFF3DD0E6525F497F5F`.
- Installed in place on Realme RMX2001 / Android 11 / API 30. The pulled `base.apk` matches the workspace APK byte-for-byte. The display was asleep; no visible feature interaction was verified. No personal media was opened or changed.
- The scan is still limited to images returned by MediaStore that the app can read. It is not proof of access to every storage volume or provider. Actual large-library performance, previews, destructive flows, codecs, and broader device behavior remain unverified.

## 2026-12-28 guided cache batch continuation

- Guided App Cleaner batches now keep package order and cleared/skipped progress in local preferences. If Android restarts the helper process, the Accessibility service restores the active item and posts Retry/Skip controls. Completion is idempotent, stale delayed completions are rejected, and failed Retry launches keep the notification actions available.
- Added unit coverage for start/empty queue, exactly-once completion, sequential skips, retry selection, stop during pending completion, and restoration after process restart.
- Android unit tests: **40 passed**, zero failures/errors. Android lint: **0 errors, 7 warnings**. Debug build passed. Flutter was unchanged in this slice; the latest Flutter verification remains **44 passing tests** and a clean analyzer.
- Debug APK remains version `1.0.5+2005`, 208,015,466 bytes, SHA-256 `C969983AC6AE46710FAAEE0B10741F7455402B5712060E798BB69C8C147E87EC`. Installed in place on Realme RMX2001 / Android 11 / API 30; pulled `base.apk` hash matches exactly.
- The phone display was asleep. This verifies compilation, state-machine tests, installation, and package identity only. Accessibility actions inside Android Settings, notification actions after an actual process kill, and OEM-specific cache screens remain unverified on-device.

## 2026-12-28 zero-byte OS clutter cleanup review

- Fixed a false-positive System Cleaner result: a matching hidden OS-clutter directory is surfaced only when its safely measured contents exceed 0 bytes. Added a native unit test for zero, negative, and positive sizes.
- Verification: Flutter suite **44 passed** and analyzer clean; Android unit suite **41 passed**, zero failures/errors; Android lint **0 errors, 7 warnings**. The Android debug APK assembled successfully.
- Fresh APK: `build/app/outputs/flutter-apk/app-debug.apk`, version `1.0.5+2005`, 208,015,466 bytes, SHA-256 `7962479144DA2C20B250294AE63991ADA08E4AE334CD3FB0956CD5125648DA02`.
- Installed on Realme RMX2001 / Android 11 / API 30. Pulled installed `base.apk` matched the build hash. Home, Clean, and Settings opened; a read-only device scan completed with no review items and no fatal crash or app ANR observed. No deletion or Trash action was run.
- On API 37 emulator, the prior empty `.trash-storage` 0 B result disappeared after scanning and the app showed �Nothing to clean from last scan.�
- This is a focused regression and smoke verification, not full feature parity or release readiness. Production signing, destructive-failure journeys, SAF/SD providers, codecs, Shizuku, scheduled notifications, widgets, accessibility, and broad OEM coverage remain open.

## 2026-12-28 controlled System Cleaner operation

- On API 37 emulator, created a uniquely named 21 B dummy file inside a generated `.trash-tuya-fixture-20261228` folder. Tuya detected it as one safe OS-clutter result, and the confirmation named the folder, full path, rule, and size before cleanup.
- Confirmed the operation in Tuya. The result sheet reported **Deleted 1**, **Moved to Trash 0**, **Skipped 0**, **Failed 0**, **21 B freed**. ADB confirmed the fixture directory was gone.
- Restored the emulator's temporary `MANAGE_EXTERNAL_STORAGE` app-op to `default`; no personal files were involved. This verifies the synthetic emulator path only, not physical-device destructive cleanup.

## 2026-12-28 App Cleaner inventory smoke check

- On API 37 emulator, temporarily enabled Usage Access and opened App Cleaner. `StorageStatsManager` returned measurable cache estimates for **268 installed packages**; the screen surfaced the count and cache inventory without starting a clear operation.
- No app cache was cleared. The emulator `GET_USAGE_STATS` app-op was restored to `default` and the screen returned to the permission-gate state.
- This verifies read-only cache inventory on one emulator only. Guided Accessibility clearing and OEM Settings journeys remain unverified.
