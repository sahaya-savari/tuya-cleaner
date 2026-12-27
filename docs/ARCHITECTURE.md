# Architecture — Tuya Cleaner

## Layer Diagram

```text
Flutter UI (lib/screens/, lib/widgets/)
   │  Home, Cleaner/Queue, Modules, Deduplicator, Large Files,
   │  Media Squeeze, Swiper, AppControl, Schedule, Settings, Onboarding, Legal
   ▼
State & Orchestration (lib/state/cleaner_controller.dart)
   │  ChangeNotifier, SharedPreferences persistence, auto scheduler sync,
   │  ExclusionRule matching, RealDeviceRepository (non-Android uses SimulatedStorageRepository)
   ▼
Platform Bridge (lib/services/native_storage_bridge.dart)
   │  MethodChannel('com.tuya.cleaner/storage')
   │  EventChannel('com.tuya.cleaner/dedup_progress')
   ▼
Native Android Kotlin (android/app/src/main/kotlin/com/siftix/siftix/)
   ├── MainActivity.kt              (warm/cold shortcut routing via onNewIntent)
   ├── StorageBridge.kt             (all storage, scan, delete, squeeze, app & SAF methods)
   ├── PathSafety.kt                (pure-Kotlin canonical, symlink, traversal & atomic delete guards)
   ├── ShizukuOps.kt / TuyaShizukuService.kt (optional shell-level IPC for Android/data & obb)
   ├── PrivilegedOps.kt             (UsageStats & special-access helpers)
   ├── ScheduledSweepJobService.kt  (persisted JobScheduler background scan notifier)
   ├── CacheClearAccessibilityService.kt (optional opt-in cache helper, depth <= 14)
   ├── TuyaHomeWidgetProvider.kt    (home-screen storage widget)
   └── UninstallWatcherReceiver.kt  (opt-in uninstall leftover alert)
```

## Key Source Modules
- **Dart Models:** `lib/models/storage_models.dart`, `lib/models/cleaner_modules.dart`
- **Repository Abstraction:** `lib/data/storage_repository.dart` (`RealDeviceRepository` on Android; `SimulatedStorageRepository` only for tests/non-Android preview)
- **Theme & Motion:** `lib/theme/siftix_theme.dart`, `lib/widgets/tuya_motion.dart`
- **Core Bridge:** `lib/services/native_storage_bridge.dart` ↔ `StorageBridge.kt` (40+ handled method names)
- **Tests:** `test/` (4 Dart files, 23 tests) + `android/app/src/test/kotlin/com/siftix/siftix/PathSafetyTest.kt` (11 JVM tests)

## Concurrency & Lifecycle Safety
- `StorageBridge.dispose()` calls graceful `executor.shutdown()` (not `shutdownNow()`) with `isShutdown` guards in `runAsync()`, `squeezeVideo()`, and `trashMediaByPaths()`.
- `Deduplicator` streams live progress over `EventChannel` with cancellation checked across file discovery and SHA-256 hashing.
- `Media Squeeze` video transcoding enforces a 180s timeout with `transformer.cancel()`.
- `MainActivity.onNewIntent()` dispatches dynamic shortcuts (`appcontrol`, `swiper`, `onetap`) on warm start as well as cold start.
- Deduplicator and Media Squeeze share `lib/widgets/file_preview_sheet.dart`; the MethodChannel supplies video poster frames and launches MediaStore-backed Open with Android intents.
- Path exclusions carry optional tool scopes; old settings and backups with no scope field retain global behavior. Native scanners receive the matching module list, and scheduled sweeps use the System Cleaner scope.
