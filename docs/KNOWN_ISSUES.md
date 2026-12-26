# Known Issues & Blockers — Tuya Cleaner

## Blockers
1. **Release signing missing (`Blocked`):** All APKs are debug-signed (`CN=Android Debug`, `db6c8a91…cadd0`) because no private keystore credentials are configured.
2. **Authorized Shizuku unavailable (`Blocked`):** Shizuku is installed but stopped on `CPH2569`; not started without permission.
3. **Cleanly reference app unavailable (`Blocked`):** No Cleanly APK, installer, or official link supplied.

## Untested Areas
- Live synthetic Review Queue deletion & Media Squeeze encoding/cancel (deferred to owner's device to guarantee zero personal data risk).
- Clean `armeabi-v7a` device install, physical Android 16 hardware run, 24h `ScheduledSweepJobService` trigger, and device reboot persistence.
- `SystemCleaner` & `CorpseFinder` standalone screenshots on `CPH2569` (skipped when owner switched foreground to YouTube so active app was not interrupted).
- `Media Squeeze`, `Swiper`, and `AppControl` screenshots omitted from the shareable package for user privacy (personal DCIM photos/filenames and installed app list).

## Technical Debt & Platform Notes
- **24 `material.dart` deprecation infos:** `flutter analyze` has **0 errors, 0 warnings**, and 24 informational deprecation notices.
- **AGP 9 warnings:** Legacy `android.builtInKotlin=false` / `android.newDsl=false` warnings during Gradle config.
- **Windows Kotlin daemon cache lock:** `:shared_preferences_android` requires `"-Pkotlin.incremental=false"` on CLI when cache locks occur.
- **Root-only system paths:** `/data/data/<pkg>/`, `/data/anr`, `/data/tombstones`, `/data/system/*`, `/cache`, `/data/dalvik-cache` remain excluded by no-root design.
- **Git hygiene:** Working tree has 36 modified tracked files plus untracked additions/artifacts; nothing committed, pushed, or merged yet.
