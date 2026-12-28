# Known Limitations

> Current verification and the API 37 emulator result are recorded in [FINAL_VERIFICATION_2026-12-27.md](../FINAL_VERIFICATION_2026-12-27.md). Physical hardware coverage remains open.

- This is an Android-first app. iOS storage scanning and deletion are not established by the current implementation.
- Standard Android app access is scoped. Some Android/data, Android/obb, app cache, APK, and other categories need user-granted access or optional Shizuku; no root access is required or assumed.
- Guided cache queue state is checkpointed locally, but the Android Settings accessibility flow and notification Retry/Skip/Stop actions have not been exercised on the currently sleeping Realme; OEM labels and screen layouts can still prevent a cache from being cleared.
- MediaStore Trash is available only where Android supports it and may require user confirmation. Unsupported or cancelled Trash requests leave the source in place; the app does not silently convert them to permanent deletion.
- SAF document deletion is permanent because the generic provider API does not expose Android MediaStore Trash semantics. A separate explicit confirmation is shown.
- Exact path and metadata checks reduce risk but cannot make a multi-file delete atomic against concurrent filesystem changes.
- Media Squeeze keeps original dimensions by default. It now refuses work when estimated bitmap memory exceeds a conservative budget. Explicit downscaling can reduce dimensions; output format and metadata support vary by codec and Android version.
- HEIC original replacement remains disabled because metadata preservation is not established across Android builds.
- The JobScheduler performs periodic scans and notifications only. Calendar cleanup plans are saved in-app plans; they do not automatically execute or send per-plan notifications.
- System scheduling can delay periodic jobs because of Android battery and background execution rules.
- Release signing continuity cannot be verified without the original production key. Release builds now fail closed if credentials are missing.
- The screenshot evidence is private and tied to an older source commit. Current-source device screenshots and device journeys are pending.
- Broad codec fixtures and complete Android 11–16/OEM device testing remain unfinished. Dependency and secret scans completed at an earlier documented checkpoint, and Android lint has passed on the current checkpoint.
