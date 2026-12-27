import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/cleanup_result_sheet.dart';
import '../widgets/file_preview_sheet.dart';
import '../widgets/removal_review_dialog.dart';

class MediaSqueezeScreen extends StatefulWidget {
  const MediaSqueezeScreen({
    super.key,
    required this.controller,
    required this.bridge,
  });

  final CleanerController controller;
  final NativeStorageBridge bridge;

  @override
  State<MediaSqueezeScreen> createState() => _MediaSqueezeScreenState();
}

class _MediaSqueezeScreenState extends State<MediaSqueezeScreen> {
  List<MediaCandidate> _candidates = const [];
  final Set<String> _selected = {};
  bool _videoMode = false;
  bool _useHeic = false;
  bool _useWebP = true;
  bool _replaceOriginal = false;
  int _maxDimension = 0; // 0 = keep original resolution
  double _quality = 80;
  double _videoQuality = 55;
  int _videoMaxDimension = 1080;
  bool _loading = true;
  bool _needsMediaPerm = false;
  bool _running = false;
  bool _cancelRequested = false;
  String? _status;
  int _doneCount = 0;
  int _savedTotal = 0;
  final Map<String, int> _compressedSizes = {};

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  List<String> get _exclusions =>
      widget.controller.exclusionsFor('mediaSqueeze');

  Future<void> _loadCandidates() async {
    setState(() {
      _loading = true;
      _selected.clear();
      _status = null;
    });

    final caps = await widget.bridge.getCapabilities();
    if (caps.supported && !caps.data.hasMediaPermission) {
      if (!mounted) return;
      setState(() {
        _candidates = const [];
        _loading = false;
        _needsMediaPerm = true;
        _status = 'Grant media permission to find large photos and videos.';
      });
      return;
    }
    _needsMediaPerm = false;

    if (_videoMode) {
      final res = await widget.bridge.listLargeVideos(exclusions: _exclusions);
      if (!mounted) return;
      setState(() {
        _candidates = res.data;
        _loading = false;
        if (!res.supported) {
          _status = 'Video scanning runs on Android builds.';
        } else if (res.data.isEmpty) {
          _status = 'No large videos (>5 MB) found.';
        }
      });
    } else {
      final res = await widget.bridge.listLargeImages(exclusions: _exclusions);
      if (!mounted) return;
      final list = res.data
          .map((m) => MediaCandidate.fromMap(m))
          .where((c) => c.path.isNotEmpty)
          .toList();
      setState(() {
        _candidates = list;
        _loading = false;
        if (!res.supported) {
          _status = 'Image scanning runs on Android builds.';
        } else if (list.isEmpty) {
          _status = 'No large images (>512 KB) found.';
        }
      });
    }
  }

