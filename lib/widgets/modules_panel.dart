import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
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
  String? _statusMessage;
  bool _needsUsageAccess = false;

  List<StorageVolumeInfo> _volumes = const [];
  List<MediaBreakdownItem> _breakdown = const [];
  List<AppCacheEntry> _appCaches = const [];
  List<DuplicateGroup> _duplicates = const [];
  List<Map<String, dynamic>> _corpseFolders = const [];
  List<Map<String, dynamic>> _systemJunk = const [];

  @override
  void initState() {
    super.initState();
    _bridge = widget.bridge ?? NativeStorageBridge();
  }

  List<String> get _activeExclusions => widget.controller.exclusions
      .where((e) => e.enabled)
      .map((e) => e.pathPrefix)
      .toList();

  Future<void> _runModule(CleanerModuleType module) async {
    if (_runningModule != null) return;
    setState(() {
      _runningModule = module;
      _statusMessage = null;
      _needsUsageAccess = false;
    });

    switch (module) {
      case CleanerModuleType.storageAnalyzer:
        final vols = await _bridge.getVolumes();
        final media = await _bridge.getStorageBreakdown();
        if (!mounted) return;
        setState(() {
          _volumes = vols.data;
          _breakdown = media.data;
          _statusMessage = vols.supported
              ? 'Read ${vols.data.length} volume(s) & ${media.data.length} media categories.'
              : vols.message;
        });
      case CleanerModuleType.appCleaner:
        final res = await _bridge.scanAppCaches();
        if (!mounted) return;
        setState(() {
          _appCaches = res.data;
          _needsUsageAccess = res.needsPermission;
          _statusMessage = res.message ??
              (res.supported
                  ? 'Found ${res.data.length} app(s) with measurable cache.'
                  : 'Run on Android device to inspect live app caches.');
        });
      case CleanerModuleType.deduplicator:
        final res = await _bridge.scanDuplicates(exclusions: _activeExclusions);
        if (!mounted) return;
        setState(() {
          _duplicates = res.data;
          _statusMessage = res.supported
              ? 'Found ${res.data.length} exact duplicate group(s).'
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
        final res = await _bridge.scanSystemJunk(exclusions: _activeExclusions);
        if (!mounted) return;
        setState(() {
          _systemJunk = res.data;
          _statusMessage = res.supported
              ? 'Found ${res.data.length} temp/log/.thumbnails/APK match(es).'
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

  Future<void> _showSqueezeDialog() async {
    final pathCtrl = TextEditingController();
    var useWebP = true;
    var quality = 78.0;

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
                    decoration: const InputDecoration(
                      labelText: 'Image path on device',
                      hintText: '/storage/emulated/0/DCIM/Camera/photo.jpg',
                    ),
                  ),
                  const SizedBox(height: 12),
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
                    value: useWebP,
                    activeThumbColor: SiftixColors.ink,
                    title: const Text('Output WebP', style: TextStyle(fontSize: 13)),
                    onChanged: (v) => setDialogState(() => useWebP = v),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: SiftixColors.ink),
                  onPressed: () async {
                    final path = pathCtrl.text.trim();
                    Navigator.pop(dialogCtx);
                    if (path.isEmpty) return;
                    final res = await _bridge.squeezeImage(
                      path: path,
                      quality: quality.round(),
                      useWebP: useWebP,
                    );
                    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                        child: Icon(module.icon, color: SiftixColors.ink, size: 20),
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

        // Live Native Results Cards (rendered only when populated)
        if (_volumes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Volumes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._volumes.map((v) => _SimpleResultRow(
                title: '${v.name}${v.isRemovable ? ' (SD)' : ''}',
                subtitle: '${formatExactBytes(v.usedBytes)} / ${formatExactBytes(v.totalBytes)}',
                trailing: '${formatExactBytes(v.freeBytes)} free',
              )),
        ],
        if (_breakdown.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Media Breakdown', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._breakdown.map((b) => _SimpleResultRow(
                title: b.category,
                subtitle: '${b.count} files',
                trailing: formatExactBytes(b.totalBytes),
              )),
        ],
        if (_appCaches.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Top App Caches', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._appCaches.take(10).map((a) => _SimpleResultRow(
                title: a.appLabel,
                subtitle: a.packageName,
                trailing: formatExactBytes(a.cacheBytes),
                onTap: () => _bridge.openAppSettings(a.packageName),
              )),
        ],
        if (_duplicates.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Duplicate Groups', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._duplicates.take(10).map((g) => _SimpleResultRow(
                title: '${g.paths.length} copies (${g.hash})',
                subtitle: g.paths.first,
                trailing: '${formatExactBytes(g.reclaimableBytes)} savable',
              )),
        ],
        if (_corpseFolders.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Orphaned Folders', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._corpseFolders.take(10).map((f) => _SimpleResultRow(
                title: '${f['name']}',
                subtitle: '${f['path']}',
                trailing: formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              )),
        ],
        if (_systemJunk.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('System Junk Matches', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ..._systemJunk.take(10).map((f) => _SimpleResultRow(
                title: '${f['name']}',
                subtitle: '${f['rule']} · ${f['path']}',
                trailing: formatExactBytes((f['sizeBytes'] as num?)?.toInt() ?? 0),
              )),
        ],
      ],
    );
  }
}

class _SimpleResultRow extends StatelessWidget {
  const _SimpleResultRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: SiftixColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SiftixColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          dense: true,
          onTap: onTap,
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
