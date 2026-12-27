> Current-source implementation and verification status is recorded in [UI_UX_IMPLEMENTATION_REPORT.md](UI_UX_IMPLEMENTATION_REPORT.md), [audit/TEST_MATRIX.md](audit/TEST_MATRIX.md), [audit/PRODUCTION_SECURITY_AUDIT.md](audit/PRODUCTION_SECURITY_AUDIT.md), and [audit/RELEASE_READINESS.md](audit/RELEASE_READINESS.md). Older evidence is labeled as historical where it does not describe this checkout.

> Latest local check results: [FINAL_VERIFICATION_2026-12-27.md](FINAL_VERIFICATION_2026-12-27.md).

# Tuya Cleaner — Final Documentation Index

Welcome to the consolidated documentation for **Tuya Cleaner** (`com.siftix.siftix`). Version `1.0.5+2005` has 38 passing Flutter tests and physical OnePlus CPH2569 / API 35 and Realme RMX2001 / API 30 checks, plus APK launch checks on API 28 and API 37 emulators. The latest build is installed on Realme and launches with its main activity resumed. Visual pre-removal review now includes file and app identity, paths, sizes, and supported media thumbnails; the latest phone pass did not exercise destructive actions. Production signing and deeper hardware journeys remain open. See [final verification](FINAL_VERIFICATION_2026-12-27.md).

## Documentation Map

| Document | Purpose |
|---|---|
| [PROJECT_OVERVIEW.md](PROJECT_OVERVIEW.md) | Identity, goals, tech stack, no-root philosophy, license |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Flutter ↔ MethodChannel/EventChannel ↔ Kotlin ↔ Shizuku/Android API architecture |
| [FEATURE_IMPLEMENTATION_REPORT.md](FEATURE_IMPLEMENTATION_REPORT.md) | Module-by-module implementation report (all 12 areas) |
| [FEATURE_COMPARISON_MATRIX.md](FEATURE_COMPARISON_MATRIX.md) | Parity matrix vs SD Maid SE (`eu.darken.sdmse`) & Cleanly (`Blocked`) |
| [ANDROID_PERMISSIONS_AND_CAPABILITIES.md](ANDROID_PERMISSIONS_AND_CAPABILITIES.md) | Permissions, Scoped Storage, SAF, MediaStore, Shizuku, rootless limits |
| [SECURITY_AND_DATA_SAFETY.md](SECURITY_AND_DATA_SAFETY.md) | PathSafety, atomic deletes, symlink/traversal guards, Trash-first safety |
| [TESTING_REPORT.md](TESTING_REPORT.md) | Exact automated test results (Flutter, Kotlin JVM, XML, format check) |
| [DEVICE_TEST_REPORT.md](DEVICE_TEST_REPORT.md) | Real hardware verification on OnePlus `CPH2569` (Android 15) |
| [UI_UX_REVIEW.md](UI_UX_REVIEW.md) | Design system, live visual polish fixes, responsiveness, accessibility |
| [UI_UX_IMPLEMENTATION_REPORT.md](UI_UX_IMPLEMENTATION_REPORT.md) | Current compact UI, theme, animation, navigation, feedback, and verification summary |
| [BUILD_AND_RELEASE_REPORT.md](BUILD_AND_RELEASE_REPORT.md) | Debug & split release APK details, SHA-256, signing blocker |
| [KNOWN_ISSUES.md](KNOWN_ISSUES.md) | Verified limitations, blockers, and technical debt |
| [REMAINING_WORK.md](REMAINING_WORK.md) | Actionable prioritized tasks with acceptance criteria |
| [CLEANUP_CHANGELOG.md](CLEANUP_CHANGELOG.md) | Archive/cleanup log preserving all prior history |
| [SCREENSHOT_INDEX.md](SCREENSHOT_INDEX.md) | Complete index of genuine Android 15 screenshots + privacy exclusions |

> **Status Vocabulary Used Consistently:** `Implemented and verified` · `Implemented, not fully verified` · `Partially implemented` · `Not implemented` · `Blocked` · `Not applicable`.
