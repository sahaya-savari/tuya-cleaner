# Test Matrix

This matrix describes the current audit branch at source version `1.0.5+2005`. Historical audit baselines are retained in the issue tracker and production security report.

## Automated checks

| Check | Command / method | Result | Evidence |
|---|---|---|---|
| Flutter tests | `flutter test --no-pub` | Pass | 37 tests |
| Flutter analysis | `flutter analyze --no-pub` | Pass | No issues found |
| Dart formatting | `dart format --output=none --set-exit-if-changed lib test` | Pass | 33 files, no changes |
| Kotlin unit tests | `gradlew :app:testDebugUnitTest` | Pass | 27 tests |
| Android lint | `gradlew :app:lintDebug` | Pass | No issues found |
| Android debug APK | `gradlew :app:assembleDebug` | Pass | Version 1.0.5 / code 2005, min SDK 28, target 36, compile SDK 37 |
| Release no-key guard | `gradlew :app:packageRelease` without production credentials | Pass | Fails closed before producing a release APK |
| OSV dependencies | Pub and Maven runtime graphs | Pass | 56 Pub packages and 109 Maven artifacts; zero findings |
| Secret scan | `detect-secrets` 1.5.0 | Pass with reviewed false positives | Three metadata/identifier false positives; no actual secret |
| Whitespace | `git diff --check` | Pass | No whitespace errors |

## Device smoke checks

| Device | Install / launch | UI behavior | Destructive behavior |
|---|---|---|---|
| Android emulator, API 28 | Pass | Main activity launched | Not run |
| OnePlus CPH2569, Android 15 / API 35 | Pass; installed base APK hash equals workspace APK hash | Four-step tour, Home/Clean/Schedule/Settings, Home-to-Clean swipe, Clean long-press shortcuts | Not run; no personal files changed |
| Android emulator, API 37 | Pass | Main activity launched | Not run |

Recent physical-device logcat contained no matching fatal exception, ANR, or Flutter error. Notification permission was granted, but notification delivery was not timed or asserted. Screenshots and UI hierarchy captures are local under ignored `build/` output.

## Regression cases

| Case | Expected result | Result |
|---|---|---|
| A target disappears after deletion preflight | Missing path is reported and `allSucceeded` is false | Kotlin suite passed |
| 12 MP original-resolution image estimate | Estimate is bounded and reported | Kotlin suite passed |
| 48 MP original-resolution image with limited heap | Rejected before bitmap decode | Kotlin suite passed |
| Very large image with explicit 1920 px target | Estimate stays well below full-resolution case | Kotlin suite passed |
| Review queue confirmation cancelled | No item is marked cleaned | Flutter suite passed |
| Release package without production signing | Must fail before creating a release APK | Pass |

## Artifact identity

- Local APK: `build/app/outputs/flutter-apk/app-debug.apk`
- Size: 180,352,169 bytes
- SHA-256: `270272315EC6F64FB4820A6C16997830C1451D0476AAD429E2181739D10E79C2`
- Package: `com.siftix.siftix`
- Version: `1.0.5`, code `2005`
- Physical OnePlus CPH2569 installed APK: byte-identical to the local APK
- Signing: Android debug certificate; not suitable as a production release

See [final verification](../FINAL_VERIFICATION_2026-12-27.md), [compatibility matrix](ANDROID_COMPATIBILITY_MATRIX.md), and [release readiness](RELEASE_READINESS.md) for scope and remaining gates.

## Latest physical regression follow-up

| Case | Expected result | Result |
|---|---|---|
| Android 15 scoped-storage permanent delete | System consent appears; selected fixture is removed; keeper remains; result counts and bytes are accurate | Pass on OnePlus CPH2569 using generated 3.2 MB PNG: deleted 1, failed 0, bytes 3.2 MB; keeper remained |
| Dark splash on Android 15 | Logo remains visible against dark background | Pass; light rounded tile and warm outline rendered |
| Dark Clean filter edge | Fade uses dark theme canvas | Pass on OnePlus CPH2569 |
| Compact module diagnostics | Diagnostics starts collapsed and leaves tool list visible | Pass on OnePlus CPH2569 |
| Navigation labels at 1.15 text scale | All four main labels fit | Pass on OnePlus CPH2569 |

Final APK SHA-256: `2B861F6A440DDE69520DDE6B63FA23F439C09EF14C025B845E47674E698B2E7F`; installed OnePlus base APK matched.

