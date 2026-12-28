# Remaining Work

1. **P0 - Production release signing:** Build with the original production key, verify its certificate fingerprint, and test upgrade continuity. No signing files or environment variables were found in the project or `D:\model rea`; release packaging was attempted and failed closed because the production keystore and four signing values are unavailable.
2. **P1 - Physical feature verification:** Permanent duplicate deletion was verified on OnePlus CPH2569 with Android's system consent prompt and a generated fixture. Exercise the latest shared preview, SAF provider previews, Trash cancellation and partial failure, compression size reporting and codec failures, Shizuku, reboot, low-space, and large-media flows using disposable fixtures. The latest APK launch was verified on Realme API 30; API 37 launch evidence is recorded below.
3. **P1 - Media fixtures:** Verify EXIF/orientation, HEIC, corrupt inputs, encoder failures, cancellation, and storage-full behavior on real Android codecs.
4. **P1 - Notifications and widgets:** A forced scheduled JobScheduler scan posted its real result notification on API 37 emulator. Verify scheduled delivery on physical Android and both Scan/Review widget actions on a device.
5. **P2 - Accessibility and responsive UI:** Check TalkBack, narrow 360 dp layouts, and 1.35x-2.0x text scale across main and tool screens.
6. **P2 - Compatibility coverage:** Expand beyond launch/navigation smoke checks on API 28 emulator, API 35 OnePlus CPH2569, and API 37 emulator to the remaining Android/OEM matrix.
7. **P2 - Parity completion:** Expand independently authored System Cleaner coverage where safe; verify the implemented guided cache-batch progress/skip/retry controls and Shizuku user-app freeze/restore page on supported OEMs; verify package attribution for Corpse Finder on physical SD media, test Shizuku scans/deletes and MediaStore consent against removable fixtures; and verify scoped exclusions on-device across every tool and scheduled scans. Video squeeze quality/resolution controls are implemented but need codec/device verification. Automatic scheduled cleanup remains intentionally absent because Tuya's schedules scan and notify without deleting user files.
8. **P3 - Tooling migrations:** Address remaining Flutter/Gradle/AGP deprecation and configuration notices.

Automated checks, exact artifact identity, and current device evidence are recorded in [the final verification report](FINAL_VERIFICATION_2026-12-27.md) and [the audit test matrix](audit/TEST_MATRIX.md). See [release readiness](audit/RELEASE_READINESS.md) for release blockers.

## 2026-12-28 continuation

- Added optional Shizuku freeze/restore for user-installed apps under Advanced Access. App Control shows disabled state but does not expose privileged actions. The native bridge validates the installed target, and blocks system apps, Tuya, the current launcher, and keyboard; the Shizuku service uses argument-array `pm` commands for the current Android user. This is source/build verified, not yet verified with Shizuku on a physical device.
- A real Android 11 SAF picker attempt did not navigate from the storage root during this automated session. A text-only disposable fixture under Downloads was removed by its exact path before any scan/delete request. SAF scanning/deletion is therefore still unverified on that provider; no personal file was touched.
- Flutter 3.50.4: 42 tests passed and analyzer is clean. Android unit tests passed (32); Android Lint passed with 7 warnings after a forced rerun. The latest debug APK installed on Realme RMX2001 / API 30 and matched byte-for-byte; the phone was locked, so visible launch and route verification did not complete.
- Production signing, Shizuku actions, codec journeys, Trash failure cases, physical notification delivery, widget actions, accessibility stress, and broad device coverage remain release blockers.

## 2026-12-28 SAF result reporting

- SAF file deletion now returns per-document success plus the document provider's reported size captured immediately before deletion. The cleanup result sheet sums the reported sizes for successful deletions instead of always displaying `0 B`.
- Flutter regression coverage verifies the native result parsing and unavailable-plugin fallback. Physical provider behavior and size reporting remain unverified; providers can omit or report stale sizes, so this count is provider-reported logical bytes, not a filesystem-block measurement.

## 2026-12-28 complete result review

- System Cleaner, Corpse Finder, SAF scan, and Storage Analyzer directory results now have a lazy `View all` review sheet. Selection, rule/confidence details, and folder drill-down remain available beyond the compact overview. Native result caps of 250 System Cleaner matches, 200 SAF files, and 100 directory entries were removed; traversal remains bounded to 15,000 filesystem entries and 5,000 SAF documents.
- A Flutter widget regression test verifies selection refresh and access to the final item in an 80-result list at 2× text scale. Flutter suite: 44 tests passed; analyzer clean. Android unit tests: 32 passed; lint: zero errors and seven warnings; debug assembly passed.
- Latest debug APK is 208,014,080 bytes, SHA-256 `A1EB842C8B60C98925E631A5DAA6F3DC98AA5BB55B206D6500787857D6CC9F1D`; it installed in place on Realme RMX2001 / Android 11 / API 30 and matches the pulled `base.apk`. The display remained asleep, so visible UI and folder drill-down were not verified on hardware.

