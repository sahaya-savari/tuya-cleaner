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
