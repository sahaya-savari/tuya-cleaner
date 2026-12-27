# Screenshot Index — Tuya Cleaner (Android 15, OnePlus CPH2569)

## Current local captures — 2026-12-28

Seven fresh screenshots were captured from the debug build on Realme RMX2001 / Android 11 / API 30 after fixing the Settings device-card label collision. The local ZIP is `artifacts/real-device-RMX2001-2026-12-28/Tuya-Real-Device-Screenshots-RMX2001-2026-12-28.zip` and contains Home, Clean, Schedule, Settings, Advanced Access, and light-theme Settings/Home. It is Git-ignored because real-device storage state is visible. The populated Deduplicator capture is not included because it showed personal media. No destructive action was run.

| File in ZIP | Section | What it demonstrates | Limitation |
|---|---|---|---|
| `01-home.png` | Home | Device storage card, scan entry point, tool shortcuts, and main navigation | Real device storage figures are visible; local evidence only |
| `02-clean.png` | Clean | Empty review queue and module navigation | No cleanup action was run |
| `03-schedule.png` | Schedule | Scan-only background schedule state and empty plan view | No scheduled job was enabled |
| `04-settings.png` | Settings | Appearance, auto-scan preference, update entry, Advanced Access, and corrected device card | Dark theme only |
| `05-advanced-access.png` | Advanced Access | Optional Android permissions, Shizuku setup, guided cache helper, and uninstall watcher | Shizuku was not installed on the device |
| `06-settings-light.png` | Settings | Light-theme text, device status, preferences, and controls remain readable | Theme was restored to Dark after capture |
| `07-home-light.png` | Home | Light-theme dashboard, tool cards, and navigation contrast | Theme was restored to Dark after capture |

The historical OnePlus / Android 15 screenshot package below remains evidence for its stated earlier build only.
> **Historical evidence:** This report describes an earlier source/build checkpoint and is not validation of the current audit branch. See [the current audit](audit/PRODUCTION_SECURITY_AUDIT.md) and [release readiness](audit/RELEASE_READINESS.md).


> **Note:** To keep the Git repository lightweight, the 29 PNG files indexed below are archived externally in `D:\model rea\deliverables\TUYA_CLEANER_COMPLETE_REVIEW_PACKAGE.zip` rather than committed to Git.

All **29 genuine screenshots** below were captured live from physical **OnePlus `CPH2569`** (`5a1f8528`, Android 15 / SDK 35, `1080×2412`, `480 dpi`, `font_scale=1.15`). **Zero mockups, zero edits, zero personal photos, zero personal app lists, and zero personal filenames.**

