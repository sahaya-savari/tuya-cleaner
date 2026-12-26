# Remaining Work — Tuya Cleaner

1. **P0 — Production Release Signing (`Blocked`):** Configure `ANDROID_KEYSTORE_*` env vars or gitignored `android/key.properties` per `artifacts/production/SIGNING_INSTRUCTIONS.md`, rebuild split release APKs, verify non-debug cert via `apksigner verify --print-certs`.
2. **P1 — Authorized Shizuku Live Test (`Blocked`):** Start & authorize Shizuku on your own phone to verify `Android/data`, `Android/obb`, `am force-stop`, and optional `pm trim-caches`.
3. **P1 — Live Synthetic Deletion & Compression Verification (`Not tested`):** Run Review Queue SAFE/REVIEW deletion + Cancel and Media Squeeze WebP/HEIC/Media3 encoding + Cancel using disposable synthetic files only.
4. **P2 — Additional Hardware Coverage (`Not tested`):** Test clean `armeabi-v7a` install, physical Android 16 hardware, 24h `ScheduledSweepJobService` trigger, and reboot persistence.
5. **P2 — Cleanly Reference Audit (`Blocked`):** Supply Cleanly APK, installer, or official link if comparative parity audit is still desired.
6. **P3 — Optional Enhancements:** Custom schedule interval selector UI, per-module exclusion scoping, dark theme, `package:material_ui` migration, AGP 9 built-in Kotlin migration, and Play flavor `CacheClearAccessibilityService` policy review.
