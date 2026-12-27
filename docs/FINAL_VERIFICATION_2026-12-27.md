# Final Verification — 2026-12-27

This report supersedes older test counts and device statements in historical reports for the current audit branch.

## Checks run

| Check | Result |
|---|---|
| Flutter test suite, Flutter 3.50.4 / Dart 3.14.4 | **Pass — 35 tests** |
| Flutter analyzer with informational notices non-fatal | **Pass — zero errors; 32 infos** |
| Dart format check for `lib/` and `test/` | **Pass — 32 files checked, zero changed** |
| Android debug APK build | **Pass** |
| Kotlin Android unit tests, Gradle `--rerun-tasks` | **Pass — `:app:testDebugUnitTest` completed successfully; all 61 Gradle tasks executed** |
| Android lint | **Blocked — Gradle could not resolve AndroidX test and Robolectric artifacts because `dl.google.com` DNS was unavailable** |
| `git diff --check` | **Pass** |

The release signing guard was checked without credentials. `:app:packageRelease` failed with the expected production-keystore error before producing a release artifact.

## Emulator check

The built debug APK was installed on the API 37 emulator and launched. The first startup capture showed an Android system “Digital Wellbeing isn’t responding” dialog. After choosing Wait, Tuya rendered its Home screen and remained the resumed app. The checked log window contained no Tuya fatal exception or Flutter error. This emulator check does not establish physical-device, OEM, permission, codec, scheduled-notification, or reboot behavior.

## Artifact

- File: `build/app/outputs/apk/debug/app-debug.apk`
- Size: 221,148,022 bytes
- SHA-256: `FE471A8ECFA1DA52763FE5131279CB4EF396ED8D594406CBD2AC420E19B726B8`
- Type: debug-signed verification APK; not suitable as a production release

## Still open

- Physical-device coverage across supported Android versions and OEMs.
- Original production signing key fingerprint and upgrade continuity.
- Synthetic image/video codec fixtures, notification timing, widget actions, reboot, Shizuku and low-space journeys on hardware.
- Dependency and secret scanning.
- Android lint after Google Maven DNS/network access is restored.
