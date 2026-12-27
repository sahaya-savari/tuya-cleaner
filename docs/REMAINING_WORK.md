# Remaining Work

1. **P0 - Production release signing:** Build with the original production key, verify its certificate fingerprint, and test upgrade continuity. Release packaging fails closed without credentials.
2. **P1 - Physical feature verification:** Permanent duplicate deletion was verified on OnePlus CPH2569 with Android's system consent prompt and a generated fixture. Preview-first review UI has widget-test coverage; exercise photo/video thumbnails, SAF provider previews, Trash cancellation and partial failure, compression size reporting and codec failures, Shizuku, reboot, low-space, and large-media flows using disposable fixtures. The latest APK launch was verified on Realme API 30; API 37 launch evidence is recorded below.
3. **P1 - Media fixtures:** Verify EXIF/orientation, HEIC, corrupt inputs, encoder failures, cancellation, and storage-full behavior on real Android codecs.
4. **P1 - Notifications and widgets:** Verify scheduled notification delivery and both Scan/Review widget actions on physical Android devices.
5. **P2 - Accessibility and responsive UI:** Check TalkBack, narrow 360 dp layouts, and 1.35x-2.0x text scale across main and tool screens.
6. **P2 - Compatibility coverage:** Expand beyond launch/navigation smoke checks on API 28 emulator, API 35 OnePlus CPH2569, and API 37 emulator to the remaining Android/OEM matrix.
7. **P2 - Parity completion:** Expand independently authored System Cleaner coverage where safe and review AppCleaner/CorpseFinder device-specific capability gaps. Verify scoped exclusions on-device across every tool and scheduled scans.
8. **P3 - Tooling migrations:** Address remaining Flutter/Gradle/AGP deprecation and configuration notices.

Automated checks, exact artifact identity, and current device evidence are recorded in [the final verification report](FINAL_VERIFICATION_2026-12-27.md) and [the audit test matrix](audit/TEST_MATRIX.md). See [release readiness](audit/RELEASE_READINESS.md) for release blockers.
