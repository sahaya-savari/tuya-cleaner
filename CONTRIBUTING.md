# Contributing to Tuya Cleaner

Thank you for helping improve Tuya—an open-source, privacy-first, no-root Android storage cleaner.

## Ways to Collaborate

- **Report Bugs:** Open an issue with your Android version, device model, app version, and reproduction steps. Never attach personal photos, private logs, or secrets.
- **Suggest Features:** Propose practical, privacy-friendly cleaner improvements that respect Android's public APIs and Scoped Storage rules.
- **Submit Pull Requests:** Keep changes small, focused, tested, and consistent with existing architecture.
- **Translate & Improve UX:** Clear, jargon-free microcopy and accessibility fixes are always welcome.
- **Device QA Testing:** Test safely on different Android versions (11–16) and OEM skins using disposable test files only.

## Local Development Setup

- **Flutter:** `3.50.4+` / **Dart:** `^3.14.0`
- **Java:** JDK `21` (or `25` with `kotlin.incremental=false` on Windows cross-drive setups)
- **Commands:**
  ```bash
  flutter pub get
  flutter analyze --no-fatal-infos
  flutter test --no-pub
  flutter build apk --release --split-per-abi
  ```

## Non-Negotiable Safety Rules

1. **No root required** for standard features; keep Shizuku optional.
2. **Never delete silently:** Always require confirmation; use Android Trash (`createTrashRequest`) wherever supported.
3. **Respect Protected Paths** using canonical boundary-safe matching (`ExclusionRule.matches()`).
4. **Never treat inaccessible folders as empty.**
5. **No fake data, ads, trackers, or unnecessary network requests.**
6. **Test destructive code paths with synthetic/disposable files only.**

## Pull Request Checklist

- [ ] `flutter analyze --no-fatal-infos` has 0 errors and 0 warnings.
- [ ] `flutter test --no-pub` passes all tests.
- [ ] No hardcoded secrets, demo data, or unrelated file edits.
- [ ] UI changes preserve accessibility labels, `#F4F3EF` design system, and `>= 48dp` touch targets.
- [ ] Documentation updated if behavior, permissions, or build steps changed.

By contributing, you agree that your contributions are licensed under the project's **GPL-3.0** license.
