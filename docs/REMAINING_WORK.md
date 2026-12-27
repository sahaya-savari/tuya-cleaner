# Remaining Work

1. **P0 - Production release signing:** Build with the original production key, verify its certificate fingerprint, and test upgrade continuity. No signing files or environment variables were found in the project or `D:\model rea`; release packaging was attempted and failed closed because the production keystore and four signing values are unavailable.
2. **P1 - Physical feature verification:** Permanent duplicate deletion was verified on OnePlus CPH2569 with Android's system consent prompt and a generated fixture. Exercise the latest shared preview, SAF provider previews, Trash cancellation and partial failure, compression size reporting and codec failures, Shizuku, reboot, low-space, and large-media flows using disposable fixtures. The latest APK launch was verified on Realme API 30; API 37 launch evidence is recorded below.
3. **P1 - Media fixtures:** Verify EXIF/orientation, HEIC, corrupt inputs, encoder failures, cancellation, and storage-full behavior on real Android codecs.
4. **P1 - Notifications and widgets:** Verify scheduled notification delivery and both Scan/Review widget actions on physical Android devices.
5. **P2 - Accessibility and responsive UI:** Check TalkBack, narrow 360 dp layouts, and 1.35x-2.0x text scale across main and tool screens.
6. **P2 - Compatibility coverage:** Expand beyond launch/navigation smoke checks on API 28 emulator, API 35 OnePlus CPH2569, and API 37 emulator to the remaining Android/OEM matrix.
7. **P2 - Parity completion:** Expand independently authored System Cleaner coverage where safe; verify guided cache-batch progress/skip/retry on supported OEMs; verify package attribution for CorpseFinder and SD-card flows; and verify scoped exclusions on-device across every tool and scheduled scans. Video squeeze quality/resolution controls are implemented but need codec/device verification. App disable/freeze, automatic scheduled cleanup, and broad SD-card operations remain incomplete.
8. **P3 - Tooling migrations:** Address remaining Flutter/Gradle/AGP deprecation and configuration notices.

Automated checks, exact artifact identity, and current device evidence are recorded in [the final verification report](FINAL_VERIFICATION_2026-12-27.md) and [the audit test matrix](audit/TEST_MATRIX.md). See [release readiness](audit/RELEASE_READINESS.md) for release blockers.
