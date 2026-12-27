# Tuya Cleaner — Release Preparation Report (Target v1.0.1 — Tag Conflict Disclosed)
> **Historical report:** The release list, GitHub secret status, APK hashes, and device results below describe an earlier checkpoint and were not re-verified against this audit branch. For current local blockers, see [docs/audit/RELEASE_READINESS.md](docs/audit/RELEASE_READINESS.md).


- **Date:** December 26, 2026
- **Branch:** `feat/sd-cleaner-full-parity` (pushed to `origin`; **`main` untouched at `81abb51e2a064287356ccee03c72da4b1c26d032`**)
- **Previous HEAD:** `ffcee4351e0fca3df80d7b42f0253f1584209cd5`
- **Target Requested Release:** `v1.0.1`
- **GitHub Release Status:** **NOT PUBLISHED / STOPPED ON VERSION CONFLICT** (see Section 2)

---

## 1. Final Version & Configuration
- **Application ID:** `com.siftix.siftix`
- **`pubspec.yaml`:** `version: 1.0.0+1` (intentionally NOT downgraded/bumped to `1.0.1` because `v1.0.1`–`v1.0.4` already exist on GitHub!)
- **SDK Configuration:** `minSdk 28`, `targetSdk 36`, `compileSdk 36`

## 2. CRITICAL Release Conflict Discovered (Why v1.0.1 Was NOT Overwritten)
Inspection of Git tags & GitHub Releases revealed **four already-published releases**:
- `v1.0.1` — `https://github.com/sahaya-savari/tuya-cleaner/releases/tag/v1.0.1` (`2026-12-25T00:12:15Z`, `72dc519`)
- `v1.0.2` — `2026-12-25T00:21:10Z` (`bb1a947`)
- `v1.0.3` — `2026-12-25T02:46:44Z` (`6e43568`)
- `v1.0.4` — **Latest** (`2026-12-25T02:56:10Z`, `81abb51`)

