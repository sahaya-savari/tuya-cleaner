# Tuya Cleaner

Tuya is a free, open-source Android storage cleaner built with Flutter and Kotlin. It brings together storage analysis, explainable cleanup rules, duplicate review, media tools and app management in a compact interface. It has no ads or paywall. Root is not required; Shizuku support is optional.

- **Android package:** `com.siftix.siftix`
- **Android support floor:** API 28 (Android 9)
- **License:** GPL-3.0 (`LICENSE`)
- **Repository:** [sahaya-savari/tuya-cleaner](https://github.com/sahaya-savari/tuya-cleaner)

## Features

- Storage overview and reviewable System Cleaner / App Cleaner findings
- Lazy full-result review for System Cleaner, orphan-folder, SAF scans, and Storage Analyzer folders, with selection or folder navigation available throughout each list
- Package-aware orphan and cache views, with guarded native file operations
- Exact and similar media duplicate review with a keep-at-least-one safeguard
- Shared image/video previews with paths, metadata, keeper state, and compression size comparison
- Resumable Swiper sessions that keep the reviewed file order and undo history; left marks Trash, right keeps
- Large-file browsing, media compression, and swipe-based media review
- Saved cleanup plans and a separately labeled scan-only scheduled job
- Protected-path exclusions scoped to selected tools, with legacy rules applying everywhere
- Custom scan intervals, with Android background deferral explained
- Optional Shizuku integration for operations Android otherwise restricts
- A separate Advanced Access page for optional permissions, Shizuku setup, the guided cache helper, and uninstall watcher
- Optional Shizuku app freeze/restore under Advanced Access; system apps and Tuya are protected, and App Control labels disabled apps
- Custom cleaner rules with size, filename pattern, file/folder targeting, and JSON import/export
- Light and charcoal appearance, compact spacing, reduced-motion-aware animations, and root-tab swipe navigation
- Explicit cleanup outcome sheets, an optional app tour, home-screen widget actions, and scan notifications

Cleanup remains review-first. Android permissions and storage-provider capabilities determine what each device can inspect. MediaStore Trash is used where supported; operations that cannot use Trash require an explicit permanent-delete confirmation. Tuya does not silently bypass Android access limits.

## Access and permissions

- Media permissions let the app find and preview photos, videos, and audio. Android 14+ may grant selected media only.
- Usage Access enables per-app usage and storage estimates; the app remains usable without it.
- All-files access is optional. SAF folder grants provide a narrower alternative for folders and removable storage.
- Notifications are used for scheduled scan results and guided batch progress. Android 13+ asks for notification permission.
- Shizuku and the guided Accessibility helper are optional advanced tools. Neither is needed for ordinary media review; Accessibility only runs after the user starts a reviewed cache batch.

The exact capabilities and Android limits are listed in [permissions and capabilities](docs/ANDROID_PERMISSIONS_AND_CAPABILITIES.md).

## Architecture

Flutter provides the screens, review flows, preferences, and local state. A Kotlin MethodChannel handles Android storage, MediaStore, app inventory, media codecs, notifications, and platform permission handoffs. Shizuku uses a separate constrained AIDL service for optional shell-level access. Data stays on the device except the user-triggered HTTPS update check.

Project areas: `lib/` contains Flutter UI, state, models, and services; `android/app/src/main/` contains the Kotlin bridge, manifest, and Android resources; `test/` and `android/app/src/test/` contain Flutter and Kotlin tests; `docs/` contains audit, compatibility, safety, and release records.

## Screenshots

The historical screenshot archive and current local-only physical-device captures are documented in the [screenshot index](docs/SCREENSHOT_INDEX.md). Current screenshots are not committed because real-device storage state is visible.

## Current verification

The current audit branch is version `1.0.5+2005`. Latest verification reports:

- Flutter: **44 tests passed**, including a 360Ã—800 layout check with 2Ã— text scaling across the four main tabs and an 80-result review-list test; `flutter analyze` reports no issues.
- Android: `:app:testDebugUnitTest` passed **32 tests**; Android Lint passed with seven warnings. The latest APK was installed in place on Realme RMX2001 / Android 11 / API 30 and hash-checked while the phone display was asleep, so visible launch and routes were not verified for this artifact.
- Latest APK: 208,014,080 bytes, SHA-256 `A1EB842C8B60C98925E631A5DAA6F3DC98AA5BB55B206D6500787857D6CC9F1D`. The installed RMX2001 `base.apk` matched byte-for-byte. It is debug-signed.
- Device UI: An earlier source checkpoint has Home, Clean, Schedule, Settings, Advanced Access, and light-theme Home/Settings captures. Those screenshots are not evidence for the latest SAF change. The settings card uses separate storage and scan-status rows.
- Build note: this Windows Gradle workspace needs Kotlin incremental compilation disabled for local builds because its dependency cache fails while closing. The workaround was temporary and is not in `android/gradle.properties`.
- Removal review: delete and Trash flows show selected names, paths, sizes, photo thumbnails, video/file icons, and app icons before the final action. Duplicate keeper copies are marked `KEEP`; SAF image URIs request a native thumbnail when their provider supports decoding.
- Security checks: OSV found no advisories in 56 Pub packages and 109 Maven runtime artifacts; the secret scan reported only three metadata/identifier false positives.
- Still open: production signing and upgrade continuity, full SD-card/SAF provider behavior, Trash cancellation and partial-failure journeys, guided cache-batch OEM verification, timed notification delivery, codec and Shizuku hardware checks, accessibility stress checks, and the complete Android/OEM matrix. Full SD Maid feature parity is not claimed; Android and storage-provider limits still apply.

See [the final verification report](docs/FINAL_VERIFICATION_2026-12-27.md), [UI/UX implementation report](docs/UI_UX_IMPLEMENTATION_REPORT.md), [test matrix](docs/audit/TEST_MATRIX.md), [security audit](docs/audit/PRODUCTION_SECURITY_AUDIT.md), and [release readiness](docs/audit/RELEASE_READINESS.md) for detail. Historical reports are labeled where their evidence describes an older source checkpoint.

## Build

Use Flutter 3.50.4 / Dart 3.14.4 or newer compatible with `pubspec.yaml`:

```powershell
flutter pub get
flutter test
flutter analyze --no-fatal-infos
flutter build apk --debug
```

Release packaging requires the original production signing credentials. This checkout has no production keystore, `android/key.properties`, or signing environment variables, so release packaging fails closed. A debug certificate is not used as a release fallback; provide the existing production credentials before a signed APK/AAB or update-compatible release can be verified.

## Project documents

- [Documentation index](docs/README.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Permissions and Android capabilities](docs/ANDROID_PERMISSIONS_AND_CAPABILITIES.md)
- [Security and data safety](docs/SECURITY_AND_DATA_SAFETY.md)
- [Feature comparison](docs/FEATURE_COMPARISON_MATRIX.md)
- [Known issues](docs/KNOWN_ISSUES.md)
- [Privacy policy](PRIVACY_POLICY.md)
- [Terms](TERMS.md)
- [Contributing](CONTRIBUTING.md)
