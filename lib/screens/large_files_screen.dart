import 'dart:io';

import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/tuya_motion.dart';

enum _LargeFilter { all, videos, photos }

enum _LargeSort { largest, smallest, name }

class LargeFilesScreen extends StatefulWidget {
  const LargeFilesScreen({
    super.key,
    required this.controller,
    required this.bridge,
  });

  final CleanerController controller;
  final NativeStorageBridge bridge;

  @override
  State<LargeFilesScreen> createState() => _LargeFilesScreenState();
}

class _LargeFilesScreenState extends State<LargeFilesScreen>
    with WidgetsBindingObserver {
  List<MediaCandidate> _items = const [];
  final Set<String> _selected = {};
  _LargeFilter _filter = _LargeFilter.all;
  _LargeSort _sort = _LargeSort.largest;
  bool _loading = true;
  bool _needsMediaPerm = false;
  bool _unsupported = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _needsMediaPerm) {
      _load();
    }
  }

  List<String> get _exclusions => widget.controller.exclusions
      .where((e) => e.enabled)
      .map((e) => e.pathPrefix)
      .toList();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _selected.clear();
      _status = null;
    });

    final caps = await widget.bridge.getCapabilities();
    if (!mounted) return;
    if (!caps.supported) {
      setState(() {
        _loading = false;
        _unsupported = true;
        _items = const [];
      });
      return;
    }
    if (!caps.data.hasMediaPermission) {
      setState(() {
        _loading = false;
        _needsMediaPerm = true;
        _items = const [];
      });
      return;
    }
    _needsMediaPerm = false;
    _unsupported = false;

    final videosRes = await widget.bridge.listLargeVideos(
      minSizeBytes: 5 * 1024 * 1024,
      exclusions: _exclusions,
    );
    final imagesRes = await widget.bridge.listLargeImages(
      minSizeBytes: 1024 * 1024,
      exclusions: _exclusions,
    );
    if (!mounted) return;

    final combined = <MediaCandidate>[
      ...videosRes.data,
      ...imagesRes.data
          .map(MediaCandidate.fromMap)
          .where((c) => c.path.isNotEmpty),
    ].where((c) => !widget.controller.isPathProtected(c.path)).toList();

    setState(() {
      _items = combined;
      _loading = false;
    });
  }

  List<MediaCandidate> get _filtered {
    final list = _items.where((item) {
      switch (_filter) {
        case _LargeFilter.all:
          return true;
        case _LargeFilter.videos:
          return item.isVideo;
        case _LargeFilter.photos:
          return !item.isVideo;
      }
    }).toList();

    list.sort((a, b) {
      switch (_sort) {
        case _LargeSort.largest:
          return b.sizeBytes.compareTo(a.sizeBytes);
        case _LargeSort.smallest:
          return a.sizeBytes.compareTo(b.sizeBytes);
        case _LargeSort.name:
          return _basename(a.path)
              .toLowerCase()
              .compareTo(_basename(b.path).toLowerCase());
      }
    });
    return list;
  }

  String _basename(String path) {
    final parts = path.split(RegExp(r'[/\\]'));
    return parts.isEmpty ? path : parts.last;
  }

  String _fmtBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  int get _selectedBytes => _items
      .where((i) => _selected.contains(i.path))
      .fold(0, (sum, i) => sum + i.sizeBytes);

  Future<void> _trashSelected() async {
    if (_selected.isEmpty) return;
    final count = _selected.length;
    final bytes = _selectedBytes;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Move $count item${count == 1 ? '' : 's'} to Trash?',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Android will ask to move ${_fmtBytes(bytes)} to Trash so you can restore them if needed.\n\nProtected folders remain untouched.',
          style: const TextStyle(fontSize: 13, color: SiftixColors.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SiftixColors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final safePaths = _selected
        .where((p) => !widget.controller.isPathProtected(p))
        .toList();
    if (safePaths.isEmpty) {
      setState(() => _status = 'Selected items are protected.');
      return;
    }

    final ok = await widget.bridge.trashMediaByPaths(safePaths);
    if (!mounted) return;
    if (ok) {
      widget.controller.recordReport(
        tool: 'Large Files',
        itemsAffected: safePaths.length,
        bytesFreed: bytes,
        summary: 'Moved ${safePaths.length} item(s) to Trash (${_fmtBytes(bytes)})',
      );
      setState(() {
        _status = 'Moved ${safePaths.length} item(s) to Trash (${_fmtBytes(bytes)}).';
      });
      await _load();
    } else {
      setState(() => _status = 'Cancelled — nothing removed.');
    }
  }

  void _showDetails(MediaCandidate item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          _basename(item.path),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Type: ${item.isVideo ? 'Video' : 'Photo'}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Size: ${_fmtBytes(item.sizeBytes)}',
              style: const TextStyle(
                fontSize: 13,
                fontFeatures: SiftixTheme.tabularNumbers,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Path',
              style: TextStyle(fontSize: 11.5, color: SiftixColors.muted),
            ),
            const SizedBox(height: 2),
            SelectableText(
              item.path,
              style: const TextStyle(
                fontSize: 12,
                color: SiftixColors.inkSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filtered;

    return Scaffold(
      backgroundColor: SiftixColors.canvas,
      appBar: AppBar(
        backgroundColor: SiftixColors.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Large Files',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: [
          PopupMenuButton<_LargeSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort_rounded, color: SiftixColors.ink),
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _LargeSort.largest,
                child: Text('Largest first'),
              ),
              PopupMenuItem(
                value: _LargeSort.smallest,
                child: Text('Smallest first'),
              ),
              PopupMenuItem(
                value: _LargeSort.name,
                child: Text('Name (A–Z)'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter chips
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Row(
              children: [
                _chip('All', _LargeFilter.all),
                const SizedBox(width: 8),
                _chip('Videos', _LargeFilter.videos),
                const SizedBox(width: 8),
                _chip('Photos', _LargeFilter.photos),
                const Spacer(),
                if (!_loading && !_needsMediaPerm && !_unsupported)
                  Text(
                    '${visible.length} found',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SiftixColors.muted,
                      fontFeatures: SiftixTheme.tabularNumbers,
                    ),
                  ),
              ],
            ),
          ),

          if (_status != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SiftixColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: SiftixColors.border),
                ),
                child: Text(
                  _status!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: SiftixColors.inkSecondary,
                  ),
                ),
              ),
            ),

          Expanded(
            child: _loading
                ? ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: 6,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, _) =>
                        const TuyaShimmerSkeleton(height: 74, radius: 18),
                  )
                : _unsupported
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: TuyaEmptyState(
                          icon: Icons.phone_android_rounded,
                          title: 'Android device required',
                          subtitle:
                              'Large Files scanning runs natively on Android builds.',
                        ),
                      )
                    : _needsMediaPerm
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: TuyaEmptyState(
                              icon: Icons.photo_library_outlined,
                              iconBg: SiftixColors.orangeSoft,
                              iconColor: SiftixColors.orange,
                              title: 'Media Access Needed',
                              subtitle:
                                  'Allow media permission to find videos over 5 MB and photos over 1 MB.',
                              actionLabel: 'Grant Media Permission',
                              onAction: () async {
                                await widget.bridge.requestRuntimePermissions();
                                await _load();
                              },
                            ),
                          )
                        : visible.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: TuyaEmptyState(
                                  icon: Icons.check_circle_outline_rounded,
                                  iconBg: SiftixColors.greenSoft,
                                  iconColor: SiftixColors.green,
                                  title: 'No large files found',
                                  subtitle:
                                      'Nothing exceeded 5 MB (videos) or 1 MB (photos).',
                                ),
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 110),
                                itemCount: visible.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, i) {
                                  final item = visible[i];
                                  final selected =
                                      _selected.contains(item.path);
                                  return Material(
                                    color: SiftixColors.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: () => setState(() {
                                        if (selected) {
                                          _selected.remove(item.path);
                                        } else {
                                          _selected.add(item.path);
                                        }
                                      }),
                                      onLongPress: () => _showDetails(item),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Row(
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: item.isVideo
                                                  ? Container(
                                                      width: 42,
                                                      height: 42,
                                                      color:
                                                          SiftixColors.blueSoft,
                                                      child: const Icon(
                                                        Icons.videocam_rounded,
                                                        color:
                                                            SiftixColors.blue,
                                                        size: 20,
                                                      ),
                                                    )
                                                  : Image.file(
                                                      File(item.path),
                                                      width: 42,
                                                      height: 42,
                                                      cacheWidth: 112,
                                                      fit: BoxFit.cover,
                                                      errorBuilder:
                                                          (_, _, _) =>
                                                              Container(
                                                        width: 42,
                                                        height: 42,
                                                        color: SiftixColors
                                                            .orangeSoft,
                                                        child: const Icon(
                                                          Icons.image_rounded,
                                                          color: SiftixColors
                                                              .orange,
                                                          size: 20,
                                                        ),
                                                      ),
                                                    ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    middleEllipsisFilename(
                                                      _basename(item.path),
                                                      maxChars: 17,
                                                    ),
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: SiftixColors.ink,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${_fmtBytes(item.sizeBytes)} · ${relativeStoragePath(item.path, folderOnly: true)}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: SiftixColors.muted,
                                                      fontFeatures: SiftixTheme
                                                          .tabularNumbers,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'File details',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 34,
                                                minHeight: 34,
                                              ),
                                              icon: const Icon(
                                                Icons.info_outline_rounded,
                                                size: 18,
                                                color: SiftixColors.muted,
                                              ),
                                              onPressed: () =>
                                                  _showDetails(item),
                                            ),
                                            Checkbox(
                                              value: selected,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                              activeColor: SiftixColors.orange,
                                              onChanged: (_) => setState(() {
                                                if (selected) {
                                                  _selected.remove(item.path);
                                                } else {
                                                  _selected.add(item.path);
                                                }
                                              }),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
          ),
        ],
      ),
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _trashSelected,
                    style: FilledButton.styleFrom(
                      backgroundColor: SiftixColors.orange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(SiftixRadii.pill),
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                    label: Text(
                      'Move ${_selected.length} to Trash (${_fmtBytes(_selectedBytes)})',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFeatures: SiftixTheme.tabularNumbers,
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _chip(String label, _LargeFilter value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: SiftixColors.ink,
      backgroundColor: SiftixColors.surface,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : SiftixColors.inkSecondary,
      ),
      side: BorderSide(
        color: selected ? SiftixColors.ink : SiftixColors.border,
      ),
      showCheckmark: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SiftixRadii.pill),
      ),
    );
  }
}