Moreover, `.github/workflows/build-android.yml` publishes **`v1.0.${{ github.run_number }}`** automatically on push to `main` using the **4 permanent GitHub Actions signing secrets** (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` — verified present in repo secrets). Merging PR #2 into `main` without resolving the tag/version numbering first would automatically publish a **different** version number (not `v1.0.1`), and overwriting published tag `v1.0.1` would violate release history integrity.

## 3. Local Verification Build Outputs & SHA-256 (Debug-Signed Locally)
*(Local machine does not hold the private keystore; permanent signing lives in GitHub Actions secrets.)*

| Artifact | Exact Size | SHA-256 | Local Cert |
|---|---|---|---|
| `app-arm64-v8a-release.apk` | `21,198,627` B (**20.22 MB**) | `EC3EAE90DC3B9DA120421D606C95E5E70CEE96894DFE05BB5704FE8BD512685C` | `CN=Android Debug` (not published) |
| `app-armeabi-v7a-release.apk` | `18,835,043` B (**17.96 MB**) | `1C93B401AF53FA399D7220FA71F94CA17A97D281825FF62436785D1E48C93B8A` | `CN=Android Debug` (not published) |
| `app-release.aab` | `37,689,942` B (**35.94 MB**) | `4849177C4BC97E559AF9BAD0EA44E095B9806E586C4BEB1DC641108F52DBFB4E` | `CN=Android Debug` (not published) |

## 4. Tests & Build Results
- **`flutter analyze --no-fatal-infos`:** **0 errors, 0 warnings** (`24` `material.dart` deprecation infos, `5.1s`)
- **`flutter test --no-pub`:** **23 / 23 passed** (`4s`)
- **Kotlin JVM `PathSafetyTest`:** **`BUILD SUCCESSFUL`**, **20 / 20 passed** (`0` failures, `0` errors, `0` skipped, `0.875s`)
- **Android XML validation (incl. `src/play/AndroidManifest.xml`):** **12 / 12 valid, 0 errors**
- **Split Release APKs (`REL_EXIT=0`):** **PASS**
- **Google Play AAB (`AAB_EXIT=0`, incl. `lintVitalRelease`):** **PASS**

## 5. Device Tests Actually Performed
- Earlier same-day physical **OnePlus `CPH2569` (Android 15, SDK 35, `font_scale=1.15`)**: `adb install -r` `Success`, cold launch `939 ms`, warm resume `651 ms`, cold restart `843 ms`, `Android 15` subtitle, `Similarity (Balanced · 6)` slider, `7/7` Media Squeeze extensions, `9/9` Large Files extensions, `14.1 MB` One-Tap banner, `AppControl (83)` with `0` false archived badges, `Swiper` `Keep`→`Undo`, `Trim Caches` safety dialog, warm shortcut `appcontrol`, `0` app crashes.
- Final iterative `PathSafety` build (`EC3EAE90…685C`): **NOT launched** onto `CPH2569` because the owner was actively using YouTube.

## 6. Security & Reliability Fixes Completed
- **`PathSafety.kt`:** Rewrote directory validation and deletion to use **bounded iterative post-order traversal** (`ArrayDeque`, `maxDepth=64`, `maxEntries=25_000`) eliminating stack overflow risks; added **`DeleteOutcome`** structured reporting with **exact `freedBytes`** (counting only files actually deleted); added **immediate per-item pre-delete revalidation** (explicitly noting Java `File.delete()` is not OS-level atomic across trees); stopped immediately on runtime safety or delete failure; added mandatory `DEFAULT_PROTECTED_EXCLUSIONS` (`WhatsApp/Databases`, `Documents`), `mergeDefaultExclusions()`, `isAndroidDataCacheDir()`, `extractAndroidPkgName()`, and `safeDeleteChildrenDetailed()`.
- **`TuyaShizukuService.kt`:** Eliminated raw `file.deleteRecursively()` and weaker duplicate helpers; reuses `PathSafety.kt` across all scan/delete entry points.
- **`StorageBridge.kt`:** Enforced `mergeDefaultExclusions()`, explicitly blocked symlinks before `shizukuQueue` handoff, removed dead private `safeDeleteFileOrDir()` wrapper, and wired `PathSafety.safeDeleteDetailed()`.
- **`PathSafetyTest.kt`:** Expanded to **20/20** tests covering default protections, spoofed cache paths, prefix collisions, symlink descendants, missing targets, and deep-directory bounds (`depth=70 > 64` aborts cleanly; `depth=25` deletes cleanly with exact bytes).
- **App/UI Fixes Preserved:** One-Tap `dupBytes` fix, Media Squeeze `maxChars: 17` + batch `Cancel`, Deduplicator `Similarity (2–12)` slider, `Schedule` delete button + auto scheduler sync, Settings real OS release, Onboarding spacing fix, `addDeviceProfile()` zero fake items, `android/app/src/play/AndroidManifest.xml` stripping `CacheClearAccessibilityService`.

## 7. Artifacts Removed from Repository
Removed obsolete **untracked** local generated clutter (~482 MB): `artifacts/`, `build-output/`, `screenshots/`, `test-results/`, `PROJECT_FILE_INVENTORY.md`, `CLEANUP_CHANGELOG.md`, `PACKAGE_VERIFICATION.md`, `FINAL_PROJECT_REPORT.md`. Added `*.aab` and `/build-output/` to `.gitignore`.

## 8. Preserved Backups (Outside Repository)
- `D:\model rea\tuya_local_backup_20261225\` — **INTACT**
- `D:\model rea\tuya_backup_before_fix_20261226\` — **INTACT**
- `D:\model rea\tuya_prerelease_backup_20261226\` — **INTACT**
- `D:\model rea\deliverables\TUYA_CLEANER_COMPLETE_REVIEW_PACKAGE.zip` — **INTACT**

## 9. Remaining Known Issues & Exact Next Action for Release
1. **Version/Tag Conflict:** Choose whether to merge PR #2 into `main` so GitHub Actions builds and **permanently signs** the next release (`v1.0.<run_number>`, greater than `v1.0.4` — or update `build-android.yml` to use `v1.0.5` / `v1.1.0` first). Do **not** overwrite `v1.0.1`.
2. **Untested hardware items:** Authorized Shizuku live test, live synthetic Review Queue / Media Squeeze runs, clean `armeabi-v7a` install, physical Android 16 run, 24h `ScheduledSweepJobService` trigger, and reboot persistence.
3. **Non-blocking debt:** 24 `material.dart` deprecation infos, pre-existing `dart format` diffs, AGP 9 legacy DSL warnings, root-only exclusions by design.
