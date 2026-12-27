# Known Issues and Blockers

## Release blockers

1. **Production signing continuity is unverified.** No production keystore is available in this workspace. Release packaging fails closed; the verified APK is debug-signed.
2. **Physical-device coverage is partial.** Version 1.0.5 launched on a OnePlus CPH2569 / Android 15 / API 35 and on API 28 and API 37 emulators. The phone check covered the tour, navigation, swipe navigation, and long-press shortcuts. It did not cover cleanup, Trash, Shizuku, codecs, reboot persistence, or timed notification delivery.
3. **Media codec fixtures are incomplete.** EXIF/orientation, HEIC, corrupt input, low-space, and encoder-failure cases still need synthetic device tests.
4. **Accessibility stress coverage is incomplete.** TalkBack and large text scales have not been checked across the full screen set.

## Current quality notes

- Flutter tests: 35 passed; analyzer reports no issues; Dart format check passed for `lib/` and `test/`.
- Android: 27 Kotlin unit tests passed, `:app:lintDebug` reports no issues, and the debug APK build passed.
- OSV: zero findings across 56 hosted Pub packages and 109 Maven runtime artifacts after updating Guava to `33.8.0-android`.
- Secret scan: three false positives from Flutter revision metadata and Xcode scheme identifiers; no actual secret identified.
- Gradle/AGP still reports toolchain deprecation and configuration notices.
- Trash availability depends on Android version and provider permissions. Cancelled or unavailable MediaStore Trash requests leave the source in place.
- SAF document deletion is permanent because generic document providers do not expose Android MediaStore Trash semantics; the app asks for explicit confirmation.
- Android scoped-storage limits remain. Android/data, Android/obb, app caches, APKs, and other categories depend on access grants or optional Shizuku.
- Calendar entries are saved in-app cleanup plans. The scheduled Android job scans and notifies; it does not delete.
- The app tour is a short guided dialog with replay in Settings, not an anchored spotlight tour.
- `File` checks reduce path and symlink risk but cannot make a multi-file deletion atomic against concurrent filesystem changes.

See [final verification](FINAL_VERIFICATION_2026-12-27.md), [the test matrix](audit/TEST_MATRIX.md), [compatibility matrix](audit/ANDROID_COMPATIBILITY_MATRIX.md), and [release readiness](audit/RELEASE_READINESS.md) for evidence and remaining work.
