# Security & Data Safety — Tuya Cleaner

## Core Safeguards Verified in Source & Tests

1. **Canonical Path & Boundary Protection (`PathSafety.kt` & `ExclusionRule.matches()`):**
   - Rejects `..` path traversal and symlink escapes.
   - Normalizes drive-letter and POSIX slashes consistently across JVM tests and Android.
   - `/WhatsApp/Databases` and `/Documents` protected by default.
   - All exclusions and custom rules auto-sync to `ScheduledSweepJobService` on every edit or backup import.
2. **Two-Phase Atomic Directory Deletion (`PathSafety.safeDeleteFileOrDir()`):**
   - Pre-scans entire subtree via `containsExcludedOrSymlink()` before deleting a single file.
   - Aborts with **zero partial deletions** if any descendant is excluded or symlinked.
3. **Trash-First & Review-First Policy:**
   - Uses `MediaStore.createTrashRequest()` where supported (`Swiper`, `Deduplicator`).
   - `REVIEW` items (APKs, leftovers, duplicates) are never pre-selected by `Select safe`.
   - Confirmation dialogs required before deleting files, trimming caches (`99999G` warning), or replacing originals in Media Squeeze.
4. **Keep-at-Least-One Duplicate Invariant (`Deduplicator`):**
   - Hard UI & model guard prevents selecting every copy in an exact duplicate group (`parity_features_test.dart`).
   - Pre-delete metadata check guards against files changed since scanning.
5. **Safe Compression & Atomic Replacement (`Media Squeeze`):**
   - `Replace original` defaults **OFF**.
   - `uniqueOutputFile()` prevents overwriting existing media.
   - `moveOrCopyVerified()` checks destination exists and `length() > 0L` before deleting source.
   - 180s video transcode timeout calls `transformer.cancel()`.
6. **URL, Repo & Intent Validation (`StorageBridge.kt`):**
   - `openUrl` restricted to `http://` / `https://` (`PathSafety.isSafeExternalUrl`).
   - `getLatestRelease` validates `PathSafety.isSafeUpdateRepo(repo)`.
   - `openAppSettings` validates `PathSafety.isLikelyPackageName(pkg)`.
7. **Secrets & Signing Hygiene:**
   - Zero API keys, passwords, or private signing keys committed.
   - `.gitignore` excludes `*.jks`, `*.keystore`, `*.p12`, `/android/key.properties`.
   - Zero secrets printed in Gradle logs or test outputs.
