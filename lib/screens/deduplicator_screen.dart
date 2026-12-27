import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/cleanup_result_sheet.dart';
import '../widgets/file_preview_sheet.dart';
import '../widgets/removal_review_dialog.dart';

class DeduplicatorScreen extends StatefulWidget {
  const DeduplicatorScreen({
    super.key,
    required this.controller,
    required this.bridge,
  });

  final CleanerController controller;
  final NativeStorageBridge bridge;

  @override
  State<DeduplicatorScreen> createState() => _DeduplicatorScreenState();
}

class _DeduplicatorScreenState extends State<DeduplicatorScreen> {
  List<DuplicateGroup> _groups = const [];
  final Set<String> _selected = {};
  bool _similarMode = false;
  int _maxDistance = 6;
  bool _loading = true;
  bool _needsMediaPerm = false;
  bool _cancelling = false;
  bool _actionInProgress = false;
  int _scanToken = 0;
  String _policy = 'keep_oldest';
  final TextEditingController _preferredCtrl = TextEditingController();
  String? _status;

  DuplicateProgress _progress = const DuplicateProgress(stage: 'discovering');
  StreamSubscription<DuplicateProgress>? _progressSub;
  Timer? _elapsedTimer;
  int _elapsedSec = 0;

  @override
  void initState() {
    super.initState();
    try {
      _progressSub = widget.bridge.dedupProgressStream.listen(
        (event) {
          if (!mounted || !_loading) return;
          setState(() => _progress = event);
        },
        onError: (_) {
          // Graceful fallback when EventChannel is absent in tests
        },
      );
    } catch (_) {}
    _scan();
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _progressSub?.cancel();
    if (_loading) {
      widget.bridge.cancelDuplicateScan();
    }
    _preferredCtrl.dispose();
    super.dispose();
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedSec = 0;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_loading) return;
      setState(() => _elapsedSec++);
    });
  }

  void _stopElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  List<String> get _exclusions =>
      widget.controller.exclusionsFor('deduplicator');

  Future<void> _cancelScan() async {
    if (!_loading || _cancelling) return;
    setState(() {
      _cancelling = true;
      _progress = const DuplicateProgress(stage: 'cancelled', cancelled: true);
    });
    await widget.bridge.cancelDuplicateScan();
    _stopElapsedTimer();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _cancelling = false;
      _status = 'Scan cancelled. Tap refresh to run again.';
    });
  }

  Future<void> _scan() async {
    final token = ++_scanToken;
    setState(() {
      _loading = true;
      _cancelling = false;
      _selected.clear();
      _status = null;
      _progress = const DuplicateProgress(stage: 'discovering');
    });
    _startElapsedTimer();

    final caps = await widget.bridge.getCapabilities();
    if (!mounted || token != _scanToken) return;
    if (caps.supported && !caps.data.hasMediaPermission) {
      _stopElapsedTimer();
      setState(() {
        _groups = const [];
        _loading = false;
        _needsMediaPerm = true;
        _status = 'Access needed - grant media permission to scan duplicates.';
      });
      return;
    }
    _needsMediaPerm = false;
    final res = _similarMode
        ? await widget.bridge.scanSimilarPhotos(
            exclusions: _exclusions,
            maxDistance: _maxDistance,
          )
        : await widget.bridge.scanDuplicates(exclusions: _exclusions);
    if (!mounted || token != _scanToken) return;
    _stopElapsedTimer();
    if (_cancelling || _progress.cancelled) {
      setState(() {
        _loading = false;
        _cancelling = false;
        _status = 'Scan cancelled. Tap refresh to run again.';
      });
      return;
    }
    _groups = res.data;
    if (!_similarMode) _applyPolicy();
    setState(() {
      _loading = false;
      if (!res.supported) {
        _status = 'Duplicate scanning runs on Android devices.';
      } else if (res.data.isEmpty) {
        _status = _similarMode
            ? 'No similar photo groups found.'
            : 'No exact duplicates found.';
      } else {
        final unit = res.data.length == 1 ? 'group' : 'groups';
        final capNote = res.data.length >= 40
            ? ' Showing first 40 groups; clean or review these to reveal more.'
            : '';
        _status =
            'Scan complete - ${res.data.length} $unit ready for review.$capNote';
      }
    });
  }

  void _applyPolicy() {
    _selected.clear();
    for (final g in _groups) {
      _selected.addAll(
        g.safeAutoSelectPaths(
          policy: _policy,
          preferredFolder: _preferredCtrl.text,
        ),
      );
    }
    setState(() {});
  }

  void _toggleFile(DuplicateGroup group, String path) {
    final currentlySelected = _selected.contains(path);
    if (!currentlySelected) {
      // Hard invariant: never allow selecting all copies in an exact group.
      final selectedInGroup = group.paths.where(_selected.contains).length;
      if (!group.isSimilar && selectedInGroup + 1 >= group.paths.length) {
        setState(() => _status = 'Safety guard: must keep at least 1 copy.');
        return;
      }
      setState(() => _selected.add(path));
    } else {
      setState(() => _selected.remove(path));
    }
  }

  Map<String, Map<String, int>> _collectExpectedMeta(List<String> targets) {
    final meta = <String, Map<String, int>>{};
    final targetSet = targets.toSet();
    for (final g in _groups) {
      for (final entry in g.fileMeta.entries) {
        if (targetSet.contains(entry.key)) {
          meta[entry.key] = entry.value;
        }
      }
    }
    return meta;
  }

  Future<void> _removeSelected({required bool useTrash}) async {
    if (_selected.isEmpty || _actionInProgress) return;
    setState(() => _actionInProgress = true);
    final targets = _selected.toList();
    if (useTrash) {
      final reviewItems = targets.map((path) {
        final meta =
            _collectExpectedMeta([path])[path] ?? const <String, int>{};
        final size = meta['sizeBytes'] ?? 0;
        return RemovalReviewItem(
          path: path,
          sizeBytes: size,
          isVideo: _isVideoPath(path),
          detail: 'Selected duplicate · ${formatExactBytes(size)}',
        );
      }).toList();
      final confirmed = await showRemovalReviewDialog(
        context,
        title: 'Review before moving to Trash',
        description: 'Android will ask to move these selected duplicates to Trash. Copies marked KEEP stay in place.',
        items: reviewItems,
        bridge: widget.bridge,
        confirmLabel: 'Review and continue',
        destructive: false,
      );
      if (!mounted || !confirmed) {
        if (mounted) setState(() => _actionInProgress = false);
        return;
      }
      final res = await widget.bridge.trashMediaByPathsDetailed(
        targets,
        exclusions: _exclusions,
      );
      if (!mounted) return;
      if (res.ok && res.trashedCount > 0) {
        final skippedNote = res.skippedPaths.isNotEmpty
            ? ' · ${res.skippedPaths.length} skipped (not supported by Android Trash)'
            : '';
        final countWord = res.trashedCount == 1 ? 'file' : 'files';
        widget.controller.recordReport(
          tool: 'Deduplicator',
          itemsAffected: res.trashedCount,
          bytesFreed: 0,
          summary:
              'Moved ${res.trashedCount} duplicate $countWord to Android Trash$skippedNote',
        );
        setState(() {
          _status =
              'Moved ${res.trashedCount} $countWord to Android Trash$skippedNote.';
        });
        _scan();
        await showCleanupResultSheet(
          context,
          CleanupOutcome(
            deleted: 0,
            trashed: res.trashedCount,
            skipped: res.skippedPaths.length,
            failed: 0,
            bytesFreed: 0,
          ),
          title: 'Duplicate review result',
        );
      } else {
        setState(
          () => _status = res.skippedPaths.isNotEmpty
              ? 'Trash cancelled or unavailable for ${res.skippedPaths.length} selected files.'
              : 'Trash cancelled or not supported for these files.',
        );
        await showCleanupResultSheet(
          context,
          CleanupOutcome(
            deleted: 0,
            trashed: 0,
            skipped: res.skippedPaths.length,
            failed: res.skippedPaths.isEmpty ? targets.length : 0,
            bytesFreed: 0,
          ),
          title: 'Nothing moved',
        );
      }
      if (mounted) setState(() => _actionInProgress = false);
      return;
    }

    final fileWord = _selected.length == 1 ? 'file' : 'files';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SiftixPalette.of(context).surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete ${_selected.length} $fileWord forever?',
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: ListView(
            children: [
              Text(
                'This cannot be undone. Review every selected file and the copies that will remain.',
                style: TextStyle(
                  fontSize: 13,
                  color: SiftixPalette.of(context).inkSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Selected files (${targets.length})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final path in targets)
                _confirmationFileTile(path, selected: true),
              const SizedBox(height: 8),
              Text(
                'Copies remaining (${_keptCopiesFor(targets).length})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final path in _keptCopiesFor(targets))
                _confirmationFileTile(path, selected: false),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SiftixPalette.of(context).danger,
              foregroundColor: contrastForeground(
                SiftixPalette.of(context).danger,
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      if (mounted) setState(() => _actionInProgress = false);
      return;
    }

    final expectedMeta = _collectExpectedMeta(targets);
    final res = await widget.bridge.deleteFiles(
      paths: targets,
      exclusions: _exclusions,
      expectedMeta: expectedMeta,
    );
    if (!mounted) return;
    widget.controller.recordReport(
      tool: 'Deduplicator',
      itemsAffected: res.deletedCount,
      bytesFreed: res.freedBytes,
      summary:
          'Deleted ${res.deletedCount}; failed ${res.failedPaths.length}; protected ${res.skippedProtected.length}; changed ${res.skippedChanged.length}',
    );
    final changedNote = res.skippedChanged.isNotEmpty
        ? ' · ${res.skippedChanged.length} skipped (changed since scan)'
        : '';
    setState(() {
      _status =
          'Freed ${formatExactBytes(res.freedBytes)} (${res.deletedCount} deleted$changedNote).';
      _actionInProgress = false;
    });
    _scan();
    await showCleanupResultSheet(
      context,
      CleanupOutcome(
        deleted: res.deletedCount,
        trashed: 0,
        skipped: res.skippedProtected.length + res.skippedChanged.length,
        failed: res.failedPaths.length,
        bytesFreed: res.freedBytes,
      ),
      title: 'Duplicate cleanup result',
    );
  }

  List<String> _keptCopiesFor(List<String> targets) => _groups
      .where((group) => group.paths.any(targets.contains))
      .expand((group) => group.paths.where((path) => !targets.contains(path)))
      .toSet()
      .toList();

  Widget _confirmationFileTile(String path, {required bool selected}) {
    DuplicateGroup? group;
    for (final candidate in _groups) {
      if (candidate.paths.contains(path)) {
        group = candidate;
        break;
      }
    }
    final meta = group?.fileMeta[path] ?? const <String, int>{};
    final parts = path.split(RegExp(r'[/\\]')).where((part) => part.isNotEmpty);
    final name = parts.isEmpty ? path : parts.last;
    final extension = name.contains('.')
        ? name.split('.').last.toUpperCase()
        : 'Unknown type';
    final modifiedMs = meta['lastModifiedMs'] ?? 0;
    final modified = modifiedMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(modifiedMs)
              .toLocal()
              .toString()
              .substring(0, 16)
        : 'Date unavailable';
    final size = meta['sizeBytes'] ?? group?.sizeBytes ?? 0;
    return RemovalReviewTile(
      item: RemovalReviewItem(
        path: path,
        name: name,
        detail: '$extension · $modified',
        sizeBytes: size,
        isVideo: _isVideoPath(path),
        keep: !selected,
      ),
      bridge: widget.bridge,
    );
  }

  String _formatElapsed(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _loading) {
          widget.bridge.cancelDuplicateScan();
        }
      },
      child: Scaffold(
        backgroundColor: SiftixPalette.of(context).canvas,
        appBar: AppBar(
          backgroundColor: SiftixPalette.of(context).canvas,
          surfaceTintColor: Colors.transparent,
          title: Text(
            'Deduplicator',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          actions: [
            IconButton(
              tooltip: _loading ? 'Scanning…' : 'Rescan',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loading ? null : _scan,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Exact copies'),
                        selected: !_similarMode,
                        onSelected: (_) {
                          setState(() => _similarMode = false);
                          _scan();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Similar photos'),
                        selected: _similarMode,
                        onSelected: (_) {
                          setState(() => _similarMode = true);
                          _scan();
                        },
                      ),
                    ],
                  ),
                  if (!_similarMode) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _policy,
                      decoration: const InputDecoration(
                        labelText: 'Auto-keep policy (always keeps ≥1 copy)',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'keep_oldest',
                          child: Text('Keep oldest'),
                        ),
                        DropdownMenuItem(
                          value: 'keep_newest',
                          child: Text('Keep newest'),
                        ),
                        DropdownMenuItem(
                          value: 'keep_primary_storage',
                          child: Text('Keep primary storage copy'),
                        ),
                        DropdownMenuItem(
                          value: 'keep_shortest',
                          child: Text('Keep shortest path'),
                        ),
                        DropdownMenuItem(
                          value: 'preferred_folder',
                          child: Text('Keep preferred folder'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        _policy = v;
                        _applyPolicy();
                      },
                    ),
                    if (_policy == 'preferred_folder') ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: _preferredCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Preferred folder keyword (e.g. DCIM)',
                          isDense: true,
                        ),
                        onSubmitted: (_) => _applyPolicy(),
                      ),
                    ],
                  ] else ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          'Similarity (${_maxDistance <= 4
                              ? "Strict"
                              : _maxDistance <= 7
                              ? "Balanced"
                              : "Loose"} · $_maxDistance)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: SiftixPalette.of(context).inkSecondary,
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            value: _maxDistance.toDouble(),
                            min: 2,
                            max: 12,
                            divisions: 10,
                            activeColor: SiftixPalette.of(context).ink,
                            onChanged: _loading
                                ? null
                                : (v) =>
                                      setState(() => _maxDistance = v.round()),
                            onChangeEnd: _loading ? null : (_) => _scan(),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_needsMediaPerm)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: SiftixPalette.of(context).ink,
                        ),
                        onPressed: () async {
                          await widget.bridge.requestRuntimePermissions();
                          await _scan();
                        },
                        child: const Text('Grant Media Permission'),
                      ),
                    ),
                  if (_status != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: SiftixPalette.of(context).surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: SiftixPalette.of(context).border,
                        ),
                      ),
                      child: Text(
                        _status!,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? _buildProgressPanel()
                  : _groups.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: SiftixPalette.of(context).surfaceSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _needsMediaPerm
                                    ? Icons.lock_outline_rounded
                                    : Icons.check_circle_outline_rounded,
                                color: _needsMediaPerm
                                    ? SiftixPalette.of(context).orange
                                    : SiftixPalette.of(context).green,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _status ?? 'Ready to scan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: SiftixPalette.of(context).ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (!_needsMediaPerm)
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: SiftixPalette.of(context)
                                      .ink,
                                ),
                                onPressed: _scan,
                                child: const Text('Scan again'),
                              ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                      itemCount: _groups.length,
                      itemBuilder: (_, idx) {
                        final g = _groups[idx];
                        final keepIdx = g.isSimilar
                            ? -1
                            : g.pickKeepIndex(
                                policy: _policy,
                                preferredFolder: _preferredCtrl.text,
                              );
                        return Card(
                          color: SiftixPalette.of(context).surface,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: SiftixPalette.of(context).border,
                            ),
                          ),
                          child: ExpansionTile(
                            initiallyExpanded: _groups.length <= 10,
                            title: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${g.paths.length} ${g.isSimilar ? "similar photos" : "exact copies"}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: SiftixPalette.of(context).ink,
                                  ),
                                ),
                                if (g.isSimilar)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SiftixPalette.of(context)
                                          .orangeSoft,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Review only',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: SiftixPalette.of(context).orange,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              '${formatExactBytes(g.sizeBytes)} each · ${formatExactBytes(g.reclaimableBytes)} savable${g.paths.isNotEmpty ? " · ${middleEllipsisFilename(g.paths.first, maxChars: 22)}" : ""}',
                              style: TextStyle(
                                fontSize: 11,
                                color: SiftixPalette.of(context).muted,
                              ),
                            ),
                            children: List.generate(g.paths.length, (i) {
                              final p = g.paths[i];
                              final sel = _selected.contains(p);
                              final isKeeper = i == keepIdx;
                              final isProtected = widget.controller
                                  .isPathProtected(p, moduleId: 'deduplicator');
                              return Container(
                                color: sel
                                    ? SiftixPalette.of(context).orangeSoft
                                          .withValues(alpha: 0.45)
                                    : isKeeper
                                    ? SiftixPalette.of(context).greenSoft
                                          .withValues(alpha: 0.35)
                                    : Colors.transparent,
                                child: CheckboxListTile(
                                  dense: true,
                                  value: sel,
                                  activeColor: SiftixPalette.of(context).orange,
                                  title: Row(
                                    children: [
                                      FilePreviewThumbnail(
                                        path: p,
                                        isVideo: _isVideoPath(p),
                                        bridge: widget.bridge,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => showFilePreviewSheet(
                                            context,
                                            path: p,
                                            sizeBytes:
                                                g.fileMeta[p]?['sizeBytes'] ??
                                                g.sizeBytes,
                                            modifiedMs: g
                                                .fileMeta[p]?['lastModifiedMs'],
                                            status: isKeeper
                                                ? 'Keep this copy'
                                                : sel
                                                ? 'Selected for removal'
                                                : 'Not selected for removal',
                                            isVideo: _isVideoPath(p),
                                            bridge: widget.bridge,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            child: Text(
                                              middleEllipsisFilename(
                                                p,
                                                maxChars: 24,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: isKeeper
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: isKeeper
                                                    ? SiftixPalette.of(context)
                                                          .green
                                                    : SiftixPalette.of(context)
                                                          .ink,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.open_in_full_rounded,
                                        size: 14,
                                        color: SiftixPalette.of(context).muted,
                                      ),
                                      if (isKeeper) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: SiftixPalette.of(context)
                                                .greenSoft,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                            border: Border.all(
                                              color: SiftixPalette.of(context)
                                                  .green
                                                  .withValues(alpha: 0.35),
                                            ),
                                          ),
                                          child: Text(
                                            'Keep',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: SiftixPalette.of(context)
                                                  .green,
                                            ),
                                          ),
                                        ),
                                      ] else if (isProtected) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: SiftixPalette.of(context)
                                                .blueSoft,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                          child: Text(
                                            'Protected',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: SiftixPalette.of(context)
                                                  .blue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    relativeStoragePath(p, folderOnly: true),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: SiftixPalette.of(context).muted,
                                    ),
                                  ),
                                  onChanged: isProtected || _actionInProgress
                                      ? null
                                      : (_) => _toggleFile(g, p),
                                ),
                              );
                            }),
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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _actionInProgress
                              ? null
                              : () => _removeSelected(useTrash: false),
                          child: Text('Delete (${_selected.length})'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: SiftixPalette.of(context).orange,
                            foregroundColor: contrastForeground(
                              SiftixPalette.of(context).orange,
                            ),
                          ),
                          onPressed: _actionInProgress
                              ? null
                              : () => _removeSelected(useTrash: true),
                          child: Text('Trash (${_selected.length})'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  bool _isVideoPath(String path) {
    final ext = path.split('.').last.toLowerCase();
    return const {
      'mp4',
      'mkv',
      'mov',
      'webm',
      'avi',
      '3gp',
      'm4v',
    }.contains(ext);
  }

  Widget _buildProgressPanel() {
    final p = _progress;
    final countLabel = p.total > 0
        ? '${p.processed} / ${p.total} files'
        : p.processed > 0
        ? '${p.processed} files scanned'
        : 'Scanning accessible folders…';
    final elapsedLabel = _formatElapsed(_elapsedSec);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: SiftixPalette.of(context).orange,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _cancelling ? 'Stopping scan…' : p.stageLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: SiftixPalette.of(context).ink,
                      ),
                    ),
                  ),
                  Text(
                    elapsedLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: SiftixPalette.of(context).muted,
                      fontFeatures: SiftixTheme.tabularNumbers,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: p.fraction,
                  minHeight: 7,
                  backgroundColor: SiftixPalette.of(context).surfaceMuted,
                  color: SiftixPalette.of(context).orange,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                countLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: SiftixPalette.of(context).inkSecondary,
                  fontFeatures: SiftixTheme.tabularNumbers,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Large videos or slower storage can take a moment. You can cancel safely anytime.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: SiftixPalette.of(context).muted,
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: _cancelling ? null : _cancelScan,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