## 2026-12-28 SAF deletion result follow-up

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter tests | Pass: 42 tests | Includes native SAF delete response parsing, provider byte count propagation, and unsupported-plugin fallback |
| Flutter analysis | Pass | No issues found |
| Android unit tests | Pass: 32 tests | `:app:testDebugUnitTest`; XML reports show 0 failures and 0 errors. Non-incremental/in-process compiler flags were needed for the local Windows Kotlin cache issue. |
| Android lint | Pass with 7 warnings | Forced `:app:lintDebug`; the local property path was temporarily escaped and restored after the run. |
| Android debug APK | Pass | 208,010,714 bytes; SHA-256 `548660F570BCEEDAA46F68D855AD08D158263BEA737254431DC1EB1D9C7AE122`; version 1.0.5 / code 2005 |
| Realme RMX2001, Android 11 / API 30 | Install pass | Installed in place without clearing app data; pulled `base.apk` SHA-256 exactly matches the local artifact. The screen was locked, so visible launch and route checks were not performed. |
| SAF deletion bytes | Source and Flutter contract verified | Android queries provider size before successful document deletion; physical provider result, cancellation, and stale/unknown size behavior remain unverified. Reported bytes are provider metadata, not measured filesystem blocks. |

| Realme RMX2001, Android 11 / API 30 | Pass for install, launch, read-only routes | Permission gate and duplicate scan; Clean hub, AppControl, schedule dialog, light/dark Settings | No delete/trash/compression; personal files untouched |
| Android emulator, API 37, final APK | Pass | Install, launch, rendered Home | No destructive feature journeys |

## Follow-up: preview before removal (2026-12-27)

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter suite | Pass: 38 tests | Includes removal-review item names, path, keeper marker, confirm and cancel behavior |
| Flutter analyzer | Pass: no issues | Flutter 3.50.4 / Dart 3.14.4 |
| Android debug APK | Pass | 207,929,764 bytes; SHA-256 `5C38065DFB0054783234E7697ADDC00266FDA0D1180E58EE6A9F92EDD5C03654`; pulled installed `base.apk` matches byte-for-byte |
| Realme RMX2001, Android 11 / API 30 | Pass: installed in place and launched | Tuya main activity resumed; sampled log had no fatal exception or ANR. No destructive action or personal-file inspection was done. |
| Removal review source coverage | Pass | Cleaner, App Cleaner, Deep Cleaner, SAF, Deduplicator, Large Files, Swiper, Media Squeeze replacement, and batch cache review show item identity before action. SAF thumbnails depend on provider decoding support. |
| Android lint | Not rerun for this checkpoint | Latest native code compiled in the successful APK build. Prior local lint invocation was blocked by Windows `android/local.properties` escaping. |

The latest physical pass verifies install and launch only. It does not establish preview rendering or deletion behavior on-device; generated fixtures are required for that check.

## Follow-up: moved checkout (2026-12-27)

| Check | Result | Evidence / limits |
|---|---|---|
| Repository path | Pass | `D:\PROJECTS\tuya-cleaner`, commit `e8525e7`, clean working tree and upstream branch intact |
| Flutter analyzer and tests | Pass | No analyzer issues; 38 tests passed from the moved checkout |
| Android debug build | Pass | 180,408,315 bytes; SHA-256 `780E51C6234660D66F0079B0455801B6AF5BB13B09A6369A661387094F52ED72` |
| Physical device comparison | Not run | No device was connected after relocation; previous Realme byte comparison applies to the earlier APK hash above |

## 2026-12-28: narrow layout and large text

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter suite | Pass: 43 tests | New widget test visits all four main tabs at 360Ã—800 and 2Ã— text scale |
| Flutter analyzer | Pass | Flutter 3.50.4 / Dart 3.14.4; no issues |
| Kotlin unit tests | Pass: 32 tests | Zero failures/errors in four Gradle XML suites |
| Android lint | Pass with 7 warnings | Zero errors after correcting ignored local Windows property escaping |
| Android debug build | Pass | 208,009,944 bytes; SHA-256 `737A855E6852058F355724C3273EE618109FA4FE38091D9103A5F5C468A87B4E` |
| Realme RMX2001 / Android 11 / API 30 | Install and byte identity pass | Pulled `base.apk` hash matches; ADB start request and app process succeeded, but display stayed asleep, so no visible launch/layout check or screenshot |

