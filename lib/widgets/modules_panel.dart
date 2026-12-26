import 'dart:async';

import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
import '../screens/app_control_screen.dart';
import '../screens/deduplicator_screen.dart';
import '../screens/large_files_screen.dart';
import '../screens/media_squeeze_screen.dart';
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
  List<Map<String, dynamic>> _safItems = [];
  final Set<String> _selectedPaths = {};
  final Set<String> _selectedSafUris = {};
  final GlobalKey _resultsKey = GlobalKey();
  Timer? _snackTimer;
  bool _capsExpanded = true;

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

  @override
  void dispose() {
    _snackTimer?.cancel();
    super.dispose();
  }

  List<String> get _activeExclusions => widget.controller.exclusions
      .where((e) => e.enabled)
      .map((e) => e.pathPrefix)
      .toList();

  Future<void> _refreshCapabilities() async {
    final res = await _bridge.getCapabilities();
    if (!mounted || !res.supported) return;
    setState(() {
      _caps = res.data;
      final c = res.data;
      if (c.hasMediaPermission &&
          c.hasNotificationPermission &&
          c.hasUsageAccess &&
          (c.shizukuPermissionGranted || !c.shizukuInstalled)) {
        _capsExpanded = false;
      }
    });
  }

  Future<void> _trimAllCaches() async {
    if (_runningOneTap || _runningModule != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixColors.surface,
        title: const Text(
          'Trim internal app caches?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Runs Android\'s pm trim-caches 99999G command through Shizuku (no root). '
          '99999G is a free-space target asking Android to trim eligible app caches.\n\n'
          '• Does not normally remove app logins or databases.\n'
          '• May clear temporary offline content (apps may re-download it).\n'
          '• Does not guarantee foreground apps are skipped.',
          style: TextStyle(fontSize: 12.5, color: SiftixColors.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SiftixColors.ink),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Trim Caches'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _runningOneTap = true;
      _statusMessage = 'Trimming internal app caches via Shizuku...';
    });
    final res = await _bridge.trimAllCaches();
    if (!mounted) return;
    final ok = res['ok'] == true;
    final freed = (res['freedBytes'] as num?)?.toInt() ?? 0;
    if (ok) {
      widget.controller.recordReport(
        tool: 'Shizuku Trim Caches',
        itemsAffected: 1,
        bytesFreed: freed,
        summary: '${res['message'] ?? 'Trimmed internal app caches.'}',
      );
    }
    setState(() {
      _runningOneTap = false;
      _statusMessage = ok
          ? 'Trimmed caches — freed ${formatExactBytes(freed)} (no root).'
          : '${res['message'] ?? 'Could not trim caches.'}';
    });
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
    final vols = await _bridge.getVolumes();
    final dups = await _bridge.scanDuplicates(exclusions: _activeExclusions);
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
    final dupBytes = dups.data.fold<int>(
      0,
      (sum, g) => sum + g.sizeBytes * g.safeAutoSelectPaths().length,
    );
    final total = junkBytes + corpseBytes + cacheBytes + dupBytes;

    // Populate HomeScreen and Queue tab with real live device data!
    if (vols.data.isNotEmpty) {
      widget.controller.syncWithLiveDevice(
        volumes: vols.data,
        junkItems: junkItems,
        corpseFolders: corpses,
        appCaches: caches,
        duplicateGroups: dups.data,
      );
      _bridge.refreshWidget();
    }

    // Also keep native scheduler synced with user's live exclusions & custom rules.
    _bridge.syncSchedulerConfig(
      exclusions: _activeExclusions,
      customRules: widget.controller.customRules,
    );

    // Auto-select only safe junk items by default.
    for (final item in junkItems) {
      if ((item['safe'] as bool?) == true) {
        final p = item['path'] as String?;
        if (p != null && p.isNotEmpty) _selectedPaths.add(p);
      }
    }

    setState(() {
      _volumes = vols.data;
      _duplicates = dups.data;
      _systemJunk = junkItems;
      _corpseFolders = corpses;
      _appCaches = caches;
      _runningOneTap = false;
      _statusMessage =
          'One-Tap synced ${formatExactBytes(total)} (${junkItems.length} junk, ${corpses.length} leftovers, ${caches.length} caches, ${dups.data.length} dup groups${res.shizukuUsed ? ", Shizuku active" : ""}) to Home & Queue.';
    });
    _notifyResultsReady(
      'Found ${junkItems.length + corpses.length + caches.length + dups.data.length} item(s) (${formatExactBytes(total)})',
    );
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
        if (vols.supported) {
          _notifyResultsReady(
            'Storage Analyzer ready (${vols.data.length} volume, ${dirs.data.length} entries)',
          );
        }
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
        if (res.supported && res.data.isNotEmpty) {
          _notifyResultsReady('Found ${res.data.length} app cache entries');
        }
      case CleanerModuleType.deduplicator:
        if (!mounted) break;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DeduplicatorScreen(
              controller: widget.controller,
              bridge: _bridge,
            ),
          ),
        );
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
        if (res.supported && res.data.isNotEmpty) {
          _notifyResultsReady('Found ${res.data.length} orphaned folder(s)');
        }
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
        if (res.supported) {
          _notifyResultsReady('Found ${res.data.length} system junk match(es)');
        }
      case CleanerModuleType.mediaSqueeze:
        if (!mounted) break;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MediaSqueezeScreen(
              controller: widget.controller,
              bridge: _bridge,
            ),
          ),
        );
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
    final targets = _selectedPaths.toList()..sort();
    final hasAndroidRestricted = targets.any(
      (p) => p.contains('/Android/data/') || p.contains('/Android/obb/'),
    );
    final previewLines = targets.take(6).map((p) => '• $p').join('\n');
    final extraCount = targets.length > 6 ? '\n…and ${targets.length - 6} more' : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixColors.surface,
        title: Text('Permanently delete ${targets.length} item(s)?',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: SingleChildScrollView(
          child: Text(
            '${hasAndroidRestricted ? "⚠ Includes Android/data or Android/obb paths (Shizuku deletion is PERMANENT and cannot use Android Trash). Installed apps' non-cache data is blocked automatically.\n\n" : ""}'
            'Protected Paths and symlinks are always skipped. Selected paths:\n'
            '$previewLines$extraCount',
            style: const TextStyle(
                fontSize: 12, color: SiftixColors.inkSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SiftixColors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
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

  Future<void> _scanSafUri(String uri) async {
    setState(() => _statusMessage = 'Scanning SAF folder...');
    final res = await _bridge.scanSafFolder(
      treeUri: uri,
      exclusions: _activeExclusions,
    );
    if (!mounted) return;
    setState(() {
      _safItems = res.data;
      _statusMessage = 'Found ${res.data.length} file(s) inside granted SAF folder.';
    });
  }

  Future<void> _trashSelectedMedia() async {
    final media = _selectedPaths.where(isMediaFilePath).toList();
    if (media.isEmpty) {
      setState(() => _statusMessage = 'No media files among selected items.');
      return;
    }
    final ok = await _bridge.trashMediaByPaths(media);
    if (!mounted) return;
    if (ok) {
      widget.controller.recordReport(
        tool: 'Trash',
        itemsAffected: media.length,
        bytesFreed: 0,
        summary: 'Moved ${media.length} media file(s) to Android Trash',
      );
      setState(() {
        _selectedPaths.removeAll(media);
        _systemJunk.removeWhere((e) => media.contains(e['path']));
        _statusMessage = 'Moved ${media.length} file(s) to Trash (30-day recovery).';
      });
    } else {
      setState(() => _statusMessage = 'Trash cancelled or unsupported.');
    }
  }

  void _notifyResultsReady(String message) {
    if (!mounted || widget.controller.activeTab != 1) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    _snackTimer?.cancel();
    messenger.clearSnackBars();
    final controller = messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SiftixColors.ink,
        duration: const Duration(seconds: 4),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 92),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(
          message,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: Colors.white),
        ),
        action: SnackBarAction(
          label: 'View',
          textColor: SiftixColors.orange,
          onPressed: () {
            _snackTimer?.cancel();
            final ctx = _resultsKey.currentContext;
            if (ctx != null) {
              Scrollable.ensureVisible(
                ctx,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          },
        ),
      ),
    );
    // Guarantee informational scan SnackBars close even if a11y services hold actions open.
    _snackTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      try {
        controller.close();
      } catch (_) {}
    });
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

  void _toggleSafUri(String uri) {
    setState(() {
      if (_selectedSafUris.contains(uri)) {
        _selectedSafUris.remove(uri);
      } else {
        _selectedSafUris.add(uri);
      }
    });
  }

  Future<void> _confirmAndDeleteSafSelected() async {
    if (_selectedSafUris.isEmpty) return;
    final targets = _safItems
        .where((f) => _selectedSafUris.contains('${f['uri']}'))
        .toList();
    if (targets.isEmpty) return;
    final preview = targets.take(8).map((f) => '• ${f['name']}').join('\n');
    final extra = targets.length > 8 ? '\n…and ${targets.length - 8} more' : '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixColors.surface,
        title: Text(
          'Delete ${targets.length} SAF file(s)?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Selected SAF files will be deleted permanently (cannot use Android Trash):\n\n'
          '$preview$extra',
          style: const TextStyle(fontSize: 12, color: SiftixColors.inkSecondary),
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

    final deleted = <String>[];
    final failed = <String>[];
    for (final f in targets) {
      final uri = '${f['uri']}';
      final name = '${f['name']}';
      final docId = '${f['docId'] ?? name}';
      if (widget.controller.isPathProtected(name) ||
          widget.controller.isPathProtected(docId)) {
        failed.add('$name (protected)');
        continue;
      }
      final ok = await _bridge.deleteSafUri(uri);
      if (ok) {
        deleted.add(uri);
      } else {
        failed.add(name);
      }
    }
    if (!mounted) return;
    setState(() {
      _safItems.removeWhere((e) => deleted.contains('${e['uri']}'));
      _selectedSafUris.removeAll(deleted);
      _statusMessage = failed.isEmpty
          ? 'Deleted ${deleted.length} file(s) via SAF.'
          : 'Deleted ${deleted.length}, failed ${failed.length}: ${failed.take(3).join(", ")}';
    });
  }

  String _shizukuLabel(DeviceCapabilities c) {
    if (!c.shizukuInstalled) return 'Shizuku: Not installed';
    if (!c.shizukuRunning) return 'Shizuku: Installed (stopped)';
    if (!c.shizukuPermissionGranted) return 'Shizuku: Running — Authorize';
    if (c.shizukuServiceBound) return 'Shizuku: Connected (no root)';
    return 'Shizuku: Authorized (no root)';
  }

  @override
  Widget build(BuildContext context) {
    final caps = _caps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Access & Diagnostics Card (clearly separated from Cleaning Tools)
        if (caps != null) ...[
          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              'Access & diagnostics',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: SiftixColors.muted,
              ),
            ),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: SiftixColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SiftixColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => setState(() => _capsExpanded = !_capsExpanded),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Android ${caps.release} · ${_shizukuLabel(caps)}',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: SiftixColors.ink),
                        ),
                      ),
                      Icon(
                        _capsExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: SiftixColors.muted,
                      ),
                    ],
                  ),
                ),
                if (_capsExpanded) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (!caps.hasMediaPermission ||
                        !caps.hasNotificationPermission)
                      ActionChip(
                        label: const Text('Grant Permissions',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () async {
                          await _bridge.requestRuntimePermissions();
                          await _refreshCapabilities();
                        },
                      ),
                    if (caps.shizukuRunning && !caps.shizukuPermissionGranted)
                      ActionChip(
                        label: const Text('Authorize Shizuku',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () async {
                          await _bridge.requestShizukuPermission();
                          await _refreshCapabilities();
                        },
                      ),
                    if (caps.shizukuInstalled && !caps.shizukuRunning)
                      ActionChip(
                        label: const Text('Shizuku: Stopped',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () {
                          const msg =
                              'Open the Shizuku app and start it (Wireless Debugging) to unlock Android/data caches & Trim Caches.';
                          setState(() => _statusMessage = msg);
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              backgroundColor: SiftixColors.ink,
                              margin: const EdgeInsets.fromLTRB(20, 0, 20, 92),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              content: const Text(
                                msg,
                                style: TextStyle(
                                    fontSize: 12, color: Colors.white),
                              ),
                            ),
                          );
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
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: SiftixColors.surface,
                            title: const Text(
                              'Optional Accessibility Helper',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                            content: const Text(
                              'This optional helper only taps "Storage" and "Clear cache" '
                              'when you manually trigger it. It never reads or sends screen text.\n\n'
                              'Note: Prefer Shizuku "Trim Caches" when available. Accessibility '
                              'services are intended primarily for accessibility tools and require '
                              'special justification for Google Play submissions.',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: SiftixColors.inkSecondary),
                            ),
                            actions: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                        backgroundColor: SiftixColors.ink),
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Open Settings'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                        if (ok == true) {
                          _bridge.openAccessibilitySettings();
                        }
                      },
                    ),
                    ...caps.safUris.map((uri) => ActionChip(
                          label: const Text('Scan SAF',
                              style: TextStyle(fontSize: 11)),
                          onPressed: () => _scanSafUri(uri),
                        )),
                  ],
                ),
                ],
              ],
            ),
          ),
        ],

        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 6),
          child: Row(
            children: [
              Text(
                'Quick tools',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SiftixColors.muted,
                ),
              ),
              SizedBox(width: 6),
              Text(
                '· 9 tools',
                style: TextStyle(
                  fontSize: 11,
                  color: SiftixColors.mutedLight,
                ),
              ),
            ],
          ),
        ),
        // One-Tap Sweep + Silent Shizuku Cache Trim (100% free, no root)
        Row(
          children: [
            Expanded(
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
                label:
                    Text(_runningOneTap ? 'Working...' : 'One-Tap Sweep'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: SiftixColors.ink,
                side: const BorderSide(color: SiftixColors.border),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SiftixRadii.pill),
                ),
              ),
              onPressed: _runningOneTap ? null : _trimAllCaches,
              icon: const Icon(Icons.cleaning_services_rounded, size: 16),
              label: const Text('Trim Caches', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Quick Tools 3-Column Grid (zero clipping, all formerly Pro tools free!)
        GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _QuickToolTile(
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
            _QuickToolTile(
              icon: Icons.tune_rounded,
              label: 'AppControl',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AppControlScreen(bridge: _bridge),
                ),
              ),
            ),
            _QuickToolTile(
              icon: Icons.video_file_outlined,
              label: 'Large Files',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LargeFilesScreen(
                    controller: widget.controller,
                    bridge: _bridge,
                  ),
                ),
              ),
            ),
            _QuickToolTile(
              icon: Icons.rule_rounded,
              label: 'Rules',
              onTap: () => showCustomRulesSheet(context, widget.controller),
            ),
            _QuickToolTile(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'App Media',
              onTap: _scanMessengerJunk,
            ),
            _QuickToolTile(
              icon: Icons.photo_library_outlined,
              label: 'Similar',
              onTap: _scanSimilarPhotos,
            ),
            _QuickToolTile(
              icon: Icons.history_rounded,
              label: 'Reports',
              onTap: () => showReportsSheet(context, widget.controller),
            ),
            _QuickToolTile(
              icon: Icons.download_rounded,
              label: 'Export',
              onTap: _exportBackup,
            ),
            _QuickToolTile(
              icon: Icons.upload_rounded,
              label: 'Import',
              onTap: _importBackup,
            ),
          ],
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
            child: Row(
              children: [
                if (_selectedPaths.any(isMediaFilePath)) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _trashSelectedMedia,
                      icon: const Icon(Icons.restore_from_trash_rounded,
                          size: 17),
                      label: const Text('Trash Media'),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: SiftixColors.orange,
                    ),
                    onPressed: _confirmAndDeleteSelected,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text('Delete (${_selectedPaths.length})'),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 6),
          child: Row(
            children: [
              Text(
                'Cleaning modules',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SiftixColors.muted,
                ),
              ),
              SizedBox(width: 6),
              Text(
                '· 6 core modules',
                style: TextStyle(
                  fontSize: 11,
                  color: SiftixColors.mutedLight,
                ),
              ),
            ],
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

        // Live Native Results Cards (scroll anchor for View SnackBar action)
        SizedBox(key: _resultsKey, height: 4),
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
          if (caps != null && !caps.hasMediaPermission)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SiftixColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SiftixColors.orange),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Media permission required to count photos, videos, audio, and documents.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: SiftixColors.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: () async {
                      await _bridge.requestRuntimePermissions();
                      await _refreshCapabilities();
                      await _runModule(CleanerModuleType.storageAnalyzer);
                    },
                    child: const Text('Grant', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            )
          else
            ..._breakdown.map((b) {
              final restrictedNonMedia = caps != null &&
                  !caps.hasAllFilesAccess &&
                  caps.scopedStorageActive &&
                  b.count == 0 &&
                  (b.category == 'Documents' ||
                      b.category == 'APKs' ||
                      b.category == 'Other Files');
              return _SimpleResultRow(
                title: b.category,
                subtitle: restrictedNonMedia
                    ? 'Needs All-Files Access to inspect'
                    : '${b.count} files',
                trailing: restrictedNonMedia
                    ? 'Restricted'
                    : formatExactBytes(b.totalBytes),
              );
            }),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Top App Caches',
                  style: Theme.of(context).textTheme.titleMedium),
              if (caps?.accessibilityEnabled == true)
                TextButton(
                  onPressed: () {
                    final pkgs = _appCaches
                        .take(10)
                        .map((a) => a.packageName)
                        .toList();
                    _bridge.armBatchClearCache(pkgs);
                  },
                  child: const Text('Batch Clear (ACS)',
                      style: TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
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
            final source = '${f['source'] ?? 'standard'}';
            final confidence = source == 'shizuku'
                ? 'Uninstalled package · verify before deleting'
                : 'Possible leftover · manual review required';
            return _SimpleResultRow(
              title: '${f['name']}',
              subtitle: '$confidence · ${relativeStoragePath(p, folderOnly: true)}',
              trailing:
                  formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              selected: _selectedPaths.contains(p),
              onTap: () => _togglePath(p),
            );
          }),
        ],
        if (_safItems.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('SAF Folder Files',
                  style: Theme.of(context).textTheme.titleMedium),
              if (_selectedSafUris.isNotEmpty)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: SiftixColors.orange,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: _confirmAndDeleteSafSelected,
                  icon: const Icon(Icons.delete_outline_rounded, size: 15),
                  label: Text('Delete (${_selectedSafUris.length})',
                      style: const TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ..._safItems.take(20).map((f) {
            final uri = '${f['uri']}';
            return _SimpleResultRow(
              title: '${f['name']}',
              subtitle: '${f['mimeType'] ?? ''}',
              trailing:
                  formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              selected: _selectedSafUris.contains(uri),
              onTap: () => _toggleSafUri(uri),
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
            final isSafe = (f['safe'] as bool?) == true;
            return _SimpleResultRow(
              title: middleEllipsisFilename('${f['name']}'),
              subtitle:
                  '${f['rule']}${isSafe ? ' · safe rule' : ' · review'} · ${relativeStoragePath(p, folderOnly: true)}',
              trailing:
                  formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              selected: _selectedPaths.contains(p),
              onTap: () => _togglePath(p),
            );
          }),
        ],
        const SizedBox(height: 112),
      ],
    );
  }
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: SiftixColors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: SiftixColors.ink),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: SiftixColors.ink,
                ),
              ),
            ],
          ),
        ),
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
