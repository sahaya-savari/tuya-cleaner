# Tuya Cleaner

Tuya is a free, open-source Android storage cleaner built with Flutter and Kotlin. It brings together storage analysis, explainable cleanup rules, duplicate review, media tools and app management in a compact interface. It has no ads or paywall. Root is not required; Shizuku support is optional.

- **Android package:** `com.siftix.siftix`
- **Android support floor:** API 28 (Android 9)
- **License:** GPL-3.0 (`LICENSE`)
- **Repository:** [sahaya-savari/tuya-cleaner](https://github.com/sahaya-savari/tuya-cleaner)

## Features

- Storage overview and reviewable System Cleaner / App Cleaner findings
- Package-aware orphan and cache views, with guarded native file operations
- Exact and similar media duplicate review with a keep-at-least-one safeguard
- Large-file browsing, media compression, and swipe-based media review
- Saved cleanup plans and a separately labeled scan-only scheduled job
- Optional Shizuku integration for operations Android otherwise restricts
- Light and charcoal appearance, compact spacing, reduced-motion-aware animations, and root-tab swipe navigation
- Explicit cleanup outcome sheets, an optional app tour, home-screen widget actions, and scan notifications

Cleanup remains review-first. Android permissions and storage-provider capabilities determine what each device can inspect. MediaStore Trash is used where supported; operations that cannot use Trash require an explicit permanent-delete confirmation. Tuya does not silently bypass Android access limits.

## Current verification

The latest local verification on the audit branch reports:

- Flutter: **35 tests passed**; analyzer has no errors and 32 informational notices, mostly Material import deprecations.
- Dart formatting: `lib/` and `test/` checked with no files needing formatting.
- Android: debug APK build and Kotlin unit-test task succeeded.
- Emulator: API 37 installed and launched the app; the home screen rendered and no Tuya crash was found in the checked logs.
- Physical-device, release-signing continuity, full Android-version matrix, timed notification delivery, and codec fixture checks remain open.

See [the final verification report](docs/FINAL_VERIFICATION_2026-12-27.md), [UI/UX implementation report](docs/UI_UX_IMPLEMENTATION_REPORT.md), [test matrix](docs/audit/TEST_MATRIX.md), [security audit](docs/audit/PRODUCTION_SECURITY_AUDIT.md), and [release readiness](docs/audit/RELEASE_READINESS.md) for detail. Historical reports are labeled where their evidence describes an older source checkpoint.

## Build

Use Flutter 3.50.4 / Dart 3.14.4 or newer compatible with `pubspec.yaml`:

```powershell
flutter pub get
flutter test
flutter analyze --no-fatal-infos
flutter build apk --debug
```

Release packaging requires the original production signing credentials. A debug certificate is not used as a release fallback.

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
