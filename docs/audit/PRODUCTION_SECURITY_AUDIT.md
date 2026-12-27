# Production Security and Reliability Audit

> The 2026-12-26 findings below are the original audit record. Follow-up verification for source version `1.0.5+2005` is in [FINAL_VERIFICATION_2026-12-27.md](../FINAL_VERIFICATION_2026-12-27.md): API 28/37 emulator launches, a byte-matched OnePlus CPH2569 / API 35 install, clean lint, and dependency/secret scans. Production signing and deeper hardware journeys remain open.

**Status:** CONDITIONAL — release blockers remain  
**Audit date:** 2026-12-26  
**Repository:** `sahaya-savari/tuya-cleaner`  
**Requested baseline:** `b189b0e` (present in local history)  
**Inspected starting HEAD:** `d595d5d2a27d589a4db1498ef9f24ac82585d5e8`  
**Working branch:** `codex/production-audit-fixes-2026-12-26`  
**App identity at original audit:** `com.siftix.siftix`, package `siftix`, source version `1.0.0+1`

**Follow-up source version:** `1.0.5+2005`

## Scope and evidence

The local checkout was clean before edits. The requested baseline is an ancestor of the checkout; the current source already contains two later commits with storage, UI, and CI fixes, so the audit retained that code and created a separate local branch from current HEAD. At the 2026-12-26 audit cutoff, no push, merge, release, tag, or signing-secret change had been performed.

The public remote has `main` at `81abb51e2a064287356ccee03c72da4b1c26d032`, `feat/sd-cleaner-full-parity` at the inspected source HEAD, and an `audit/phase-0-safety-baseline` branch based on the older `main` history. That audit branch’s single relative-path guard does not apply directly to the current `StorageBridge` implementation. Remote tags `v1.0.1` through `v1.0.4` exist. GitHub’s public Releases page currently lists no releases, so the older report’s release-asset claims were treated as historical and left unchanged.

Reviewed Flutter screens, models, controller, native bridge, Kotlin storage and Shizuku services, AIDL, manifests, Gradle configuration, unit/widget tests, CI workflow, legal copy, project docs, and the supplied screenshot index. All 35 supplied Android 15 screenshots were inspected locally. Screenshots 17, 18, 19, and 22 contain personal media or names; they remain outside tracked artifacts and are not reproduced here. The screenshot set identifies commit `b189b0e`, while source starts at `d595d5d`; screenshots are therefore visual evidence for that older build only.

## Verified changes in this audit branch

| ID | Severity | Confidence | Finding and evidence | Fix and verification | Remaining risk |
|---|---|---:|---|---|---|
| TUYA-DEL-001 | P1 | High | `PathSafety.deleteCollectedVerified`: a node disappearing after preflight was added to `skippedMissing`, but the final `allSucceeded` value ignored that list. A partially completed deletion could therefore be reported as complete. | `allSucceeded` now requires no missing nodes. Added a deterministic concurrent-disappearance regression test. Gradle result is in `TEST_MATRIX.md`. | Filesystem operations cannot be atomic against another process changing objects between validation and deletion. |
| TUYA-DEL-002 | P1 | High | `DeduplicatorScreen._removeSelected`: permanent-delete confirmation showed a count and generic warning, not the concrete targets or kept copies. | Confirmation now lists every selected and remaining path with name, file extension, size, and modification time where available. A local action guard blocks a second submission. | Needs an on-device visual check with a large group and accessibility text scaling. |
| TUYA-DEL-003 | P1 | High | `CleanerScreen` and `ModulesPanel`: queue and deep-clean confirmations summarized actions but truncated the selected path list. | Queue confirmation now scrolls through every selected item, path, category, date label, and byte size; deep-clean and SAF dialogs show all target paths. | Very large selections can make review lengthy; no items are omitted from the scrollable confirmation. |
| TUYA-SQZ-001 | P1 | High | `StorageBridge.squeezeImage`: full-resolution decode could allocate a large bitmap before memory suitability was known. | Added conservative heap preflight in `SqueezeMemoryPolicy`; unsafe full-resolution requests return a clear failure and leave the source intact. Encoded output is decoded in bounds before it is accepted. Added 12 MP, 48 MP, and large downscale estimate tests. | Device-specific encoder/decoder memory and HEIC behavior still require synthetic fixture testing on Android hardware. |
| TUYA-REL-001 | P1 | High | `android/app/build.gradle.kts`: missing release credentials selected the debug signing config, allowing a release-named APK to be mistaken for a production-signed build. | Release signing now has no debug fallback and package tasks fail closed without all production credentials. A no-credential release build check remains to be recorded. | Production certificate fingerprint and upgrade continuity are unavailable in this workspace. |
| TUYA-UX-001 | P2 | High | Supplied screenshot 10b showed the restricted-storage guidance clipped. | The current source uses the shorter “Grant All-Files Access in Settings” label. | Screenshot is from `b189b0e`; a post-change Android capture is not yet available. |
| TUYA-SCH-001 | P2 | High | The calendar stores in-app cleanup plans; it does not execute their selected categories or send per-plan reminders. | UI labels now call these saved plans. The separate Android JobScheduler remains explicitly described as scan-and-notify only. | Device timing, reboot persistence, and notification delivery remain unverified. |

