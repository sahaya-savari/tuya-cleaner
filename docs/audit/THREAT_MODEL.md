# Threat Model

**Scope:** Android storage scans and cleanup, Flutter/native IPC, MediaStore Trash, SAF, optional Shizuku, background scan notification, and release/update handling.

## Assets

- User photos, videos, audio, documents, chat backups, and downloads.
- File paths and metadata (names, sizes, timestamps, EXIF/GPS fields).
- App preferences, exclusion rules, scan records, and cleanup history.
- App signing identity and users’ ability to install future updates.

## Boundaries and actors

| Boundary | Data crossing it | Main risk |
|---|---|---|
| Flutter UI → Android `MethodChannel` | Paths, exclusions, expected size/time, operations | Forged/stale paths or repeated destructive calls |
| Android app → MediaStore | URI lists and Trash confirmation | Permission denial, partial/unmatched rows, stale file identity |
| Android app → SAF provider | User-granted tree URI and document IDs | Provider behavior, revoked grants, permanent deletion |
| App → Shizuku AIDL service | Android/data paths, exclusions, installed package set | Authorization/lifecycle races and broader deletion capability |
| JobScheduler → scan service | Saved rules and local scan results | Delayed/retried job, stale configuration, notification permission |
| App → GitHub Releases | Repository URL and release metadata | Network failure, stale version data, release identity mismatch |

## Threats and controls

| Threat | Current controls | Residual risk / next evidence |
|---|---|---|
| Path traversal or prefix confusion | Canonicalized paths, rejected `..`, boundary-aware allowed-root checks, exclusion matching | Validate provider/canonical path changes on Android; Java File check/delete is not atomic |
| Symlink escape | Symlink detection during preflight and before each delete; whole-tree preflight aborts | Filesystem races remain; add symlink replacement tests on supported Android storage |
| Deleting a protected document or chat backup | Native mandatory `Documents` and `WhatsApp/Databases` exclusions merged even for empty caller input | Verify every deletion entry point and nested/alias paths on device |
| Deleting all duplicate copies | Dart exact-group selector keeps one copy; native file metadata revalidation | UI confirmation and concurrent group changes need rendered/device tests |
| Trash cancellation followed by permanent fallback | Queue code treats cancelled/failed Trash as skipped and does not permanently delete media | Exercise Android confirmation cancellation and mixed supported/unsupported batches |
| Stale file changed after scan | Expected size/mtime check before delete | Identity is not cryptographic; same-size/same-time replacement can evade metadata check |
| Large image exhausts memory | Preflight peak estimate, conservative heap reserve, OOM catch, source untouched | Vendor codecs/HEIF writer can allocate beyond estimate; run 12 MP/48 MP fixtures on low-memory device |
| SAF data loss | User picks a tree, selected URIs are previewed, explicit permanent-delete confirmation | SAF has no Android MediaStore Trash flow; provider can revoke/change item after preview |
| Shizuku overreach | Optional authorization, allow-root and installed-package checks, protected exclusions, bounded `PathSafety` delete | Verify AIDL version/lifecycle, stopped/restarted service, stale binder, and actual Android/data behavior |
| Silent background deletion | Job service only scans and posts a notification; no delete call in job path | Verify actual execution timing, notification permission, process death, reboot |
| Debug-signed release artifact | Release package no longer falls back to debug signing | No original production key/fingerprint in workspace; release continuity remains unverified |
| Private screenshot disclosure | Screenshot archive is local and tracked artifacts are ignored; private images are excluded from these reports | Recheck before any PR, issue, or release attachment |

## Privacy observations

The inspected manifest declares network access for update metadata and notification-related permissions. The app’s stated on-device processing and privacy claims are source-level claims; this audit did not run traffic capture or a dependency-wide network audit. EXIF copying may retain GPS metadata in compressed copies where supported. User-facing copy must continue to state that metadata behavior varies and replacement is disabled for HEIC.