The widget test caught and fixed a Home status-row overflow, floating navigation content overflow, and Schedule header overflow at large text. Schedule month/device and task metadata rows now wrap at narrow widths. This does not verify every feature screen at large text or TalkBack on hardware.

## 2026-12-28 complete result review

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter suite | Pass: 44 tests | Full-result widget test opens an 80-row list, changes selection, and scrolls to row 79 at 2Ã— text |
| Flutter analyzer | Pass | Flutter 3.50.4 / Dart 3.14.4; no issues |
| Kotlin unit tests | Pass: 32 tests | Zero failures/errors across four Gradle XML suites |
| Android lint | Pass with 7 warnings | Zero errors |
| Android debug build | Pass | 208,012,759 bytes; SHA-256 `6DD017B8C9CA617227BE3FAE327FD106E02808A53EEF2F4D24A1D9C40537FD5A` |
| Realme RMX2001 / Android 11 / API 30 | Install and byte identity pass | Pulled `base.apk` hash matches; display was asleep, so no visible UI or full-list interaction check |

System Cleaner, Corpse Finder, and SAF result review now exposes all entries returned by their scan. Native traversal limits remain 15,000 filesystem entries and 5,000 SAF documents. Physical provider behavior is still unverified.

## 2026-12-28 Storage Analyzer full directory review

- Storage Analyzer now exposes every immediate directory entry through a lazy `View all` sheet, with folder navigation from the sheet. The native per-directory 100-entry result cap was removed.
- Flutter tests: **44 passed**; analyzer clean. Android unit tests: **32 passed**; lint: **0 errors, 7 warnings**; debug build passed.
- Debug APK: 208,014,080 bytes, SHA-256 `A1EB842C8B60C98925E631A5DAA6F3DC98AA5BB55B206D6500787857D6CC9F1D`; installed in place and hash-matched on Realme RMX2001 / API 30. Display remained asleep, so directory UI was not inspected on-device.

## 2026-12-28 Deduplicator scan continuation

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter tests | Pass: 44 tests | Full-result widget list still verifies lazy review and selection at 2x text |
| Flutter analysis | Pass | Flutter 3.50.4 / Dart 3.14.4; no issues |
| Android unit tests | Pass: 35 tests | Zero failures/errors; 3 SimilarPhotoGrouping tests cover distance, cancellation, and more than 40 groups |
| Android lint | Pass with 7 warnings | Zero errors |
| Android debug build | Pass | 208,015,466 bytes; SHA-256 `3FE52522C6FE68F06AFCE40A1E044D14C713CDD9E2CECAFF3DD0E6525F497F5F` |
| Realme RMX2001 / Android 11 / API 30 | Install and byte identity pass | Installed in place and pulled `base.apk` hash matches. Display remained asleep; no visible Deduplicator interaction was verified. |

The 400-image and 40-group limits were removed. MediaStore visibility and readable-file access still define the scan scope; large-library performance and destructive interaction remain unverified on hardware.

## 2026-12-28 guided cache batch continuation

| Check | Result | Evidence / limits |
|---|---|---|
| Android unit tests | Pass: 41 tests | Zero failures/errors; 5 GuidedCacheBatchState tests cover queue progression, retry/skip, stop, and recovery |
| Android lint | Pass with 7 warnings | Zero errors |
| Android debug build | Pass | 208,015,466 bytes; SHA-256 `C969983AC6AE46710FAAEE0B10741F7455402B5712060E798BB69C8C147E87EC` |
| Realme RMX2001 / Android 11 / API 30 | Install and byte identity pass | Display asleep; Accessibility and notification controls were not exercised |

Flutter was unchanged; its latest run remains 44 tests passed with no analyzer issues. Android Settings automation and process-kill recovery still need attended device verification.

## 2026-12-28 zero-byte System Cleaner regression

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter tests and analysis | Pass: 44 tests; no analyzer issues | Flutter 3.50.4 / Dart 3.14.4 |
| Android unit tests | Pass: 41 tests | Zero failures/errors; OS-clutter size reporting covers negative, zero, and positive sizes |
| Android lint and debug build | Pass: 0 errors, 7 warnings; APK assembled | APK SHA-256 `7962479144DA2C20B250294AE63991ADA08E4AE334CD3FB0956CD5125648DA02` |
| Realme RMX2001 / Android 11 / API 30 | Install, byte identity, navigation, and read-only scan pass | Home/Clean/Settings opened; no destructive action; no fatal crash or app ANR observed |
| API 37 emulator | Empty OS-clutter regression pass | `.trash-storage` with 0 B no longer appears as a cleanup result |