## Existing controls confirmed in source

- Native deletion uses canonical paths, allowed-root boundary checks, symlink rejection, mandatory exclusions, bounded iterative traversal, and a per-node recheck in `PathSafety`.
- Media deletion uses Android `MediaStore.createTrashRequest` on supported Android versions. Queue code does not fall back to permanent deletion when a Trash request is cancelled or unavailable.
- Exact duplicate automatic selection keeps one copy; similar-photo groups require manual selection. Native deletion can compare scanned size and modification time before acting.
- Media Squeeze defaults to saving a new copy, uses collision-safe output names, checks savings, copies supported EXIF tags, and moves an original to Android Trash only after an explicit setting confirmation.
- Shizuku remains optional. The scheduled `JobService` scans and notifies; it does not delete.
- Update fetch is HTTPS to GitHub Releases and uses semantic version comparison in Dart.

## Release blockers at the original audit cutoff

1. No production signing material was available for certificate fingerprint verification, signed release build, or upgrade-install test.
2. No current-source Android device run was performed. The provided device screenshots predate the checked-out source.
3. Android 11–16, Shizuku-on/off, low-memory, storage-provider failure, and synthetic media fixture coverage remains incomplete.
4. The current full-repository Dart format check reports 24 files needing formatting; this audit did not reformat unrelated files.
5. Dependency vulnerability and secret scans, lint, and CI workflow execution were not run in this local audit.

See [ISSUE_TRACKER.md](ISSUE_TRACKER.md), [TEST_MATRIX.md](TEST_MATRIX.md), and [RELEASE_READINESS.md](RELEASE_READINESS.md) for exact next checks.

## 2026-12-27 follow-up status

- Android lint now passes with no issues; Flutter analyzer reports no issues; 35 Flutter and 27 Kotlin tests pass.
- OSV scans found zero findings across 56 Pub packages and 109 Maven runtime artifacts. Guava was updated to `33.8.0-android` after an advisory was identified in the earlier dependency graph.
- `detect-secrets` identified three false positives in Flutter revision metadata and Xcode scheme identifiers; no actual secret was found.
- Current version `1.0.5+2005` launched on API 28 and API 37 emulators and on OnePlus CPH2569 / Android 15 / API 35. The phone check covered the tour and navigation only, and its installed APK matched the local debug APK byte for byte.
- Production signing, upgrade continuity, destructive cleanup, codec fixtures, Shizuku, reboot, timed notifications, and widget device journeys remain open.

## 2026-12-28 follow-up

- The Android Lint task passed after correcting the ignored machine-local `android/local.properties`. It reported seven non-blocking warnings: `/sdcard` compatibility alias checks, `TargetApi` annotation guidance, obsolete SDK guards, and two optional KTX suggestions.
- The dependency set did not change in this pass. The previous OSV scan remains the latest available dependency scan (zero advisories across 56 Pub packages and 109 Maven runtime artifacts); no OSV or secret-scanner executable is installed in this session to refresh those scans. No credentials or new network endpoints were added.
- The Android release build was deliberately blocked by the missing original signing identity. No debug fallback or new key was used.