  Future<void> _runBatch() async {
    if (_selected.isEmpty || _running) return;
    final queue = _selected.toList();
    if (_replaceOriginal && (_videoMode || !_useHeic)) {
      final selectedFiles = _candidates
          .where((candidate) => queue.contains(candidate.path))
          .toList();
      final confirmed = await showRemovalReviewDialog(
        context,
        title: 'Review originals before compression',
        description: 'Tuya will save and verify each smaller copy first, then ask Android to move its original to Trash. Any cancelled Trash request leaves the original in place.',
        items: selectedFiles
            .map(
              (file) => RemovalReviewItem(
                path: file.path,
                name: file.name,
                sizeBytes: file.sizeBytes,
                isVideo: _videoMode,
                detail: 'Original selected for replacement',
              ),
            )
            .toList(),
        bridge: widget.bridge,
        confirmLabel: 'Compress reviewed files',
        destructive: false,
      );
      if (!mounted || !confirmed) return;
    }
    setState(() {
      _running = true;
      _cancelRequested = false;
      _doneCount = 0;
      _savedTotal = 0;
      _status = 'Compressing 0/${queue.length}...';
    });

    var successes = 0;
    var failed = 0;
    var saved = 0;
    var exifWarnings = 0;
    var cancelled = false;
    final originalsToTrash = <String>[];
    for (var i = 0; i < queue.length; i++) {
      if (_cancelRequested) {
        cancelled = true;
        break;
      }
      final path = queue[i];
      final res = _videoMode
          ? await widget.bridge.squeezeVideo(
              path: path,
              replaceOriginal: _replaceOriginal,
              qualityPercent: _videoQuality.round(),
              maxDimension: _videoMaxDimension,
            )
          : await widget.bridge.squeezeImage(
              path: path,
              quality: _quality.round(),
              maxDimension: _maxDimension,
              useWebP: _useWebP,
              useHeic: _useHeic,
              replaceOriginal: _replaceOriginal && !_useHeic,
            );
      if (res.success) {
        successes++;
        saved += res.savedBytes;
        _compressedSizes[path] = res.compressedBytes;
        if (!res.exifPreserved) exifWarnings++;
        if (res.needsTrashOriginal &&
            res.originalPath != null &&
            res.originalPath!.isNotEmpty) {
          originalsToTrash.add(res.originalPath!);
        }
      } else {
        failed++;
      }
      if (!mounted) return;
      setState(() {
        _doneCount = i + 1;
        _savedTotal = saved;
        _status =
            'Progress $_doneCount/${queue.length} · Saved ${formatExactBytes(saved)}${failed > 0 ? ' · $failed skipped/failed' : ''}';
      });
    }

    var trashedOriginals = 0;
    String trashNote = '';
    if (originalsToTrash.isNotEmpty) {
      final trashRes = await widget.bridge.trashMediaByPathsDetailed(
        originalsToTrash,
        exclusions: _exclusions,
      );
      if (!mounted) return;
      trashedOriginals = trashRes.trashedCount;
      trashNote = trashRes.ok && trashedOriginals > 0
          ? ' Moved $trashedOriginals ${trashedOriginals == 1 ? 'original' : 'originals'} to Android Trash.'
          : ' Originals kept safe (Trash cancelled or unsupported).';
    }
    final exifNote = exifWarnings > 0
        ? ' Metadata could not be copied on $exifWarnings ${exifWarnings == 1 ? 'copy' : 'copies'}.'
        : '';

    if (successes > 0) {
      final unit = successes == 1 ? 'file' : 'files';
      widget.controller.recordReport(
        tool: _videoMode ? 'Video Squeeze' : 'Media Squeeze',
        itemsAffected: successes,
        bytesFreed: saved,
        summary: cancelled
            ? 'Cancelled after $successes/${queue.length} $unit$trashNote'
            : 'Compressed $successes/${queue.length} $unit$trashNote',
      );
    }

    setState(() {
      _running = false;
      _cancelRequested = false;
      _selected.clear();
      final totalUnit = queue.length == 1 ? 'file' : 'files';
      _status = cancelled
          ? 'Cancelled after $_doneCount/${queue.length} $totalUnit. Saved ${formatExactBytes(saved)}; remaining originals untouched.$trashNote$exifNote'
          : failed == 0
          ? 'Finished: $successes/${queue.length} compressed, saved ${formatExactBytes(saved)}.$trashNote$exifNote'
          : 'Finished: $successes compressed, $failed skipped or failed, saved ${formatExactBytes(saved)}.$trashNote$exifNote';
    });
    if (trashedOriginals > 0 || originalsToTrash.isNotEmpty) {
      await showCleanupResultSheet(
        context,
        CleanupOutcome(
          deleted: 0,
          trashed: trashedOriginals,
          skipped: (originalsToTrash.length - trashedOriginals).clamp(
            0,
            1 << 30,
          ),
          failed: 0,
          bytesFreed: 0,
        ),
        title: 'Original file result',
      );
    }
  }

  int get _selectedInputBytes => _candidates
      .where((c) => _selected.contains(c.path))
      .fold(0, (sum, c) => sum + c.sizeBytes);