| Folder / File | Section | State / What It Demonstrates | Source | Limitation |
|---|---|---|---|---|
| `01-home/01-home-dashboard.png` | Home | Cold launch (`37.2 GB free`, `65.0 GB used / 102 GB`, `Scan Phone`) | Physical CPH2569 | Pre-scan |
| `01-home/02-home-scan-results-empty.png` | Home | Scrolled empty `Scan Results` above floating bottom nav | Physical CPH2569 | Pre-scan |
| `01-home/03-home-after-onetap-14mb.png` | Home | Post-One-Tap dashboard (`2 item(s) to review · 14 MB`, `Last scan: Just now`) | Physical CPH2569 | Exact dup bytes |
| `02-storage-analyzer/01-storage-analyzer-results.png` | Storage Analyzer | `Internal Storage` (`65.06 / 102.27 GB`, `37.21 GB free`) + collapsed `Exact Duplicate Groups` | Physical CPH2569 | Internal only |
| `02-storage-analyzer/02-media-breakdown-restricted.png` | Storage Analyzer | `Media Breakdown` (`Images 5.07 GB`, `Videos 1.30 GB`, `Audio 17.2 MB`, `Documents`/`APKs`/`Other` **`Restricted`**), `DCIM 6.19 GB` | Physical CPH2569 | All-Files not granted |
| `04-app-cleaner/01-trim-caches-safety-dialog.png` | App Cleaner | `Trim internal app caches?` safety dialog (`99999G` warning, `Cancel` / `Trim Caches`) | Physical CPH2569 | Cancelled safely |
| `06-deduplicator/01-dedup-live-progress-200.png` | Deduplicator | Live exact SHA-256 progress (`Finding files...`, `200 files scanned`, `Cancel`) | Physical CPH2569 | In-progress |
| `06-deduplicator/02-dedup-live-progress-100.png` | Deduplicator | Live exact SHA-256 progress (`Finding files...`, `100 files scanned`, `Cancel`) | Physical CPH2569 | In-progress |
| `06-deduplicator/03-dedup-exact-groups-collapsed.png` | Deduplicator | Live exact scan progress (`Finding files...`, `600 files scanned`, `00:02`) | Physical CPH2569 | In-progress |
| `06-deduplicator/04-dedup-similar-slider.png` | Deduplicator | `Similar (dHash)` mode with new **`Similarity (Balanced · 6)`** slider & `1100 files scanned` | Physical CPH2569 | In-progress |
| `10-scheduler/01-schedule-dashboard.png` | Scheduler | `Auto-Scan OFF · Paused`, December 2026 calendar, empty state | Physical CPH2569 | No rule saved |
| `10-scheduler/02-schedule-add-sheet.png` | Scheduler | `Schedule Cleanup` bottom sheet (`Start hour`, `Targets`, `Save Auto-Clean Rule`) | Physical CPH2569 | Dismissed |
| `11-exclusions-custom-rules/01-protected-paths-exclusions.png` | Exclusions | `/WhatsApp/Databases` & `/Documents` ON toggles + About & Legal | Physical CPH2569 | Defaults |
| `11-exclusions-custom-rules/02-custom-rules-sheet.png` | Custom Rules | `Custom Cleaner Rules` empty state + `+ Add` | Physical CPH2569 | Empty |
| `11-exclusions-custom-rules/03-reports-sheet.png` | Reports | `Cleaning Reports` empty state + 9-tool Quick Tools grid behind scrim | Physical CPH2569 | Empty |
| `12-one-tap-cleaning/01-review-queue-empty.png` | One-Tap / Queue | Empty Review Queue with disabled `Select safe` button | Physical CPH2569 | Pre-scan |
| `12-one-tap-cleaning/02-modules-onetap-controls.png` | One-Tap / Modules | `Access & diagnostics` (`Shizuku: Installed (stopped)`), `One-Tap Sweep`, `Trim Caches`, Quick Tools | Physical CPH2569 | Shizuku stopped |
| `12-one-tap-cleaning/03-onetap-14mb-banner.png` | One-Tap / Modules | Post-One-Tap Modules header (`CPH2569 · 14 MB found`) | Physical CPH2569 | Shizuku stopped |
| `13-settings-permissions/01-modules-core-list.png` | Modules | All 6 core cleaning modules cleanly above floating nav | Physical CPH2569 | Scroll view |
| `13-settings-permissions/02-settings-android15.png` | Settings | Updated **`CPH2569 · Android 15 · Just now`**, `14 MB junk`, green ON / grey OFF toggles | Physical CPH2569 | Live updated build |
| `13-settings-permissions/03-about-collaborate.png` | About | `Tuya Cleaner v1.0.0 · Open Source · GPL-3.0`, GitHub links | Physical CPH2569 | Static |
| `13-settings-permissions/04-terms-conditions.png` | Legal | Full Terms & Conditions (`GPL-3.0`, safety defaults, optional Shizuku) | Physical CPH2569 | Static |
| `13-settings-permissions/05-privacy-policy.png` | Legal | Full Privacy Policy (zero data collection, 100% on-device) | Physical CPH2569 | Static |
| `13-settings-permissions/06-onboarding-welcome.png` | Onboarding | Welcome screen at `font_scale=1.15` | Physical CPH2569 | Replay |
| `13-settings-permissions/07-onboarding-permissions.png` | Onboarding | Permissions (`2/4`, Media & Notifications Granted, zero title truncation) | Physical CPH2569 | Replay |
| `13-settings-permissions/08-onboarding-shizuku-stopped.png` | Onboarding | Shizuku card (`Installed (stopped)`) | Physical CPH2569 | Replay |
| `13-settings-permissions/09-shizuku-info-dialog.png` | Onboarding | Tailored `About Optional Shizuku` dialog | Physical CPH2569 | Replay |
| `13-settings-permissions/10-onboarding-ready-fixed.png` | Onboarding | Updated Ready screen with clean spacing next to `Active` badge | Physical CPH2569 | Live updated build |
| `13-settings-permissions/11-quick-actions-sheet.png` | Quick Actions | Floating `+` bottom sheet (`Scan Phone`, `Auto-Scan Schedule`, `AppControl`) | Physical CPH2569 | Live |

## Sections Intentionally Omitted / Not Captured (Honest Notes)
- **`03-system-cleaner/` & `05-corpse-finder/`:** Not captured during final pass because the device owner switched the foreground app to YouTube — skipped to obey the rule not to interrupt active user apps.
- **`07-media-squeeze/`, `08-swiper/`, `09-app-control/`:** Verified live via `uiautomator` hierarchy & functional checks (`7/7` full `.jpg` extensions, `Keep`→`Undo` restored `7399 B` exact tree, `AppControl (83)` with `0` false archived badges), **intentionally omitted** from this shareable ZIP to protect personal DCIM photos/filenames and installed apps.