## 2026-12-28 removable storage

- Storage volume reporting now marks whether Android grants direct path access per volume. Mounted removable SD/USB volumes with that access join System Cleaner scans and the guarded delete allowlist; volumes without it route users to the SAF folder picker. The existing 15,000-entry System Cleaner budget is shared across roots so primary storage cannot consume the entire budget first.
- API 37 emulator public volume `0000-0000` passed a synthetic 21 B scan, explicit path/name delete confirmation, removal, and post-delete absence check. Emulator app-op was restored to `default`. No physical SD card was mounted during verification.
- Physical card filesystems, OEM mount conventions, SAF provider behavior, and permissions across API 28-36 still need coverage. Production signing and all other listed release gates remain open.


## 2026-12-28 removable-media consent paths

- MediaStore Trash and permanent-delete consent path checks now accept a target beneath a mounted removable volume while retaining canonical-root validation, symlink rejection, exclusions, MediaStore row matching, and Android's system consent step. This is separate from direct filesystem deletion, which still requires path-specific all-files access.
- Android unit coverage verifies a media-like file under an explicitly allowed removable root, rejection when only internal storage is allowed, and exclusion rejection. The API 37 emulator has the rebuilt APK installed, but the actual MediaStore consent sheet was not driven for removable media; device/provider verification remains open.


## 2026-12-28 Corpse Finder removable-volume coverage

- Corpse Finder's standard scan now includes mounted removable roots when the app has direct path access. The Shizuku user service adds only non-symlink UUID-style directories directly under `/storage` that also appear in `/proc/self/mountinfo`, then scopes its Android/data, obb, and media scan/delete roots beneath those volumes. This also extends the service's per-app cache inventory to those roots.
- Unit coverage verifies UUID root filtering and excludes `emulated`, `self`, malformed names, and the primary root. Android tests pass 44; lint passes with 0 errors and 8 warnings. Debug APK is installed and byte-matched on API 37 emulator.
- No Shizuku service was started and no orphan fixture was created on removable storage. The privileged path and physical card behavior remain unverified.


## 2026-12-28 Messenger Junk removable-root support

- Messenger Junk now checks its existing named Android/media candidate paths on primary and directly accessible removable volumes. It deduplicates canonical paths, honors scoped exclusions, and includes the removable volume ID in each result label.
- A Kotlin regression test creates synthetic primary and removable candidate trees, verifies the removable result and byte count, and verifies its exclusion. Android tests: 45 passed; lint: 0 errors and 8 warnings. APK `1.0.5+2005` installed and byte-matched on API 37 emulator.
- The emulator's public volume is read-only to the ADB shell and app UID, so no removable fixture could be created for a live scan. This path is unit/build verified, not device-fixture verified.


## 2026-12-28 scheduled scan notification runtime verification

- Enabled the scan-only JobScheduler on API 37 emulator, created a 27 B stale temporary canary in internal Downloads, and forced job 7001 with `cmd jobscheduler run -f`. The job recorded one candidate / 27 bytes and Android NotificationManager showed result notification 7002 with the expected review action. No cleanup was run by the job.
- Disabled the recurring job, revoked the temporary notification permission, restored `MANAGE_EXTERNAL_STORAGE` to `default`, and removed the exact synthetic canary through its MediaStore row. The scheduled result was confirmed from persisted status values.
- Scheduled notification delivery is emulator-verified. Physical notification delivery and both widget actions remain pending.


## 2026-12-28 scheduled custom-rule parity fix

- Scheduled scans now persist custom rule filename patterns, contains/glob mode, file/folder targeting, minimum bytes/age, extension filters, and enabled state. Previously the scheduled scan serializer dropped the advanced matcher fields and could silently differ from the rule configured in the app.
- Regression test covers the scheduled-rule normalization fields. Android unit suite: 46 passed. Debug APK `1.0.5+2005`, 208,103,105 bytes, SHA-256 `7C5D03C879830D380E4190C6DF8D1699BFEA56C18D2C33A7C25C020CC5C118DD`, installed and byte-matched on API 37 emulator.
