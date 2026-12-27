# Android Compatibility Matrix

Only rows marked as tested have live install/launch evidence for the current source version `1.0.5+2005`. Launch and navigation smoke checks do not establish cleanup or full OS compatibility.

| Android version | API | Current-source evidence | Remaining checks |
|---|---:|---|---|
| Android 9 emulator | 28 | Installed and launched version 1.0.5 | Storage permissions, SAF, MediaStore, cleanup and lifecycle journeys |
| Android 11 | 30 | Not run | Scoped storage, media permissions, SAF, app-specific cache behavior |
| Android 12 / 12L | 31 / 32 | Not run | Shizuku authorization, MediaStore, notification channel behavior |
| Android 13 | 33 | Not run | Granular media permissions, notification permission, Trash request |
| Android 14 | 34 | Not run | Selected-photo access and partial media grants |
| Android 15 OnePlus CPH2569 | 35 | Installed APK byte-matched; launched; tour, tabs, swipe navigation, and Clean long-press shortcuts checked | Cleanup with disposable fixtures, OEM permission edges, codecs, reboot, notification delivery, widgets, Shizuku |
| Android 16 | 36 | Not run | Permission, background execution, storage, and UI compatibility |
| Android emulator | 37 | Installed and launched version 1.0.5 | Full behavior and device-specific compatibility |

The CPH2569 reports 1080×2412 physical resolution, 360 dp logical width, and font scale 1.15. The Settings screen exposed Android 15 and the expected device identity. `POST_NOTIFICATIONS` is granted; no timed notification was awaited. The exact physical install matched `build/app/outputs/flutter-apk/app-debug.apk` by SHA-256.

## Required device configurations

- One device with Shizuku unavailable and one with Shizuku authorized.
- One lower-memory device; test 12 MP, 48 MP, and very large synthetic images.
- Large synthetic media library, internal storage, and removable storage if supported.
- Fresh install, upgrade install with same signing key, denied/revoked permissions, Shizuku restart, force-stop, reboot, low space, rotation, 360 dp width, and 1.35x–2.0x text size.

Only disposable synthetic files should be used. Do not test destructive flows on Downloads, Documents, DCIM, WhatsApp, or other personal directories.
