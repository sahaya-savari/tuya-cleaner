# Android Compatibility Matrix

No device claim below is inferred from compile success. The supplied Android 15 / API 35 OnePlus CPH2569 screenshots are historical. The current branch also launched on an API 37 emulator; see [final verification](../FINAL_VERIFICATION_2026-12-27.md). This does not replace physical-device testing.

| Android version | API | Current-source physical test | Needed checks |
|---|---:|---|---|
| Android 11 | 30 | Not run | Scoped storage, media permissions, SAF, app-specific cache behavior |
| Android 12 / 12L | 31 / 32 | Not run | Shizuku authorization, media store, notification channel behavior |
| Android 13 | 33 | Not run | Granular media permissions, notification permission, Trash request |
| Android 14 | 34 | Not run | Selected-photo access and partial media grants |
| Android 15 | 35 | Historical screenshots only, commit `b189b0e` | Re-run all current destructive paths and recapture private states locally |
| Android 16 | 36 | Not run | Permission, background execution, storage, and UI compatibility |

## Required device configurations

- One device with Shizuku unavailable and one with Shizuku authorized.
- One lower-memory device; test 12 MP, 48 MP, and very large synthetic images.
- Large synthetic media library, internal storage, and removable storage if supported.
- Fresh install, upgrade install with same signing key, denied/revoked permissions, Shizuku restart, force-stop, reboot, low space, rotation, 360 dp width, and 1.35x–2.0x text size.

Only disposable synthetic files should be used. Do not test destructive flows on Downloads, Documents, DCIM, WhatsApp, or other personal directories.
