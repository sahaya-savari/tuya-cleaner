# Release Readiness

> Follow-up local checks are in [FINAL_VERIFICATION_2026-12-27.md](../FINAL_VERIFICATION_2026-12-27.md). The API 37 emulator run does not establish production readiness or physical-device compatibility.

**Decision:** NOT READY — conditional blockers remain.  
**Source reviewed:** local audit branch from `d595d5d2a27d589a4db1498ef9f24ac82585d5e8`.  
**Release artifact:** none verified.

## Acceptance checklist

- [x] Current checkout and requested baseline identified; existing source history preserved on a new local branch.
- [x] Exact duplicate selection keeps at least one copy and similar-photo groups require manual review.
- [x] Media Trash path is primary in the review queue; cancellation does not fall back to permanent deletion.
- [x] Permanent delete dialogs show all selected paths and remaining duplicate copies.
- [x] Native delete policy uses canonical paths, exclusions, allowed-root checks, symlink checks, bounded traversal, and per-node revalidation.
- [x] Missing targets are not reported as full success after preflight.
- [x] Media Squeeze preserves the source and now preflights image decode memory and verifies encoded output.
- [x] Schedule copy distinguishes local cleanup plans from the real scan-only JobScheduler.
- [x] Release packaging no longer chooses debug signing when production credentials are absent.
- [ ] No open P0/P1 issue or unverified release gate.
- [ ] Production signing fingerprint and upgrade continuity verified.
- [ ] Android 11–16 device matrix completed.
- [ ] Synthetic media, Trash cancellation/partial failure, Shizuku, and low-space device tests completed.
- [ ] Fresh screenshots captured from current source; private captures remain local.
- [ ] Dependency and secret scans completed.
- [ ] Full Dart formatting baseline resolved or an agreed formatter policy documented.
- [ ] Owner reviewed the automatic GitHub release workflow behavior.

## Why release status is blocked

The release key is absent, so the build cannot establish the production certificate or upgrade continuity. The supplied Android 15 screenshots correspond to an older commit; current-source device tests, media fixture tests, and release signing checks remain open. `ISSUE_TRACKER.md` records each blocker and its next verification step.

At the original 2026-12-26 audit cutoff, no merge, push, tag, secret update, or public release had been performed.
