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
- Shared image/video previews with paths, metadata, keeper state, and compression size comparison
- Large-file browsing, media compression, and swipe-based media review
- Saved cleanup plans and a separately labeled scan-only scheduled job
- Protected-path exclusions scoped to selected tools, with legacy rules applying everywhere
- Custom scan intervals, with Android background deferral explained
- Optional Shizuku integration for operations Android otherwise restricts
- Light and charcoal appearance, compact spacing, reduced-motion-aware animations, and root-tab swipe navigation
- Explicit cleanup outcome sheets, an optional app tour, home-screen widget actions, and scan notifications

Cleanup remains review-first. Android permissions and storage-provider capabilities determine what each device can inspect. MediaStore Trash is used where supported; operations that cannot use Trash require an explicit permanent-delete confirmation. Tuya does not silently bypass Android access limits.

## Current verification

The current audit branch is version `1.0.5+2005`. Latest verification reports:

- Flutter: **38 tests passed** with `--concurrency=1`; `flutter analyze --no-pub` reports no issues.
- Android: the latest debug APK builds successfully and compiles the current Kotlin bridge. The prior Android unit suite passed 27 tests; lint has not been rerun after this preview bridge change.
- Latest post-move APK: 180,408,315 bytes, SHA-256 `780E51C6234660D66F0079B0455801B6AF5BB13B09A6369A661387094F52ED72`. It was rebuilt from the relocated checkout; the phone was disconnected for this check. The prior Realme install matched the preceding APK recorded in the final report.
- Devices: the preceding APK was installed in place and launched on Realme RMX2001 / Android 11 / API 30. Android reported Tuya's main activity resumed, with no fatal exception or ANR in sampled logs. That launch check did not submit a deletion or inspect personal files. Earlier OnePlus CPH2569 and API 28/API 37 emulator evidence is recorded in the final report.
- Removal review: delete and Trash flows show selected names, paths, sizes, photo thumbnails, video/file icons, and app icons before the final action. Duplicate keeper copies are marked `KEEP`; SAF image URIs request a native thumbnail when their provider supports decoding.
- Security checks: OSV found no advisories in 56 Pub packages and 109 Maven runtime artifacts; the secret scan reported only three metadata/identifier false positives.
- Still open: production signing and upgrade continuity, Trash cancellation and partial-failure journeys, timed notification delivery, codec and Shizuku hardware checks, accessibility stress checks, and the complete Android/OEM matrix.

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