This checkpoint is a focused smoke test. It does not close the remaining feature, provider, codec, Shizuku, notification, widget, accessibility, or device-matrix gaps.

## 2026-12-28 controlled emulator cleanup

| Check | Result | Evidence / limits |
|---|---|---|
| System Cleaner candidate review | Pass on API 37 emulator | One generated 21 B hidden-folder canary appeared with its rule and size |
| Confirmation and operation result | Pass on API 37 emulator | Confirmation showed full path and 21 B; result reported 1 deleted, 0 trashed, 0 skipped, 0 failed, 21 B freed |
| Fixture cleanup | Pass | ADB confirmed the generated fixture folder was absent; temporary all-files app-op restored to default |

This synthetic test verifies only the emulator path. No physical-device destructive operation was run.

## 2026-12-28 App Cleaner inventory

| Check | Result | Evidence / limits |
|---|---|---|
| Usage Access cache inventory | Pass on API 37 emulator | Progress UI advanced through 269 installed packages; 268 had measurable cache estimates |
| App Cleaner progress feedback | Pass on API 37 emulator | Live status and progress indicator advanced during the scan and cleared on completion |
| Destructive action | Not run | No cache clear or guided batch was started |
| Test permission cleanup | Pass | Emulator `GET_USAGE_STATS` app-op restored to `default` |
| Realme artifact install | Pass on RMX2001 / API 30 | Version 1.0.5 (2005); installed `base.apk` SHA-256 matched the built APK. Device remained locked, so no visible launch or guided cache clearing was verified in this pass. |

This is a read-only emulator check. Android Settings and guided Accessibility clearing still require device/OEM verification.

## 2026-12-28 removable-volume System Cleaner

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter tests | Pass: 44 tests | Includes the removable-volume model capability flag; Flutter 3.50.4 |
| Flutter analyzer | Pass | No issues found |
| Android unit tests | Pass: 42 tests | Includes external-volume root resolver and malformed-path cases |
| Android lint | Pass: 0 errors, 8 warnings | Full `:app:lintDebug --rerun-tasks` |
| Android debug APK | Pass | 208,103,105 bytes; SHA-256 `3FCC727DD6AC9CB72BADE96CF65D1C5F995E0BA83378009BF393913AAD75A827`; package `com.siftix.siftix`, version 1.0.5+2005 |
| API 37 emulator public volume | Pass, synthetic fixture | System Cleaner found a generated 21 B hidden directory under `/storage/0000-0000`; confirmation showed name and full path; app deleted it; ADB confirmed absence. All-files app-op restored to `default`. This was an emulator public volume, not physical SD media. |
| Realme RMX2001 / API 30 | Install identity pass | Installed package version 1.0.5+2005; pulled `base.apk` SHA-256 matched the build. Device remained locked, so no visible UI or physical removable-volume test was performed. |

Mounted removable volumes are listed with per-volume direct-access status. Volumes with Android path access join System Cleaner and guarded deletion; otherwise the UI offers the SAF folder picker. The 15,000-entry scan budget is shared across roots. Physical SD cards, OEM/provider variations, and broader API coverage remain pending.


## 2026-12-28 removable MediaStore cleanup guard

| Check | Result | Evidence / limits |
|---|---|---|
| Flutter suite | Pass: 44 tests | Flutter 3.50.4; the native-only change does not modify Flutter source |
| Flutter analyzer | Pass | No issues found |
| Android unit tests | Pass: 43 tests | Path safety suite now checks explicit removable-root acceptance, internal-only rejection, and exclusion rejection |
| Android lint | Pass: 0 errors, 8 warnings | Forced `:app:lintDebug --rerun-tasks`; ignored `android/local.properties` path escaping corrected locally |
| Android debug build | Pass | 208,103,105 bytes; SHA-256 `095B22F1DEA9D397C222AC2C4B784412727550AD5D8627B80FDE056DD0257448`; version 1.0.5+2005 |
| API 37 emulator installation | Pass | Package metadata reports version 1.0.5 / code 2005; sampled logcat had no fatal exception or app ANR. Removable-media MediaStore consent UI was not exercised. |

