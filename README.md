# Tuya

Modern, lightweight multi-device storage & SD cleaner built with **Flutter** (Android & iOS).

## Optimizations Applied
- Zero heavy blur (`BackdropFilter` removed from navigation bar)
- Zero unnecessary animations (`AnimatedSwitcher`, `AnimatedCrossFade`, `TweenAnimationBuilder`, and `AnimatedContainer` replaced with crisp instant widgets)
- `IndexedStack` preserves tab scroll position and filters with minimal rebuilds
- `RepaintBoundary` isolates custom chart rendering
- Persistent **Protected Paths (Exclusions)** automatically guard matched folders from scanning/cleaning

## SD-Cleaner Architecture Ready for Native Implementation
All UI screens talk to [`StorageScannerRepository`](lib/data/storage_repository.dart). Replace `SimulatedStorageRepository` with platform channels/plugins for:
1. **Leftovers / CorpseFinder** — Orphaned `Android/data` & `OBB` folder scanning (Android Storage Access Framework / Shizuku or root where supported)
2. **SystemCleaner** — Temp files, crash logs, `.thumbnails`, old APK archives
3. **AppCleaner** — Reclaimable cache inspection via `UsageStatsManager` / `StorageStatsManager`
4. **Deduplicator** — Exact hash-based photo & file duplicate grouping
5. **Storage Analyzer** — Folder tree size breakdown
6. **Scheduler** — Automated background sweeps (`WorkManager` on Android, `BGTaskScheduler` on iOS)
7. **Exclusions (Built-in)** — Persistent path whitelist in `Devices > Protected Paths`

## Releases
Every push to `main` runs `.github/workflows/build-android.yml` to test and publish a signed/release Android APK under **GitHub Releases**.
