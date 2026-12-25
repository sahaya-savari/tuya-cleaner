import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
import '../screens/app_control_screen.dart';
import '../screens/swiper_screen.dart';
import '../screens/tools_sheets.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';

class ModulesPanel extends StatefulWidget {
  const ModulesPanel({
    super.key,
    required this.controller,
    this.bridge,
  });

  final CleanerController controller;
  final NativeStorageBridge? bridge;

  @override
  State<ModulesPanel> createState() => _ModulesPanelState();
}

class _ModulesPanelState extends State<ModulesPanel> {
  late final NativeStorageBridge _bridge;
  CleanerModuleType? _runningModule;
  bool _runningOneTap = false;
  String? _statusMessage;
  bool _needsUsageAccess = false;
  DeviceCapabilities? _caps;

  List<StorageVolumeInfo> _volumes = const [];
  List<MediaBreakdownItem> _breakdown = const [];
  List<DirectoryEntry> _dirEntries = const [];
  List<AppCacheEntry> _appCaches = const [];
  List<DuplicateGroup> _duplicates = const [];
  List<DuplicateGroup> _similarPhotos = const [];
  List<Map<String, dynamic>> _corpseFolders = [];
  List<Map<String, dynamic>> _systemJunk = [];
  final Set<String> _selectedPaths = {};

  bool _includeThumbnails = false;
  bool _includeTrashed = false;
  bool _includeEmptyDirs = true;
  bool _includeApks = true;

  @override
  void initState() {
    super.initState();
    _bridge = widget.bridge ?? NativeStorageBridge();
    _refreshCapabilities();
  }

  List<String> get _activeExclusions => widget.controller.exclusions
      .where((e) => e.enabled)
      .map((e) => e.pathPrefix)
      .toList();

  Future<void> _refreshCapabilities() async {
    final res = await _bridge.getCapabilities();
    if (!mounted || !res.supported) return;
    setState(() => _caps = res.data);
  }