MediaStore Trash and permanent-delete consent path checks now include roots of mounted removable volumes. Android still presents the consent request; this does not enable direct filesystem access. Physical SD card and provider journey remain pending.


## 2026-12-28 Corpse Finder removable-root continuation

| Check | Result | Evidence / limits |
|---|---|---|
| Android unit tests | Pass: 44 tests | Includes UUID-style storage root filtering; rejects `emulated`, `self`, malformed names, and primary root |
| Android lint | Pass: 0 errors, 8 warnings | Forced full lint run |
| Android debug build | Pass | 208,103,105 bytes; SHA-256 `65A9588AB697A8CB368C64EB20AE93ABC664668EE8123A4D2A013778396F2691`; version 1.0.5+2005 |
| API 37 emulator | Install and identity pass | Pulled installed base APK hash matches the build. Shizuku and an SD orphan fixture were not exercised. |

The standard Corpse Finder scan adds direct-access removable roots. Shizuku's existing Android/data, obb, and media service allowlist now includes UUID-style volumes confirmed in `/proc/self/mountinfo`; package/cache scanning and deletion remain inside those roots. Physical card and privileged-operation verification remain pending.


## 2026-12-28 Messenger Junk removable candidate review

| Check | Result | Evidence / limits |
|---|---|---|
| Android unit tests | Pass: 45 tests | New scanner test verifies a removable candidate, volume label, byte count, and scoped exclusion |
| Android lint | Pass: 0 errors, 8 warnings | Full `:app:lintDebug --rerun-tasks` |
| Android debug build | Pass | 208,103,105 bytes; SHA-256 `A7A3E6C70D77D4A39D4E5FC368A01E4C1ECF594CAC00D50429864A086A6DA2EC`; version 1.0.5+2005 |
| API 37 emulator | Install and identity pass | Pulled `base.apk` hash matched. App-op `MANAGE_EXTERNAL_STORAGE` was restored to `default`. The emulator's public volume was read-only to shell and app UID, so live candidate scan was not possible. |

Messenger Junk now checks existing candidate paths across directly accessible removable roots. No fixture was left on the emulator. Physical SD and provider behavior remain pending.


## 2026-12-28 scheduled scan notification journey

| Check | Result | Evidence / limits |
|---|---|---|
| JobScheduler setup | Pass | Scheduled job 7001 with charging constraint disabled for the synthetic run; forced through `cmd jobscheduler run -f` |
| Synthetic scan | Pass | Internal Download `.tuya_schedule_fixture_20261228.tmp`, 27 B, backdated to 2020; persisted last count = 1 and last bytes = 27 |
| Result notification | Pass on API 37 emulator | NotificationManager exposed ID 7002, channel `tuya_scheduled_scans`, title `Tuya found 1 cleanup item(s)` |
| No automatic deletion | Pass | Job implementation only records findings and notifies; canary remained until removed by exact MediaStore row after verification |
| Test state cleanup | Pass | Job disabled/canceled; `MANAGE_EXTERNAL_STORAGE` restored to `default`; notification permission revoked; exact canary no longer appears in MediaStore query |

Physical notification timing and widget Scan/Review actions remain unverified.


## 2026-12-28 scheduled custom-rule serialization

| Check | Result | Evidence / limits |
|---|---|---|
| Android unit tests | Pass: 46 tests | Added regression coverage for scheduled rule pattern, pattern mode, target type, minimum size/age, extensions, and enabled state |
| Android lint | Pass: 0 errors, 8 warnings | Full `:app:lintDebug --rerun-tasks` with temporary ignored local.properties escaping and 1.5 GB Gradle heap; original local.properties restored afterward |
| Debug APK build | Pass | Repository Flutter 3.50.4 / Dart 3.14.4; Flutter wrapper first hit the known Kotlin incremental-cache close issue, then `:app:assembleDebug -Pkotlin.incremental=false` passed. APK 208,103,105 bytes; SHA-256 `7C5D03C879830D380E4190C6DF8D1699BFEA56C18D2C33A7C25C020CC5C118DD`. |
| API 37 install and identity | Pass | Version 1.0.5 / code 2005 installed and launched; pulled `base.apk` SHA-256 matches the local artifact exactly. |
