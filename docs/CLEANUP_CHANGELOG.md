> Historical cleanup log: the branch and HEAD below identify the 2026-12-26 documentation cleanup checkpoint, not the current audit branch.

# Cleanup Changelog — Tuya Cleaner

- **Date:** December 26, 2026
- **Branch:** `feat/sd-cleaner-full-parity` (`HEAD ffcee43`; `main` untouched at `81abb51`)
- **Safety Policy:** Zero source files, assets, backups, or Git history deleted.

## Archived Files (`artifacts/archive/previous-documentation/root-reports-20261226/`)
Moved the 5 root-level draft reports after consolidating all verified facts into `docs/`:
- `TUYA_CHANGELOG.md` → `artifacts/archive/previous-documentation/root-reports-20261226/TUYA_CHANGELOG.md`
- `TUYA_FEATURE_MATRIX.md` → `artifacts/archive/previous-documentation/root-reports-20261226/TUYA_FEATURE_MATRIX.md`
- `TUYA_FINAL_IMPLEMENTATION_REPORT.md` → `artifacts/archive/previous-documentation/root-reports-20261226/TUYA_FINAL_IMPLEMENTATION_REPORT.md`
- `TUYA_REMAINING_WORK.md` → `artifacts/archive/previous-documentation/root-reports-20261226/TUYA_REMAINING_WORK.md`
- `TUYA_TEST_RESULTS.md` → `artifacts/archive/previous-documentation/root-reports-20261226/TUYA_TEST_RESULTS.md`

## Reorganized Screenshot Capture
- Moved `screenshots/04-app-cleaner/02-app-cleaner-usage-access-needed.png` → `screenshots/02-storage-analyzer/02-media-breakdown-restricted.png` (visual inspection showed it captured Storage Analyzer's Media Breakdown screen).

## Preserved Intentionally (NOT Deleted)
- `D:\model rea\tuya_local_backup_20261225\` — external backup preserved intact.
- `artifacts/production/` (`apks/`, `rc2/`, `final/`, `SIGNING_INSTRUCTIONS.md`) — preserved to avoid breaking historical traceability and prior checksums.
- `artifacts/audits/`, `artifacts/reports/`, `artifacts/screenshots/` — preserved as historical audit trail.
- All source code (`lib/`, `android/`, `test/`), assets (`assets/`), legal files (`LICENSE`, `TERMS.md`, `PRIVACY_POLICY.md`, `CONTRIBUTING.md`).

## Deleted Files
- **0** project source/report files permanently deleted.
- Only temporary scratch captures containing personal DCIM filenames/app lists (`tmp_squeeze.png`, `tmp_appctl.png`) were deleted from the agent scratch directory immediately after inspection.
