# Test Matrix

> The table below is the original audit baseline. The [final verification report](../FINAL_VERIFICATION_2026-12-27.md) supersedes its earlier Flutter count, analyzer count, artifact hash, and device-attached status for the current branch.

## Local baseline and post-change results

| Check | Command / method | Result | Evidence / notes |
|---|---|---|---|
| Repository identity | `git rev-parse`, `git status`, `git cat-file -t b189b0e` | Pass | Repo checkout is `tuya-cleaner`; baseline exists; starting tree was clean; current branch is local audit branch. |
| Flutter / Dart | Flutter 3.50.4, Dart 3.14.4 | Pass | SDK at `C:\Users\SANTO\develop\flutter_3.50.4`; PATH Flutter 3.47.7 is too old for the project’s `^3.14.0` constraint. |
| Flutter tests | `flutter test` | Pass, 29 tests | Full post-change suite passed. No personal media used. |
| Flutter analyze | `flutter analyze --no-fatal-infos` | Pass with 24 infos | No errors or warnings; 24 `material.dart` deprecation infos remain. |
| Dart formatting | `dart format --output=none --set-exit-if-changed .` | Fail on baseline | Reports 24 pre-existing files; no full-tree rewrite made. Changed Dart files were formatted individually. |
| Kotlin unit tests | `gradlew :app:testDebugUnitTest --tests com.siftix.siftix.PathSafetyTest '-Pkotlin.incremental=false'` | Pass | Includes path safety, disappearing-target, and squeeze-memory policy cases. |
| Android debug build | `gradlew :app:assembleDebug '-Pkotlin.incremental=false'` | Pass | Flutter CLI build hit the workspace’s Kotlin incremental-cache close error; the direct Gradle build with incremental compilation disabled completed successfully. |
| Release no-key failure | `gradlew :app:packageRelease '-Pkotlin.incremental=false'` with no signing credentials | Pass | Failed at `:app:packageReleaseResources` with the explicit missing-production-keystore error; no release APK was created. |
| Android lint | Not run | Not run | No configured lint evidence collected. |
| Dependency vulnerability scan | Not run | Not run | No current scan evidence collected. |
| Secret scan | Not run | Not run | No current scan evidence collected. |
| XML parsing | Python XML parser across Android XML files | Pass, 15 files | All 15 Android XML files parsed successfully. Exported components, permissions, service/provider declarations also received source review. |
| Physical device | No current-source install/test | Not run | Historical screenshot archive is for commit `b189b0e`, Android 15/API 35. No personal files were touched. |

## Regression cases added

| Case | Expected result | Result |
|---|---|---|
| A target disappears after deletion preflight | Missing path is reported and `allSucceeded` is false | Gradle suite passed |
| 12 MP original-resolution image estimate | Approx. 48,000,000 bytes | Gradle suite passed |
| 48 MP original-resolution image with limited heap | Rejected before bitmap decode | Gradle suite passed |
| Very large image with explicit 1920 px target | Estimate is bounded well below full-resolution case | Gradle suite passed |
| Review queue confirmation cancelled | No item is marked cleaned | Existing Flutter widget test passed |
| Release package without production signing | Must fail before creating a release APK | Pass |

## Artifact identity

The local debug artifact is `build/app/outputs/flutter-apk/app-debug.apk` (221,148,022 bytes, SHA-256 `770C3B4515ACB06BE42BCA747D96631EB36B1A95E38F646BA440A142125425C9`). `aapt` reports application ID `com.siftix.siftix`, version `1.0.0` / code `1`, min SDK 28, compile SDK 36, and target SDK 36. `apksigner` reports the Android debug certificate (`db6c8a91b7691c7e64e5cb20c46cc79976d852125739e8766c335c50862cadd0`). This is a verification-only debug APK, not a release artifact. No ADB device was attached. Production certificate fingerprint and release APK hash remain unavailable until the owner supplies the original release credentials.
