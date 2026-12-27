# Build & Release Report — Tuya Cleaner v1.0.0
> **Historical evidence:** This report describes an earlier source/build checkpoint and is not validation of the current audit branch. See [the current audit](audit/PRODUCTION_SECURITY_AUDIT.md) and [release readiness](audit/RELEASE_READINESS.md).


- **Build Date:** December 26, 2026
- **Branch:** `feat/sd-cleaner-full-parity` (`HEAD ffcee43`, local only; `main` untouched at `81abb51`)
- **Toolchain:** Flutter `3.50.4` / Dart `3.14.4` / Gradle `9.5.0` / Build-Tools `36.1.0` / JDK 25
- **Package Metadata (`aapt2`):** `com.siftix.siftix`, `versionName='1.0.0'`, `versionCode='2001'` (`arm64-v8a`) / `'1001'` (`armeabi-v7a`), `minSdk='28'`, `targetSdk='36'`, `compileSdk='36'`

## Built APKs (`build-output/`)

| File | Build Type | ABI | Exact Size | SHA-256 | Signing Status |
|---|---|---|---|---|---|
| `tuya-cleaner-arm64-v8a-release-debugsigned.apk` | Release (split, R8 + shrink) | `arm64-v8a` | `21,198,627` B (**20.22 MB**) | `14DD755C8083950E381C6C9D9066E9A90A35A89C0AE282EFF3A91DFE889B27AF` | **`CN=Android Debug`** — **NOT production-signed** |
| `tuya-cleaner-armeabi-v7a-release-debugsigned.apk` | Release (split, R8 + shrink) | `armeabi-v7a` | `18,835,043` B (**17.96 MB**) | `9F909AE1638692C62E6E32A243BC2F63EF69FCAB455124B28E539D86832CB242` | **`CN=Android Debug`** — **NOT production-signed** |
| `tuya-cleaner-debug.apk` | Debug (universal) | multi | `182,244,649` B (**173.8 MB**) | `3B5D27063295B7F8370E27111645F451E54BC9065D14FFEB50FBB48F7727CF9D` | Debug (kept local; omitted from upload ZIP for size) |

## Signing Blocker
All 4 env vars (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) are `NOT SET` and `android/key.properties` is absent. Follow `artifacts/production/SIGNING_INSTRUCTIONS.md` before publishing any APK.

## Current audit-branch build

The source and artifact details above are historical. On 2026-12-27, `:app:assembleDebug` succeeded for the current audit branch. The installed API 37 emulator rendered Home after the initial Android system Digital Wellbeing dialog was dismissed. Current APK hash and size are recorded in [FINAL_VERIFICATION_2026-12-27.md](FINAL_VERIFICATION_2026-12-27.md). No production-signed release was built; release packaging correctly fails without production credentials.
