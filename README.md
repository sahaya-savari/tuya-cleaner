# Tuya

Modern, open-source, **no-root** Android storage cleaner built with **Flutter** and **Kotlin**.
Includes **100% free equivalents** of every major cleaner capability — with optional **Shizuku** support for `Android/data` & `Android/obb` on Android 13–16.

## Features
- **One-Tap Sweep** — Unified scan across SystemCleaner, CorpseFinder, and AppCleaner.
- **SystemCleaner + Custom Rules** — Temp/log files, ad caches, OS clutter (`.DS_Store`, `Thumbs.db`, `.Trash-*`, `LOST.DIR`), `.thumbnails`, `.trashed-`, empty directories (with standard-folder allowlist), superfluous APKs (`versionCode` comparison), and user-defined custom extension/keyword/age rules.
- **AppCleaner** — Per-app cache/data sizes via `StorageStatsManager`, silent system-wide internal cache trimming (`pm trim-caches 99999G`) via **Shizuku**, plus `Android/data/<pkg>/cache` scanning & safe clearing (no root).
- **CorpseFinder** — Strict package-name matching across `Android/media`, plus `Android/data` & `Android/obb` via **Shizuku** on Android 13–16.
- **Deduplicator** — 3-stage exact SHA-256 duplicate detection (size → 64 KB head/tail → full SHA-256) with a hard **keep-at-least-1** safety invariant, plus perceptual `dHash` similar-photo detection (manual review).
- **Storage Analyzer** — Live `StatFs` volumes, full `MediaStore` breakdown (Images, Videos, Audio, Documents, APKs, Other), and folder size drill-down.
- **AppControl** — Installed/system app inventory, Android 15+ archived badge, APK export via SAF/`FileProvider`, uninstall intents, and Shizuku force-stop (fallback to App Info).
- **Swiper** — Unlimited persistent swipe-to-trash media triage sessions using reversible `MediaStore.createTrashRequest()` (30-day recovery) with Undo.
- **Media Squeeze** — JPEG/WebP/**HEIC (`HeifWriter`)** image compression with `ExifInterface` metadata preservation, SHA-256 history, atomic replace, AND **video transcoding (`Media3 Transformer`)**.
- **Uninstall Watcher** — Optional `PACKAGE_FULLY_REMOVED` receiver notifying you when an app leaves files behind.
- **Home Screen Widget & Dynamic App Shortcuts** — Live free-space widget + One-Tap Sweep, Swiper, and AppControl launcher shortcuts.
- **Optional Accessibility Cache Helper** — Strictly opt-in helper that taps *Clear cache* inside App Info → Storage (never touches Clear storage/data).
- **Space History Tracker** — Persists local free-space snapshots over time.
- **App Media Cache Rules** — Clean-room `Android/media` rules for WhatsApp/Telegram sent & status caches (never touches chat databases or backups).
- **Scheduler** — Persisted background scan notifier via Android `JobScheduler` (never silently deletes user data).
- **Protected Paths (Exclusions)** — Canonicalized path/segment safety checks enforced before every scan and deletion, plus symlink & traversal guards.
- **Reports & Backup/Restore** — Local cleaning history and free JSON export/import of exclusions, custom rules, schedules, and swiper sessions via SAF.

## Optional Shizuku Setup (No Root Required)
Shizuku does **not** root your phone or void your warranty.
1. Install official **Shizuku** from [Google Play](https://play.google.com/store/apps/details?id=moe.shizuku.privileged.api) or [GitHub](https://github.com/RikkaApps/Shizuku).
2. Pair and start it via **Wireless Debugging** in Developer Options.
3. Open Tuya → **Clean → Modules (6)** → tap **Grant Shizuku**.

## Build & Releases
Every push to `main` runs `.github/workflows/build-android.yml` to run `flutter test` and publish a signed Android release APK under **GitHub Releases**.
