# Feature Comparison Matrix - Tuya Cleaner vs SD Maid 2/SE

**Reference:** Official SD Maid 2/SE F-Droid 2.3.0-rc0 listing and its matching source archive, inspected 2026-12-27. The listing describes the APK as built and signed by the original developer and matching the linked source. The supplied modified 2.2.3 APK was treated as secondary static evidence only. No Play Store purchase or entitlement was altered or reproduced.

Statuses describe Tuya's current source and verified evidence, not feature names alone. `Partial` means behavior or access is incomplete, limited, or lacks end-to-end device verification.

| SD Maid 2/SE capability | Tuya equivalent | Status | Android / verification limits |
|---|---|---|---|
| StorageAnalyzer: storage overview, volumes, folder drill-down | Storage Analyzer and Large Files | Partial | Internal storage and directory drill-down exist. SD/USB behavior and broad storage-provider coverage need device verification; deep scanning needs All Files access or SAF. |
| SystemCleaner: filters, custom criteria, empty folders | System Cleaner and custom rules | Partial | Tuya-authored, explainable rules and delete-time path checks exist. Rule coverage is intentionally independent and conservative; live synthetic cleanup remains unverified. |
| AppCleaner: app caches and app-specific expendable files | App Cleaner, Usage Access, Shizuku, optional accessibility helper | Partial | Android does not provide unrestricted per-app cache deletion to ordinary apps. Cache visibility and clearing depend on device/API, Shizuku, or explicit accessibility setup; no silent system bypass. |
| CorpseFinder: detect leftovers and associate them with removed apps | Corpse Finder with confidence labels | Partial | Package-shape and profile checks exist. Android/data and obb depend on access tier; uncertain folders require review. |
| Deduplicator: exact and similar files, keeper choices | SHA-256 exact matching, photo similarity, keeper policies, shared preview | Implemented in source; device cleanup pending | Similar-image groups always require manual review. Synthetic trash/delete and preview/open-with flows need real-device verification. |
| Media Squeeze: image and video compression | Photo compression and Media3 video transcode, shared preview | Partial | Codec, EXIF/orientation, cancellation, and low-storage fixture checks remain. Originals are kept unless the user explicitly opts into replacement. |
| Swiper: review files one by one, keep/delete/continue sessions | Swiper with keep, undo, trash, and saved session | Implemented in source | MediaStore Trash and access vary by Android/provider; report current device behavior accurately. |
| AppControl: inventory and app actions | Search/sort inventory, App Info, export, uninstall, Shizuku force-stop | Partial | Package visibility is permission/policy dependent; disable/freeze and silent operations vary by Android and are not promised without privileged access. |
| Schedules and recurring scans | Saved plans plus Android JobScheduler scan-and-notify | Partial | Custom intervals are configurable. Android may defer jobs; scheduled actions scan and notify only, never clean automatically. Saved timeline plans are not background cleanup jobs. |
| Exclusions and custom search rules | Global path exclusions and user criteria, backup/restore | Partial | Canonical path guards are implemented. Per-module exclusion scope is not currently provided. |
| One-click / multi-tool workflow | One-Tap scan and review queue | Partial | Aggregates scan findings; all deletion remains a separate user-confirmed action. |
| Notifications and scan status | Scheduled scan notifications and operation feedback | Partial | Permission and notification delivery vary; timed physical delivery still needs verification. |
| Widgets and launcher shortcuts | Storage widget and Scan/Review/app-tool shortcuts | Implemented in source | Physical launch and update behavior across launchers remains to be verified. |
| Theme, layout, previews, navigation, onboarding | Tuya-specific compact UI, charcoal/light themes, motion, tour, file preview | Implemented; image preview verified on CPH2569 | Latest shared preview includes path, metadata, status, compression sizes, video poster, and Open with Android action. CPH2569 verified image preview and Open with Android; video poster extraction remains unverified. TalkBack, large text, and full gesture coverage remain open. |
| Updates and release access | Settings update check with Releases link | Implemented in source | When GitHub has no latest release, show “No published release yet” and link to Releases. Network and live endpoint behavior need device check. |
| Paid upgrade gates | No Tuya paywall; all Tuya functionality is free | Not applicable | F-Droid uses a FOSS upgrade implementation and omits Play Billing from its APK. Exact Play Store entitlement mapping is not inferred from the F-Droid binary. |
| Root-only private data/system cleanup | No-root policy; explain unavailable paths | Not supported by design | `/data/data`, system ANR/tombstone areas, and other inaccessible private/system locations are not claimed or silently accessed. Optional Shizuku is not root and remains limited by Android/device support. |

## Acceptance rule

Parity is complete only when each user-facing capability in the official reference is either implemented and verified in Tuya or explicitly marked unavailable with the reason and closest usable fallback. Source presence, a screen label, or a successful build alone does not count as feature verification. Tuya must keep its own implementation, interface, and independently authored cleaning criteria.
