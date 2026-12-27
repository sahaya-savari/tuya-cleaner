# Release Readiness

Current automated checks and device evidence are recorded in [FINAL_VERIFICATION_2026-12-27.md](../FINAL_VERIFICATION_2026-12-27.md).

**Decision: NOT READY for production release.** The source and debug build pass current automated checks, but production signing continuity and several hardware journeys are unverified.

**Source version:** `1.0.5+2005`

**Release artifact:** none; the verified APK is debug-signed

**Device smoke checks:** API 28 emulator, OnePlus CPH2569 / API 35, and API 37 emulator

## Acceptance checklist

- [x] Current checkout and requested baseline identified; existing source history preserved on the audit branch.
- [x] Exact duplicate selection keeps at least one copy and similar-photo groups require manual review.
- [x] Media Trash path is primary in the review queue; cancellation does not fall back to permanent deletion.
- [x] Permanent delete dialogs show all selected paths and remaining duplicate copies.
- [x] Native delete policy uses canonical paths, exclusions, allowed-root checks, symlink checks, bounded traversal, and per-node revalidation.
- [x] Missing targets are not reported as full success after preflight.
- [x] Media Squeeze preflights image decode memory and verifies encoded output.
- [x] Schedule copy distinguishes local cleanup plans from the real scan-only JobScheduler.
- [x] Release packaging fails closed without production credentials.
- [x] Flutter tests, analyzer, Dart formatting, Kotlin tests, Android lint, and debug build pass.
- [x] OSV and secret scans completed; findings are recorded.
- [x] Current debug APK launched on API 28, API 35 physical phone, and API 37; physical APK hash matches the local artifact.
- [ ] Production signing fingerprint and upgrade continuity verified.
- [ ] Disposable-file cleanup, Trash cancellation/partial failure, Shizuku, and low-space device tests completed.
- [ ] Synthetic codec fixtures and timed notification/widget actions verified on hardware.
- [ ] TalkBack, large text scale, and full Android/OEM matrix completed.
- [ ] Owner reviewed automatic GitHub release workflow behavior before any release-triggering push or dispatch.

## Why release status is blocked

The release key is absent, so the build cannot establish the production certificate or upgrade continuity. The phone pass deliberately did not run cleanup against personal files; it covered launch, navigation, tutorial, and shortcuts only. API 28/37 emulators also received launch smoke checks, not full behavior coverage. `ISSUE_TRACKER.md` records the remaining verification work.
