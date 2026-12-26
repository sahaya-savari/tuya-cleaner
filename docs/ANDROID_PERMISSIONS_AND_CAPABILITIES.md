# Android Permissions & Capabilities — Tuya Cleaner

| Permission / Access | Declared In Manifest | Required? | Purpose | Android Version Notes |
|---|---|---|---|---|
| `INTERNET` | Yes | Optional runtime use | GitHub Releases update check only (`PathSafety.isSafeUpdateRepo`) | No analytics/telemetry/cloud uploads |
| `POST_NOTIFICATIONS` | Yes | Optional (Android 13+) | Alerts for scheduled scans & uninstall watcher | `granted=true` verified on `CPH2569` |
| `READ_MEDIA_IMAGES` / `VIDEO` / `AUDIO` | Yes | Core for media tools | Deduplicator, Swiper, Large Files, Media Squeeze, Breakdown | `granted=true` verified on `CPH2569` |
| `READ_MEDIA_VISUAL_USER_SELECTED` | Yes | Android 14+ partial access | Respects partial photo/video selection | `granted=true` verified on `CPH2569` |
| `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` | Yes (`maxSdkVersion` 32 / 29) | Legacy only | Android 9–12 compatibility | Ignored on Android 13+ |
| `MANAGE_EXTERNAL_STORAGE` | Yes (optional) | Optional (FOSS/non-Play) | Non-media deep temp/APK/empty-dir scans & Documents/APK breakdown | `default` (not granted) on `CPH2569` → UI shows **`Restricted`** honestly |
| `PACKAGE_USAGE_STATS` | Yes (optional) | Optional | Per-app cache/data sizes via `StorageStatsManager` | `default` (not granted) on `CPH2569` → falls back to APK size |
| `QUERY_ALL_PACKAGES` | Yes | Core | `AppControl` inventory & `CorpseFinder` installed matching | Paired with `UserManager`/`LauncherApps` profile check |
| `REQUEST_DELETE_PACKAGES` | Yes | Core | System uninstall dialog from `AppControl` | Never silently uninstalls |
| `RECEIVE_BOOT_COMPLETED` | Yes | Core | Persist `JobScheduler` scheduled scans across reboots | `ScheduledSweepJobService` |
| `moe.shizuku.manager.permission.API_V23` | Yes | Optional | Shell-level IPC for `Android/data`, `obb`, `am force-stop`, `pm trim-caches` | **No root.** Detected as `Installed (stopped)` on `CPH2569` |

## Capability Tiers (Unrooted Devices)
- **Standard APIs:** `StatFs`, `MediaStore`, `createTrashRequest()`, `PackageManager`, `JobScheduler`, `FileProvider`.
- **Optional SAF:** `ACTION_OPEN_DOCUMENT_TREE` + `DocumentsContract` cursors; backup/restore JSON export/import.
- **Optional Shizuku (shell identity):** `Android/data`, `Android/obb`, `am force-stop`, optional `pm trim-caches 99999G`.
- **Root-only (Out of Scope / `Not applicable`):** `/data/data/<pkg>/`, `/data/anr`, `/data/tombstones`, `/data/system/*`, `/cache`, `/data/dalvik-cache`.
