# Device Test Report — OnePlus CPH2569 (Android 15)
> **Historical evidence:** This report describes an earlier source/build checkpoint and is not validation of the current audit branch. See [the current audit](audit/PRODUCTION_SECURITY_AUDIT.md) and [release readiness](audit/RELEASE_READINESS.md).


- **Device:** OnePlus `CPH2569` (`OP5953L1`), serial `[redacted]`
- **OS / ABI / Display:** Android `15` (SDK `35`), `arm64-v8a` (`arm64-v8a,armeabi-v7a,armeabi`), `1080×2412`, `480 dpi`, `font_scale=1.15`
- **Installed Build:** `tuya-cleaner-arm64-v8a-release-debugsigned.apk` (`21,198,627` B, `SHA-256`: `14DD755C8083950E381C6C9D9066E9A90A35A89C0AE282EFF3A91DFE889B27AF`, cert `CN=Android Debug` `db6c8a91…cadd0`)
- **Install Method:** Safe in-place `adb install -r` (**`Success`**, exit `0`; zero uninstalls, zero data cleared, Instagram untouched)

## Launch & Stability Metrics
- **Cold launch (post-install):** `939 ms` (`PID 10151`)
- **Warm resume (Home → resume, earlier same-day RC2 check):** `651 ms` (same `PID 8595`)
- **Cold restart (`am force-stop`, earlier same-day RC2 check):** `843 ms` (`PID 17855`)
- **App crashes / ANRs / Flutter exceptions:** **`0`** (`ZERO_ERRORS_FOUND` on `PID 10151`; earlier `PID 8595`/`17855` showed only harmless OnePlus/ColorOS `D`-level `SupressionGC`/`updateProcessValue` reflection logs)

## Live Functional Checks

| Check | Result | Observed Evidence |
|---|---|---|
| Home dashboard & real `StatFs` | **PASS** | `37.2 GB free`, `65.1 GB used / 102 GB`, `Scan Phone` |
| One-Tap Sweep banner fix | **PASS** | **`One-Tap synced 14.1 MB (0 junk, 0 leftovers, 0 caches, 2 dup groups)`** + Home `14 MB` |
| Storage Analyzer & Breakdown | **PASS** | `65.06 / 102.27 GB`, `Images 5.07 GB`, `Videos 1.30 GB`, `Audio 17.2 MB`, `Documents`/`APKs`/`Other` honestly **`Restricted`**, `DCIM 6.19 GB` |
| Deduplicator progress & Similar slider | **PASS** | `Finding files...`, `100`/`200`/`600`/`1100 files scanned`, **`Similarity (Balanced · 6)`** slider, `Cancel` button |
| Media Squeeze extensions & defaults | **PASS** | `7/7` full `.jpg` extensions at `font_scale=1.15`; `Replace original OFF (recommended)` |
| Large Files extensions | **PASS** | `9/9` full extensions |
| AppControl | **PASS** | `AppControl (83)`, sorted by Size, `0` false archived badges |
| Swiper `Keep` → `Undo` | **PASS** | `Undo` transitioned `clickable=false → true → false` (exact `7399 B` XML restored) |
| Shizuku detection & `Trim Caches` dialog | **PASS** | `Installed (stopped)` + tailored dialog + `99999G` safety warning (cancelled safely) |
| Dynamic shortcuts | **PASS** | 3 registered; warm-start `shortcut_action=appcontrol` routed directly to `AppControl` |
| Settings `Android 15` label & toggles | **PASS** | `CPH2569 · Android 15 · Just now`, `14 MB junk`, green ON / grey OFF toggles |
| Onboarding, About, Terms, Privacy | **PASS** | Clean layout at `font_scale=1.15`, `GPL-3.0`, zero title truncation |
| Custom Rules & Reports sheets | **PASS** | Honest empty states, crisp `+ Add` CTA, 9-tool Quick Tools grid |
| Authorized Shizuku / destructive tests | **Blocked / Not tested** | Shizuku not started; personal files never modified/deleted |
