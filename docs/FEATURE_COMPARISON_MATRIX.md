# Feature Comparison Matrix — Tuya Cleaner vs References

> **Reference A:** SD Maid SE (`eu.darken.sdmse`), based on documented research in `D:\model rea\reports\`.  
> **Reference B:** Cleanly — **`Blocked`** (no APK, installer, or official product link supplied in the workspace).

| Feature | SD Maid SE | Cleanly | Tuya Cleaner Status | Notes / Limitations |
|---|---|---|---|---|
| Storage Analyzer | Full volume & folder drill-down | Blocked | **Partially implemented** | Internal `StatFs` + breakdown + Large Files verified; SD/USB untested |
| System Cleaner | 22 filters + custom rules | Blocked | **Implemented, not fully verified** | Core + custom rules + atomic safety; synthetic delete test pending |
| App Cleaner | Cache scan + ACS/Shizuku/root | Blocked | **Partially implemented** | `UsageStats` + `Trim Caches` dialog; authorized Shizuku **Blocked** |
| Corpse Finder | Keeper DB + Shizuku/root | Blocked | **Partially implemented** | Multi-profile check + package regex; authorized Shizuku **Blocked** |
| Deduplicator | Exact + similar + keep policies | Blocked | **Implemented and verified** *(scan)* | SHA-256 + dHash + live **Similarity (2–12)** slider + keep-1 invariant |
| Media Squeeze | Image + video compressor | Blocked | **Partially implemented** | WebP/HEIC/Media3 + EXIF + Replace OFF + Cancel; live encode untested |
| Swiper | Swipe triage + sessions | Blocked | **Implemented and verified** | Filters, `Keep`/`Undo`/`Trash`, Trash-first `MediaStore` |
| App Control | Inventory, export, disable, stop | Blocked | **Implemented and verified** *(rootless)* | `83` apps verified; silent disable/freeze needs root |
| Scheduler | Full rules + intervals | Blocked | **Partially implemented** | `JobScheduler` + add/delete/cycle; custom interval UI & 24h run pending |
| Exclusions & Rules | App/path/segment/wildcard | Blocked | **Implemented and verified** | Canonical/boundary + auto scheduler sync + backup JSON |
| One-Tap Sweep | Quick Access multi-module | Blocked | **Implemented and verified** *(scan)* | Accurate `14.1 MB` banner including dup bytes; no auto-delete |
| Root System Cleaning | `/data/data`, `anr`, `tombstones` | Blocked | **Not applicable** | Intentionally excluded (no-root policy) |
