# UI/UX Review — Tuya Cleaner

- **Design System:** Warm off-white background (`#F4F3EF`), crisp white cards, black primary text, orange primary CTAs (`#FF6B00` accent), green safe/active indicators, bundled offline **Space Grotesk** & **Plus Jakarta Sans**, rounded monochrome icons.
- **Device Reviewed Live:** OnePlus `CPH2569` (Android 15, `1080×2412`, `480 dpi`, **`font_scale=1.15`**).

## Live Verified UI/UX Wins
- **Onboarding & Permissions (`font_scale=1.15`):** Zero truncation on `Media Access`, `Notifications`, `Usage Access`, `All-Files Access`, and `Shizuku: Installed (stopped)`.
- **Onboarding Ready Spacing Fix:** Added `SizedBox(width: 12)` inside `_StatusLine` so `Protected Paths (WhatsApp & Documents)` wraps cleanly with crisp gap next to `Active` (`screenshots/13-settings-permissions/10-onboarding-ready-fixed.png`).
- **Home Dashboard & Storage Analyzer:** Real `StatFs` storage values, clear `Scan Phone` CTA, honest `Restricted` labels for `Documents`/`APKs`/`Other` when `MANAGE_EXTERNAL_STORAGE` is not granted (`screenshots/02-storage-analyzer/02-media-breakdown-restricted.png`).
- **Media Squeeze Extensions:** Lowered `middleEllipsisFilename` from `maxChars: 24` → `17` so **`7/7`** visible rows preserve full `.jpg` extensions at `font_scale=1.15` (matching `Large Files` `9/9`).
- **One-Tap Sweep Banner:** Fixed total bytes calculation so `One-Tap synced 14.1 MB (0 junk, 0 leftovers, 0 caches, 2 dup groups)` matches Home & Queue header accurately.
- **Deduplicator Similar Slider:** Added live `Similarity (Balanced · 6)` slider (`2–12`) with `Cancel` button (`screenshots/06-deduplicator/04-dedup-similar-slider.png`).
- **Device & Settings:** Shows real OS version (`CPH2569 · Android 15 · Just now`), high-contrast green ON / grey OFF toggles, and full bottom scroll clearance above floating navigation bar.
- **Stale SnackBars:** Route-aware clearing (`_SnackBarClearingObserver`) prevents lingering messages across tabs.

## Remaining UX Opportunities
- Dark theme palette is not implemented (intentionally warm light identity).
- Custom schedule interval selector UI (`12h`/`24h`/`72h`/Weekly) is not yet exposed on `ScheduleScreen`.