  Future<void> _runOneTap() async {
    if (_runningOneTap || _runningModule != null) return;
    setState(() {
      _runningOneTap = true;
      _statusMessage = null;
      _selectedPaths.clear();
    });
    final res = await _bridge.runOneTapSweep(
      exclusions: _activeExclusions,
      customRules: widget.controller.customRules,
    );
    if (!mounted) return;
    if (!res.supported) {
      setState(() {
        _runningOneTap = false;
        _statusMessage = res.message;
      });
      return;
    }
    final data = res.data;
    final junkItems = ((data['junkItems'] as List<dynamic>?) ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final corpses = ((data['corpseFolders'] as List<dynamic>?) ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final caches = ((data['appCaches'] as List<dynamic>?) ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map(AppCacheEntry.fromMap)
        .toList();
    final junkBytes = (data['junkBytes'] as num?)?.toInt() ?? 0;
    final corpseBytes = (data['corpseBytes'] as num?)?.toInt() ?? 0;
    final cacheBytes = (data['appCacheBytes'] as num?)?.toInt() ?? 0;
    final total = junkBytes + corpseBytes + cacheBytes;

    // Auto-select only safe junk items by default.
    for (final item in junkItems) {
      if ((item['safe'] as bool?) == true) {
        final p = item['path'] as String?;
        if (p != null && p.isNotEmpty) _selectedPaths.add(p);
      }
    }

    setState(() {
      _systemJunk = junkItems;
      _corpseFolders = corpses;
      _appCaches = caches;
      _runningOneTap = false;
      _statusMessage =
          'One-Tap found ${formatExactBytes(total)} (${junkItems.length} junk, ${corpses.length} leftovers, ${caches.length} app caches${res.shizukuUsed ? ", Shizuku active" : ""}).';
    });
  }

  Future<void> _runModule(CleanerModuleType module) async {
    if (_runningModule != null || _runningOneTap) return;
    setState(() {
      _runningModule = module;
      _statusMessage = null;
      _needsUsageAccess = false;
    });

    switch (module) {
      case CleanerModuleType.storageAnalyzer:
        final vols = await _bridge.getVolumes();
        final media = await _bridge.getStorageBreakdown();
        final dirs =
            await _bridge.listDirectoryEntries(exclusions: _activeExclusions);
        if (vols.data.isNotEmpty) {
          final primary = vols.data.first;
          widget.controller.recordSpaceSnapshot(
            freeBytes: primary.freeBytes,
            totalBytes: primary.totalBytes,
          );
          _bridge.refreshWidget();
        }
        if (!mounted) return;
        setState(() {
          _volumes = vols.data;
          _breakdown = media.data;
          _dirEntries = dirs.data;
          _statusMessage = vols.supported
              ? 'Read ${vols.data.length} volume(s), ${media.data.length} categories & ${dirs.data.length} top entries.'
              : vols.message;
        });
      case CleanerModuleType.appCleaner:
        final res = await _bridge.scanAppCaches(exclusions: _activeExclusions);
        if (!mounted) return;
        setState(() {
          _appCaches = res.data;
          _needsUsageAccess = res.needsPermission;
          _statusMessage = res.message ??
              (res.supported
                  ? 'Found ${res.data.length} app(s) with measurable cache${res.shizukuUsed ? " (Shizuku ready to clean Android/data caches)" : ""}.'
                  : 'Run on Android device to inspect live app caches.');
        });
      case CleanerModuleType.deduplicator:
        final res = await _bridge.scanDuplicates(exclusions: _activeExclusions);
        if (!mounted) return;
        // Auto-select duplicates using hard keep-at-least-1 invariant.
        for (final group in res.data) {
          _selectedPaths.addAll(group.safeAutoSelectPaths());
        }
        setState(() {
          _duplicates = res.data;
          _statusMessage = res.supported
              ? 'Found ${res.data.length} exact duplicate group(s). 1 copy always kept safe.'
              : 'Run on Android device to hash files.';
        });
      case CleanerModuleType.corpseFinder:
        final res =
            await _bridge.scanCorpseFolders(exclusions: _activeExclusions);
        if (!mounted) return;
        setState(() {
          _corpseFolders = res.data;
          _statusMessage = res.message ??
              (res.supported
                  ? 'Found ${res.data.length} orphaned folder(s).'
                  : 'Run on Android device to inspect Android/data & obb.');
        });
      case CleanerModuleType.systemCleaner:
        final res = await _bridge.scanSystemJunk(
          exclusions: _activeExclusions,
          customRules: widget.controller.customRules,
          includeEmptyDirs: _includeEmptyDirs,
          includeApks: _includeApks,
          includeTrashed: _includeTrashed,
          includeThumbnails: _includeThumbnails,
        );
        if (!mounted) return;
        setState(() {
          _systemJunk = res.data;
          _statusMessage = res.supported
              ? 'Found ${res.data.length} match(es) across stock & custom rules.'
              : 'Run on Android device to scan system junk rules.';
        });
      case CleanerModuleType.mediaSqueeze:
        if (!mounted) return;
        _showSqueezeDialog();
    }

    if (mounted) {
      setState(() => _runningModule = null);
    }
  }

  Future<void> _scanSimilarPhotos() async {
    setState(() => _statusMessage = 'Scanning visually similar photos (dHash)...');
    final res = await _bridge.scanSimilarPhotos(exclusions: _activeExclusions);
    if (!mounted) return;
    setState(() {
      _similarPhotos = res.data;
      _statusMessage = res.supported
          ? 'Found ${res.data.length} similar photo group(s). Review carefully before deleting.'
          : 'Run on Android device to scan similar photos.';
    });
  }

  Future<void> _confirmAndDeleteSelected() async {
    if (_selectedPaths.isEmpty) return;
    final count = _selectedPaths.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixColors.surface,
        title: Text('Delete $count selected item(s)?',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: const Text(
          'Protected Paths and symlinks are automatically skipped. This removes the selected files permanently.',
          style: TextStyle(fontSize: 12.5, color: SiftixColors.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SiftixColors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final targets = _selectedPaths.toList();
    final res = await _bridge.deleteFiles(
      paths: targets,
      exclusions: _activeExclusions,
      useShizuku: true,
    );
    if (!mounted) return;

    final deletedSet = res.deletedPaths.toSet();
    widget.controller.recordReport(
      tool: 'Deep Cleaner',
      itemsAffected: res.deletedCount,
      bytesFreed: res.freedBytes,
      summary:
          'Deleted ${res.deletedCount}, skipped ${res.skippedProtected.length} protected, failed ${res.failedPaths.length}.',
    );
    setState(() {
      _selectedPaths.removeAll(deletedSet);
      _systemJunk.removeWhere((e) => deletedSet.contains(e['path']));
      _corpseFolders.removeWhere((e) => deletedSet.contains(e['path']));
      _statusMessage =
          'Freed ${formatExactBytes(res.freedBytes)} (${res.deletedCount} deleted, ${res.failedPaths.length} failed, ${res.skippedProtected.length} protected).';
    });
  }

  Future<void> _exportBackup() async {
    final json = widget.controller.exportSettingsJson();
    final ok = await _bridge.exportBackupJson(json);
    if (!mounted) return;
    setState(() {
      _statusMessage =
          ok ? 'Backup exported successfully.' : 'Backup export cancelled or unavailable.';
    });
  }

  Future<void> _importBackup() async {
    final raw = await _bridge.importBackupJson();
    if (!mounted || raw == null) return;
    final ok = widget.controller.importSettingsJson(raw);
    setState(() {
      _statusMessage = ok ? 'Backup restored!' : 'Invalid backup JSON.';
    });
  }

  Future<void> _scanMessengerJunk() async {
    setState(() => _statusMessage = 'Scanning Android/media app caches...');
    final res = await _bridge.scanMessengerJunk(exclusions: _activeExclusions);
    if (!mounted) return;
    setState(() {
      _systemJunk = res.data;
      _statusMessage = res.supported
          ? 'Found ${res.data.length} expendable app-media folder(s) (chats/databases untouched).'
          : 'Run on Android device to scan Android/media caches.';
    });
  }

  Future<void> _showSqueezeDialog() async {
    final pathCtrl = TextEditingController();
    var useWebP = true;
    var useHeic = false;
    var isVideo = false;
    var replaceOriginal = false;
    var quality = 80.0;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: SiftixColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Media Squeeze',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: pathCtrl,
                    decoration: InputDecoration(
                      labelText: isVideo
                          ? 'Video path on device'
                          : 'Image path on device',
                      hintText: isVideo
                          ? '/storage/emulated/0/DCIM/Camera/clip.mp4'
                          : '/storage/emulated/0/DCIM/Camera/photo.jpg',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isVideo,
                    activeThumbColor: SiftixColors.ink,
                    title: const Text('Video mode (Media3 Transformer)',
                        style: TextStyle(fontSize: 12.5)),
                    onChanged: (v) => setDialogState(() => isVideo = v),
                  ),
                  if (!isVideo) ...[
                    Text('Quality: ${quality.round()}%'),
                    Slider(
                      value: quality,
                      min: 40,
                      max: 92,
                      activeColor: SiftixColors.ink,
                      onChanged: (v) => setDialogState(() => quality = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: useHeic,
                      activeThumbColor: SiftixColors.ink,
                      title: const Text('Output HEIC (HeifWriter)',
                          style: TextStyle(fontSize: 12.5)),
                      onChanged: (v) => setDialogState(() {
                        useHeic = v;
                        if (v) useWebP = false;
                      }),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: useWebP,
                      activeThumbColor: SiftixColors.ink,
                      title: const Text('Output WebP',
                          style: TextStyle(fontSize: 12.5)),
                      onChanged: (v) => setDialogState(() {
                        useWebP = v;
                        if (v) useHeic = false;
                      }),
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: replaceOriginal,
                    activeThumbColor: SiftixColors.orange,
                    title: const Text('Replace original (keeps EXIF)',
                        style: TextStyle(fontSize: 12.5)),
                    onChanged: (v) =>
                        setDialogState(() => replaceOriginal = v),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style:
                      FilledButton.styleFrom(backgroundColor: SiftixColors.ink),
                  onPressed: () async {
                    final path = pathCtrl.text.trim();
                    Navigator.pop(dialogCtx);
                    if (path.isEmpty) return;
                    final res = isVideo
                        ? await _bridge.squeezeVideo(
                            path: path,
                            replaceOriginal: replaceOriginal,
                          )
                        : await _bridge.squeezeImage(
                            path: path,
                            quality: quality.round(),
                            useWebP: useWebP,
                            useHeic: useHeic,
                            replaceOriginal: replaceOriginal,
                          );
                    if (!mounted) return;
                    if (res.success) {
                      widget.controller.recordReport(
                        tool: isVideo ? 'Video Squeeze' : 'Media Squeeze',
                        itemsAffected: 1,
                        bytesFreed: res.savedBytes,
                        summary: 'Compressed $path',
                      );
                    }
                    setState(() {
                      _statusMessage = res.success
                          ? 'Saved ${formatExactBytes(res.savedBytes)} → ${res.outputPath}'
                          : (res.reason ?? 'Compression skipped.');
                    });
                  },
                  child: const Text('Compress'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _togglePath(String path) {
    setState(() {
      if (_selectedPaths.contains(path)) {
        _selectedPaths.remove(path);
      } else {
        _selectedPaths.add(path);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final caps = _caps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Backend & Shizuku Capability Strip
        if (caps != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SiftixColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SiftixColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Android ${caps.release} · ${caps.shizukuPermissionGranted ? "Shizuku Active (no root)" : (caps.shizukuRunning ? "Shizuku Running — grant access" : "Standard Mode")}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: SiftixColors.ink),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (caps.shizukuRunning && !caps.shizukuPermissionGranted)
                      ActionChip(
                        label: const Text('Grant Shizuku',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () async {
                          await _bridge.requestShizukuPermission();
                          await _refreshCapabilities();
                        },
                      ),
                    if (!caps.hasUsageAccess)
                      ActionChip(
                        label: const Text('Usage Access',
                            style: TextStyle(fontSize: 11)),
                        onPressed: _bridge.openUsageAccessSettings,
                      ),
                    if (!caps.hasAllFilesAccess && caps.scopedStorageActive)
                      ActionChip(
                        label: const Text('All-Files Access',
                            style: TextStyle(fontSize: 11)),
                        onPressed: _bridge.openAllFilesSettings,
                      ),
                    ActionChip(
                      label: const Text('Pick SAF Folder',
                          style: TextStyle(fontSize: 11)),
                      onPressed: () async {
                        final uri = await _bridge.pickSafFolder();
                        if (uri != null) {
                          setState(
                              () => _statusMessage = 'Granted SAF folder: $uri');
                          _refreshCapabilities();
                        }
                      },
                    ),
                    ActionChip(
                      label: Text(
                        caps.uninstallWatcherEnabled
                            ? 'Uninstall Watcher: ON'
                            : 'Uninstall Watcher: OFF',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: () async {
                        await _bridge.setUninstallWatcherEnabled(
                            !caps.uninstallWatcherEnabled);
                        await _refreshCapabilities();
                      },
                    ),
                    ActionChip(
                      label: Text(
                        caps.accessibilityEnabled
                            ? 'Cache Helper (ACS): ON'
                            : 'Cache Helper (ACS)',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: _bridge.openAccessibilitySettings,
                    ),
                  ],
                ),
              ],
            ),
          ),

        // One-Tap Sweep CTA (free in Tuya)
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SiftixColors.ink,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(SiftixRadii.pill),
              ),
            ),
            onPressed: _runningOneTap ? null : _runOneTap,
            icon: _runningOneTap
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.bolt_rounded, size: 18),
            label: Text(_runningOneTap ? 'Scanning...' : 'One-Tap Sweep'),
          ),
        ),
        const SizedBox(height: 10),

        // Quick Tools Strip (All formerly Pro features — 100% free!)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _QuickToolChip(
                icon: Icons.swipe_rounded,
                label: 'Swiper',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SwiperScreen(
                      controller: widget.controller,
                      bridge: _bridge,
                    ),
                  ),
                ),
              ),
              _QuickToolChip(
                icon: Icons.tune_rounded,
                label: 'AppControl',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AppControlScreen(bridge: _bridge),
                  ),
                ),
              ),
              _QuickToolChip(
                icon: Icons.rule_rounded,
                label: 'Custom Rules',
                onTap: () => showCustomRulesSheet(context, widget.controller),
              ),
              _QuickToolChip(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'App Media',
                onTap: _scanMessengerJunk,
              ),
              _QuickToolChip(
                icon: Icons.photo_library_outlined,
                label: 'Similar Photos',
                onTap: _scanSimilarPhotos,
              ),
              _QuickToolChip(
                icon: Icons.history_rounded,
                label: 'Reports',
                onTap: () => showReportsSheet(context, widget.controller),
              ),
              _QuickToolChip(
                icon: Icons.download_rounded,
                label: 'Export',
                onTap: _exportBackup,
              ),
              _QuickToolChip(
                icon: Icons.upload_rounded,
                label: 'Import',
                onTap: _importBackup,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // SystemCleaner Rule Toggles
        Wrap(
          spacing: 6,
          children: [
            FilterChip(
              label: const Text('Empty Dirs', style: TextStyle(fontSize: 10.5)),
              selected: _includeEmptyDirs,
              onSelected: (v) => setState(() => _includeEmptyDirs = v),
            ),
            FilterChip(
              label: const Text('Old APKs', style: TextStyle(fontSize: 10.5)),
              selected: _includeApks,
              onSelected: (v) => setState(() => _includeApks = v),
            ),
            FilterChip(
              label: const Text('.thumbnails', style: TextStyle(fontSize: 10.5)),
              selected: _includeThumbnails,
              onSelected: (v) => setState(() => _includeThumbnails = v),
            ),
            FilterChip(
              label: const Text('.trashed-', style: TextStyle(fontSize: 10.5)),
              selected: _includeTrashed,
              onSelected: (v) => setState(() => _includeTrashed = v),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (_statusMessage != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SiftixColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SiftixColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusMessage!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: SiftixColors.ink,
                  ),
                ),
                if (_needsUsageAccess) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: SiftixColors.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: _bridge.openUsageAccessSettings,
                    child: const Text(
                      'Open Usage Access Settings',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ],
            ),
          ),

        if (_selectedPaths.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: SiftixColors.orange,
              ),
              onPressed: _confirmAndDeleteSelected,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text('Delete ${_selectedPaths.length} selected item(s)'),
            ),
          ),

        ...CleanerModuleType.values.map((module) {
          final isBusy = _runningModule == module;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: SiftixColors.surface,
              borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
              child: InkWell(
                onTap: () => _runModule(module),
                borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
                    boxShadow: SiftixShadows.card,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: SiftixColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(module.icon,
                            color: SiftixColors.ink, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              module.title,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: SiftixColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              module.subtitle,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: SiftixColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isBusy)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: SiftixColors.ink,
                          ),
                        )
                      else
                        const Icon(
                          Icons.play_arrow_rounded,
                          color: SiftixColors.inkSecondary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),

        // Live Native Results Cards
        if (_volumes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Volumes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._volumes.map((v) => _SimpleResultRow(
                title: '${v.name}${v.isRemovable ? ' (SD)' : ''}',
                subtitle:
                    '${formatExactBytes(v.usedBytes)} / ${formatExactBytes(v.totalBytes)}',
                trailing: '${formatExactBytes(v.freeBytes)} free',
              )),
        ],
        if (_breakdown.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Media Breakdown',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._breakdown.map((b) => _SimpleResultRow(
                title: b.category,
                subtitle: '${b.count} files',
                trailing: formatExactBytes(b.totalBytes),
              )),
        ],
        if (_dirEntries.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Largest Folders & Files',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._dirEntries.take(12).map((d) => _SimpleResultRow(
                title: '${d.isDirectory ? "📁 " : ""}${d.name}',
                subtitle: d.path,
                trailing: formatExactBytes(d.sizeBytes),
              )),
        ],
        if (_appCaches.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Top App Caches', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._appCaches.take(15).map((a) => _SimpleResultRow(
                title: a.appLabel,
                subtitle: a.canCleanDirectly
                    ? '${a.packageName} · Shizuku cleanable'
                    : a.packageName,
                trailing: formatExactBytes(a.cacheBytes),
                selected: a.canCleanDirectly &&
                    _selectedPaths.contains(a.cleanablePath),
                onTap: () => a.canCleanDirectly
                    ? _togglePath(a.cleanablePath)
                    : _bridge.armClearCacheForApp(a.packageName),
              )),
        ],
        if (_duplicates.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Exact Duplicate Groups',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._duplicates.take(15).map((g) => _SimpleResultRow(
                title: '${g.paths.length} copies (${g.hash})',
                subtitle: 'Keeps 1 copy safe · ${g.paths.first}',
                trailing: '${formatExactBytes(g.reclaimableBytes)} savable',
                selected:
                    g.safeAutoSelectPaths().any(_selectedPaths.contains),
                onTap: () {
                  setState(() {
                    for (final p in g.safeAutoSelectPaths()) {
                      if (_selectedPaths.contains(p)) {
                        _selectedPaths.remove(p);
                      } else {
                        _selectedPaths.add(p);
                      }
                    }
                  });
                },
              )),
        ],
        if (_similarPhotos.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Similar Photo Groups (Manual Review)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._similarPhotos.take(10).map((g) => _SimpleResultRow(
                title: '${g.paths.length} similar shots',
                subtitle: g.paths.first,
                trailing: formatExactBytes(g.sizeBytes),
              )),
        ],
        if (_corpseFolders.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Orphaned Folders',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._corpseFolders.take(20).map((f) {
            final p = '${f['path']}';
            return _SimpleResultRow(
              title: '${f['name']}',
              subtitle: '${f['source'] ?? 'standard'} · $p',
              trailing:
                  formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              selected: _selectedPaths.contains(p),
              onTap: () => _togglePath(p),
            );
          }),
        ],
        if (_systemJunk.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('System Junk Matches',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._systemJunk.take(25).map((f) {
            final p = '${f['path']}';
            return _SimpleResultRow(
              title: '${f['name']}',
              subtitle: '${f['rule']} · $p',
              trailing:
                  formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              selected: _selectedPaths.contains(p),
              onTap: () => _togglePath(p),
            );
          }),
        ],
      ],
    );
  }
}

class _QuickToolChip extends StatelessWidget {
  const _QuickToolChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 15, color: SiftixColors.ink),
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        backgroundColor: SiftixColors.surface,
        side: const BorderSide(color: SiftixColors.border),
        onPressed: onTap,
      ),
    );
  }
}

class _SimpleResultRow extends StatelessWidget {
  const _SimpleResultRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.selected = false,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: SiftixColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? SiftixColors.orange : SiftixColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          dense: true,
          onTap: onTap,
          leading: selected
              ? const Icon(Icons.check_circle_rounded,
                  color: SiftixColors.orange, size: 19)
              : null,
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: SiftixColors.muted),
          ),
          trailing: Text(
            trailing,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: SiftixColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
