# Remaining Work

1. **P0 — Production release signing:** Build with the original production key, verify its certificate fingerprint, and test upgrade continuity. Release packaging fails closed without credentials.
2. **P1 — Physical-device verification:** Run synthetic cleanup, Trash cancellation/partial failure, Shizuku, permission-revocation, reboot, low-space, and large-media journeys on supported Android versions.
3. **P1 — Media fixtures:** Verify EXIF/orientation, HEIC, corrupt inputs, encoder failures, cancellation, and storage-full behavior on real Android codecs.
4. **P1 — Notification and widget journeys:** Verify scheduled notification delivery and both Scan/Review widget actions on physical Android devices.
5. **P2 — Accessibility and responsive UI:** Check TalkBack, narrow 360 dp layouts, and 1.35x–2.0x text scale across main and tool screens.
6. **P2 — Supply-chain checks:** Run dependency vulnerability and secret scans; resolve or document findings.
7. **P2 — Android lint:** Retry `:app:lintDebug` when Google Maven dependencies are reachable; the latest local attempt could not resolve AndroidX test and Robolectric artifacts because `dl.google.com` DNS was unavailable.
8. **P3 — Tooling migrations:** Address Flutter Material import deprecations and Gradle/AGP legacy API warnings.
9. **P3 — Product follow-up:** Consider custom schedule intervals, scoped per-module exclusions, and additional capability-aware fallbacks.

The API 37 emulator check and current automated results are recorded in [the audit test matrix](audit/TEST_MATRIX.md). See [release readiness](audit/RELEASE_READINESS.md) for release blockers.
