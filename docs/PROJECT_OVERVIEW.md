# Project Overview — Tuya Cleaner

- **App Name:** Tuya (display label) / Tuya Cleaner
- **Android Package ID:** `com.siftix.siftix`
- **Version:** `1.0.0` (`versionCode` `2001` arm64-v8a / `1001` armeabi-v7a)
- **Repository:** `https://github.com/sahaya-savari/tuya-cleaner`
- **Working Branch:** `feat/sd-cleaner-full-parity` (`HEAD ffcee43`; `main` untouched at `81abb51`)
- **License:** Open-source **GPL-3.0** (`LICENSE`, `TERMS.md`, `PRIVACY_POLICY.md`, `CONTRIBUTING.md`)
- **Core Goal:** Provide a calm, privacy-first, ad-free, open-source Android storage cleaner inspired by SD Maid SE workflows — **without requiring root access** and with **Shizuku strictly optional**.

## Tech Stack
- **Frontend:** Flutter `3.50.4` / Dart `3.14.4` (25 Dart source files under `lib/`), Space Grotesk & Plus Jakarta Sans fonts bundled offline (`assets/fonts/`).
- **Native Android:** Kotlin (10 source files under `android/app/src/main/kotlin/com/siftix/siftix/`), `minSdk 28`, `targetSdk 36`, `compileSdk 36`.
- **IPC Bridge:** `MethodChannel("com.tuya.cleaner/storage")` + `EventChannel("com.tuya.cleaner/dedup_progress")`.
- **Optional Elevated IPC:** Shizuku (`rikka.shizuku`, AIDL `ITuyaShizukuService`) — strictly opt-in, no root.
- **Persistence:** `SharedPreferences` (schedules, exclusions, custom rules, reports, Swiper sessions, space snapshots, onboarding flag) + SAF JSON backup/restore.

## Design & Safety Pillars
1. **Zero fake data on Android** — `StatFs`, `MediaStore`, `PackageManager`, `Build.MODEL`, and `Build.VERSION.RELEASE`.
2. **Trash-first & Review-first** — `MediaStore.createTrashRequest()` where supported; `REVIEW` items never pre-selected.
3. **Protected Paths** — `/WhatsApp/Databases` and `/Documents` protected by default across scanners and deletion.
4. **Local-first privacy** — zero ads, zero trackers, zero cloud uploads (`INTERNET` used only for optional GitHub Release update check).