  @override
  Widget build(BuildContext context) {
    final device = widget.controller.currentDevice;
    final freeGb = (device.totalStorageGb - device.usedStorageGb).clamp(
      0.0,
      device.totalStorageGb,
    );
    final lowSpace = device.totalStorageGb > 1.5 && freeGb < 2.0;
    return Scaffold(
      backgroundColor: SiftixPalette.of(context).canvas,
      appBar: AppBar(
        backgroundColor: SiftixPalette.of(context).canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Media Squeeze',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _running ? null : _loadCandidates,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Photos'),
                      selected: !_videoMode,
                      onSelected: _running
                          ? null
                          : (_) {
                              setState(() => _videoMode = false);
                              _loadCandidates();
                            },
                    ),
                    ChoiceChip(
                      label: const Text('Videos'),
                      selected: _videoMode,
                      onSelected: _running
                          ? null
                          : (_) {
                              setState(() => _videoMode = true);
                              _loadCandidates();
                            },
                    ),
                    if (!_videoMode) ...[
                      FilterChip(
                        label: const Text('WebP'),
                        selected: _useWebP,
                        onSelected: _running
                            ? null
                            : (v) => setState(() {
                                _useWebP = v;
                                if (v) _useHeic = false;
                              }),
                      ),
                      FilterChip(
                        label: const Text('HEIC'),
                        selected: _useHeic,
                        onSelected: _running
                            ? null
                            : (v) => setState(() {
                                _useHeic = v;
                                if (v) {
                                  _useWebP = false;
                                  _replaceOriginal = false;
                                }
                              }),
                      ),
                    ],
                  ],
                ),
                if (!_videoMode) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Quality ${_quality.round()}%',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Expanded(
                        child: Slider(
                          value: _quality,
                          min: 40,
                          max: 92,
                          activeColor: SiftixPalette.of(context).ink,
                          onChanged: _running
                              ? null
                              : (v) => setState(() => _quality = v),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Size:',
                        style: TextStyle(
                          fontSize: 12,
                          color: SiftixPalette.of(context).muted,
                        ),
                      ),
                      for (final opt in const [
                        (0, 'Original'),
                        (2560, '2560 px'),
                        (1920, '1920 px'),
                      ])
                        ChoiceChip(
                          label: Text(
                            opt.$2,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          visualDensity: VisualDensity.compact,
                          selected: _maxDimension == opt.$1,
                          onSelected: _running
                              ? null
                              : (_) => setState(() => _maxDimension = opt.$1),
                        ),
                    ],
                  ),
                ],
                if (_videoMode) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Video bitrate ${_videoQuality.round()}%',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Expanded(
                        child: Slider(
                          value: _videoQuality,
                          min: 35,
                          max: 80,
                          divisions: 9,
                          activeColor: SiftixPalette.of(context).ink,
                          onChanged: _running
                              ? null
                              : (value) => setState(() => _videoQuality = value),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Longest side:',
                        style: TextStyle(
                          fontSize: 12,
                          color: SiftixPalette.of(context).muted,
                        ),
                      ),
                      for (final option in const [
                        (2160, '4K'),
                        (1080, '1080p'),
                        (720, '720p'),
                        (480, '480p'),
                      ])
                        ChoiceChip(
                          label: Text(option.$2),
                          visualDensity: VisualDensity.compact,
                          selected: _videoMaxDimension == option.$1,
                          onSelected: _running
                              ? null
                              : (_) => setState(
                                  () => _videoMaxDimension = option.$1,
                                ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'The device encoder may adjust these requests. The original stays safe unless you enable Move original to Trash.',
                      style: TextStyle(
                        fontSize: 11,
                        color: SiftixPalette.of(context).muted,
                      ),
                    ),
                  ),
                ],
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: !_useHeic && _replaceOriginal,
                  title: const Text(
                    'Move original to Trash',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _useHeic && !_videoMode
                        ? 'Disabled for HEIC to protect photo metadata. Saves a copy instead.'
                        : _replaceOriginal
                        ? 'Saves a smaller copy first, then asks Android to move the original to Trash.'
                        : 'OFF (recommended): keeps original safe and saves a new copy.',
                    style: TextStyle(
                      fontSize: 11,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                  onChanged: _running || (_useHeic && !_videoMode)
                      ? null
                      : (v) async {
                          if (!v) {
                            setState(() => _replaceOriginal = false);
                            return;
                          }
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: SiftixPalette.of(context)
                                  .surface,
                              title: const Text(
                                'Move originals to Trash?',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              content: Text(
                                'After saving each smaller copy and verifying metadata, Tuya will ask Android to move the original to Trash. '
                                'Leave this OFF to always keep originals untouched.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: SiftixPalette.of(context).inkSecondary,
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Keep Originals'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: SiftixPalette.of(context)
                                        .orange,
                                  ),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Enable'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true && mounted) {
                            setState(() => _replaceOriginal = true);
                          }
                        },
                ),
                if (lowSpace)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SiftixPalette.of(context).orangeSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Low free space (${freeGb.toStringAsFixed(1)} GB). Temporary copies need room while compressing.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: SiftixPalette.of(context).orange,
                      ),
                    ),
                  ),
                if (_needsMediaPerm)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: SiftixPalette.of(context).ink,
                      ),
                      onPressed: () async {
                        await widget.bridge.requestRuntimePermissions();
                        await _loadCandidates();
                      },
                      child: const Text('Grant Media Permission'),
                    ),
                  ),
                if (_status != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SiftixPalette.of(context).surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: SiftixPalette.of(context).border,
                      ),
                    ),
                    child: Text(_status!, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 84),
                    itemCount: _candidates.length,
                    itemBuilder: (_, idx) {
                      final c = _candidates[idx];
                      final isSel = _selected.contains(c.path);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: SiftixPalette.of(context).surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel
                                ? SiftixPalette.of(context).orange
                                : SiftixPalette.of(context).border,
                          ),
                        ),
                        child: CheckboxListTile(
                          dense: true,
                          value: isSel,
                          activeColor: SiftixPalette.of(context).ink,
                          onChanged: _running
                              ? null
                              : (_) {
                                  setState(() {
                                    if (isSel) {
                                      _selected.remove(c.path);
                                    } else {
                                      _selected.add(c.path);
                                    }
                                  });
                                },
                          title: Row(
                            children: [
                              if (!_videoMode) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    File(c.path),
                                    width: 40,
                                    height: 40,
                                    cacheWidth: 112,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 40,
                                      height: 40,
                                      color: SiftixPalette.of(context)
                                          .surfaceSoft,
                                      child: Icon(
                                        Icons.image_outlined,
                                        size: 18,
                                        color: SiftixPalette.of(context).muted,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: InkWell(
                                  onTap: () => showFilePreviewSheet(
                                    context,
                                    path: c.path,
                                    sizeBytes: c.sizeBytes,
                                    modifiedMs: c.modifiedMs,
                                    status: isSel
                                        ? 'Selected for compression'
                                        : 'Not selected',
                                    compressedBytes: _compressedSizes[c.path],
                                    isVideo: _videoMode,
                                    bridge: widget.bridge,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      middleEllipsisFilename(
                                        c.name,
                                        maxChars: 17,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            relativeStoragePath(c.path, folderOnly: true),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: SiftixPalette.of(context).muted,
                            ),
                          ),
                          secondary: Text(
                            formatExactBytes(c.sizeBytes),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _selected.isEmpty && !_running
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    if (_running) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SiftixPalette.of(context).ink,
                          side: BorderSide(
                            color: SiftixPalette.of(context).border,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                        ),
                        onPressed: _cancelRequested
                            ? null
                            : () => setState(() => _cancelRequested = true),
                        child: Text(
                          _cancelRequested ? 'Stopping...' : 'Cancel',
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: SiftixPalette.of(context).ink,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _running ? null : _runBatch,
                        child: Text(
                          _running
                              ? 'Compressing $_doneCount... (${formatExactBytes(_savedTotal)})'
                              : 'Compress ${_selected.length} (${formatExactBytes(_selectedInputBytes)})',
                          style: const TextStyle(
                            fontFeatures: SiftixTheme.tabularNumbers,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
