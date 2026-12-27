# Remaining Work

1. **P0 — Production release signing:** Build with the original production key, verify its certificate fingerprint, and test upgrade continuity. Release packaging fails closed without credentials.
2. **P1 — Physical cleanup verification:** Use disposable synthetic files to exercise scan previews, Trash cancellation and partial failure, cleanup result counts, permission revocation, Shizuku, reboot, low-space, and large-media flows on supported Android versions.
3. **P1 — Media fixtures:** Verify EXIF/orientation, HEIC, corrupt inputs, encoder failures, cancellation, and storage-full behavior on real Android codecs.
4. **P1 — Notification and widget journeys:** Verify scheduled notification delivery and both Scan/Review widget actions on physical Android devices. The current CPH2569 check confirmed notification permission is granted but did not wait for delivery.
5. **P2 — Accessibility and responsive UI:** Check TalkBack, narrow 360 dp layouts, and 1.35x–2.0x text scale across main and tool screens.
6. **P2 — Compatibility coverage:** Expand beyond the current launch/navigation smoke checks on API 28 emulator, API 35 OnePlus CPH2569, and API 37 emulator to the remaining Android/OEM matrix.
7. **P3 — Tooling migrations:** Address remaining Flutter/Gradle/AGP deprecation and configuration notices.
8. **P3 — Product follow-up:** Consider custom schedule intervals, scoped per-module exclusions, and additional capability-aware fallbacks.

Automated checks, exact artifact identity, and current device evidence are recorded in [the final verification report](FINAL_VERIFICATION_2026-12-27.md) and [the audit test matrix](audit/TEST_MATRIX.md). See [release readiness](audit/RELEASE_READINESS.md) for release blockers.
