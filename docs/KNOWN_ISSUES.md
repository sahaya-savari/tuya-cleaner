# Known Issues and Blockers

## Release blockers

1. **Production signing continuity is unverified.** This workspace has no production keystore. Release packaging fails closed, and the APK built here is debug-signed.
2. **Physical-device coverage is incomplete.** The current build was installed and launched on an API 37 emulator. This does not cover OEM storage permissions, Android 9–16 behavior, codecs, reboot persistence, Shizuku, or notification timing on hardware.
3. **Media codec fixtures are incomplete.** EXIF/orientation, HEIC, corrupt input, low-space, and encoder failure cases still need synthetic device tests.
4. **Supply-chain checks remain open.** Dependency vulnerability and secret scans were not run.
5. **Android lint is blocked by dependency resolution in this environment.** `:app:lintDebug` could not resolve AndroidX test and Robolectric dependencies because `dl.google.com` DNS was unavailable.

## Current quality notes

- Flutter tests: 35 passed.
- Flutter analysis: zero errors; 32 informational notices remain, chiefly Flutter Material import deprecations and existing async/style notices.
- `dart format --output=none --set-exit-if-changed lib test`: passed with no changed files.
- Android debug build and Kotlin unit-test task: passed.
- Gradle reports AGP 9 legacy variant API and plugin configuration deprecations.
- Trash availability depends on Android version and provider permissions. Cancelled or unavailable MediaStore Trash requests leave the source in place.
- SAF document deletion is permanent because generic document providers do not expose Android MediaStore Trash semantics; the app asks for explicit confirmation.
- Android scoped-storage limits remain. Android/data, Android/obb, app caches, APKs, and other categories depend on access grants or optional Shizuku.
- Calendar entries are saved in-app cleanup plans. The scheduled Android job scans and notifies; it does not delete.
- The app tour is a short guided dialog with replay in Settings, not an anchored spotlight tour.
- `File` checks reduce path and symlink risk but cannot make a multi-file deletion atomic against concurrent filesystem changes.

See [the test matrix](audit/TEST_MATRIX.md), [compatibility matrix](audit/ANDROID_COMPATIBILITY_MATRIX.md), and [release readiness](audit/RELEASE_READINESS.md) for evidence and remaining work.
