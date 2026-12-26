# Terms & Conditions — Tuya Cleaner

**Last updated:** December 25, 2026

By installing or using **Tuya Cleaner** ("Tuya"), you agree to these terms.

## 1. Open-Source License

Tuya is open-source software licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for full rights, freedoms, and obligations.

## 2. User Control & Data Safety

Tuya is designed around conservative safety defaults:
- **No root required** for standard features.
- **Trash-first** removal is used wherever Android supports `MediaStore.createTrashRequest()`.
- **Protected Paths** (including `/WhatsApp/Databases` and `/Documents`) are enabled by default.
- Items marked **Review first** are never auto-selected.

However, **you remain responsible for reviewing files before confirming deletion, compression, or replacement**, especially when using permanent deletion, SAF deletion, or optional permanent options in Media Squeeze.

## 3. Optional Advanced Features (Shizuku & Accessibility Helper)

- **Shizuku** integration is completely optional and runs using Android's shell privileges only when you install, start, and explicitly authorize Shizuku.
- **`pm trim-caches`** asks Android to reclaim eligible temporary cache files toward a target free-space value. It does not normally remove logins or databases, but apps may re-download temporary offline content.
- **Accessibility Helper** (if present in non-Play builds) is strictly opt-in and only assists user-initiated navigation inside Android's App Info screen.

## 4. No Warranty

Consistent with GPL-3.0, Tuya is provided **"AS IS" without warranty of any kind**, express or implied, including merchantability, fitness for a particular purpose, or uninterrupted availability across all Android versions and OEM customizations.

## 5. Independence & Trademarks

Tuya is an independent open-source project. It is not affiliated with, endorsed by, or cloned from SD Maid SE or any other commercial cleaner application. All trademarks belong to their respective owners.

## 6. Issues & Collaboration

Bug reports, safety issues, and pull requests are welcomed at [github.com/sahaya-savari/tuya-cleaner/issues](https://github.com/sahaya-savari/tuya-cleaner/issues).
