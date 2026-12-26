# Privacy Policy — Tuya Cleaner

**Last updated:** December 25, 2026

Tuya Cleaner ("Tuya") is a free, open-source, local-first Android storage cleaner. Your privacy is a core design constraint, not an afterthought.

## 1. Data We Collect

**None.** Tuya does not collect, store on external servers, sell, or share any personal information, files, photos, app lists, crash analytics, telemetry, or advertising identifiers.

## 2. Local On-Device Processing

All storage analysis, duplicate detection (SHA-256 and perceptual hashing), leftover-folder scanning, media compression, rule matching, and scheduling run **100% locally on your Android device**.

- No files, file paths, thumbnails, or metadata ever leave your device.
- No account, login, or cloud sync is required.
- Preferences, exclusions, custom rules, and cleaning reports are stored locally using Android SharedPreferences on your device.

## 3. Permissions Used & Why

| Permission | Purpose | Required? |
|---|---|---|
| Media Access (`READ_MEDIA_IMAGES/VIDEO/AUDIO` or `READ_EXTERNAL_STORAGE`) | Scan photos, videos, and audio in Storage Analyzer, Deduplicator, Swiper, Large Files, and Media Squeeze. | Optional (needed for media tools) |
| Partial Media Access (`READ_MEDIA_VISUAL_USER_SELECTED`) | Respects Android 14+ selected-photo access without forcing full access. | Optional |
| Notifications (`POST_NOTIFICATIONS`) | Show reminders for scheduled background scans you enable. | Optional |
| Usage Access (`PACKAGE_USAGE_STATS`) | Read real per-app storage & cache sizes in AppControl and AppCleaner. | Optional |
| All-Files Access (`MANAGE_EXTERNAL_STORAGE`) | Deep scans for temporary files, old APKs, and verified empty directories in shared storage (non-Play builds). | Optional |
| Query All Packages (`QUERY_ALL_PACKAGES`) | Match installed apps for AppControl and CorpseFinder leftover checks. | Core Android cleaner capability |
| Request Delete Packages | Launch Android's official uninstall dialog when you choose to uninstall an app. | Optional |
| Shizuku (`API_V23`) | Optional shell-level access to `Android/data`, `Android/obb`, and `pm trim-caches` without root. | Optional |
| Internet (`INTERNET`) | Used **only** when you manually tap **Check for Updates** to query public GitHub Releases (`api.github.com`). | Manual action only |

## 4. Network Access

Tuya contains no background telemetry, analytics SDKs, or ad networks. The only outbound request is initiated explicitly by you via **Device & Settings → Check for Updates**, which reads release metadata from GitHub Releases.

## 5. Backups You Export

If you export rules or reports as JSON using Android's Storage Access Framework (SAF), the file is saved solely to the location you choose.

## 6. Children's Privacy

Because Tuya collects no data at all, it does not knowingly collect data from children or anyone else.

## 7. Changes & Contact

Updates to this policy are tracked openly in the repository commit history at [github.com/sahaya-savari/tuya-cleaner](https://github.com/sahaya-savari/tuya-cleaner). Questions or privacy concerns can be opened via GitHub Issues.
