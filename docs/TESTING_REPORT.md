# Testing Report — Tuya Cleaner
> **Historical evidence:** This report describes an earlier source/build checkpoint and is not validation of the current audit branch. See [the current audit](audit/PRODUCTION_SECURITY_AUDIT.md) and [release readiness](audit/RELEASE_READINESS.md).


- **Date:** December 26, 2026
- **Branch:** `feat/sd-cleaner-full-parity` (`HEAD ffcee43`, `main` untouched at `81abb51`)
- **Toolchain:** Flutter `3.50.4` (`C:\Users\SANTO\develop\flutter_3.50.4`), Dart `3.14.4`, Gradle `9.5.0`, Build-Tools `36.1.0`, JDK 25.

## Automated Tests

| Check | Exact Command | Outcome | Evidence |
|---|---|---|---|
| `flutter pub get --offline` | `flutter.bat pub get --offline` | **PASS** (exit `0`) | Saved in `test-results/flutter_pub_get.txt` |
| `flutter analyze` | `flutter.bat analyze --no-fatal-infos` | **PASS** (exit `0`) | **0 errors, 0 warnings**, `24` `material.dart` deprecation infos (`8.3s`) |
| `flutter test` | `flutter.bat test --no-pub` | **PASS** (exit `0`) | **23 / 23 passed** (`7s`), incl. 3 new regression tests |
| Kotlin JVM `PathSafetyTest` | `gradlew.bat :app:testDebugUnitTest "-Pkotlin.incremental=false" --no-daemon` | **PASS** (exit `0`) | `BUILD SUCCESSFUL`, **11 / 11 passed**, `0` failures, `0` errors, `0` skipped |
| Android XML Validation | PowerShell `[xml]` parse over `android/app/src/main/res/**/*.xml` | **PASS** | **11 / 11 valid, 0 errors** |
| `dart format --output=none --set-exit-if-changed` | 8 edited Dart files | **INFO** (exit `1`) | Pre-existing style diffs; not mass-reformatted to keep diffs minimal |

## Tests That Could Not Be Run / Blocked
- **Blocked:** Authorized Shizuku IPC operations (Shizuku stopped on `CPH2569`).
- **Not run:** Live synthetic destructive deletion & Media Squeeze encoding (deferred to owner's device to guarantee zero personal data risk).
- **Not run:** Clean `armeabi-v7a` device install, physical Android 16 run, 24h `ScheduledSweepJobService` trigger, device reboot test.

## Known Tooling Note
On Windows, `:shared_preferences_android` Kotlin daemon occasionally locks incremental cache files. Running `gradlew.bat --stop`, removing `build/shared_preferences_android/kotlin`, and passing `"-Pkotlin.incremental=false"` resolves it cleanly without modifying `android/gradle.properties`.

## Follow-up verification — 2026-12-27

The values above belong to the historical checkpoint identified at the top of this report. Current results are in [FINAL_VERIFICATION_2026-12-27.md](FINAL_VERIFICATION_2026-12-27.md): 35 Flutter tests and 27 Kotlin tests passed; analyzer, Android lint, formatting, and debug build passed. Version 1.0.5 launched on API 28 and API 37 emulators and on OnePlus CPH2569 / API 35, where the tour, tabs, swipe navigation, and Clean long-press shortcuts were exercised. The phone install matched the workspace APK by SHA-256. Production signing and deeper hardware checks remain open.
