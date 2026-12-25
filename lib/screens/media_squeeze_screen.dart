import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';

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
  double _quality = 80;
  bool _loading = true;
  bool _needsMediaPerm = false;
  bool _running = false;
  String? _status;
  int _doneCount = 0;
  int _savedTotal = 0;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  List<String> get _exclusions => widget.controller.exclusions
      .where((e) => e.enabled)
      .map((e) => e.pathPrefix)
      .toList();

  Future<void> _loadCandidates() async {
    setState(() {
      _loading = true;
      _selected.clear();
      _status = null;
    });

    final caps = await widget.bridge.getCapabilities();
    if (caps.supported && caps.data != null && !caps.data!.hasMediaPermission) {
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
    setState(() {
      _running = true;
      _doneCount = 0;
      _savedTotal = 0;
      _status = 'Compressing 0/${queue.length}...';
    });

    var successes = 0;
    var saved = 0;
    for (var i = 0; i < queue.length; i++) {
      final path = queue[i];
      final res = _videoMode
          ? await widget.bridge.squeezeVideo(
              path: path,
              replaceOriginal: _replaceOriginal,
            )
          : await widget.bridge.squeezeImage(
              path: path,
              quality: _quality.round(),
              useWebP: _useWebP,
              useHeic: _useHeic,
              replaceOriginal: _replaceOriginal,
            );
      if (res.success) {
        successes++;
        saved += res.savedBytes;
      }
      if (!mounted) return;
      setState(() {
        _doneCount = i + 1;
        _savedTotal = saved;
        _status =
            'Progress $_doneCount/${queue.length} · Saved ${formatExactBytes(saved)}';
      });
    }

    if (successes > 0) {
      widget.controller.recordReport(
        tool: _videoMode ? 'Video Squeeze' : 'Media Squeeze',
        itemsAffected: successes,
        bytesFreed: saved,
        summary: 'Compressed $successes/${queue.length} file(s)',
      );
    }

    setState(() {
      _running = false;
      _selected.clear();
      _status =
          'Finished: $successes/${queue.length} compressed, saved ${formatExactBytes(saved)}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SiftixColors.canvas,
      appBar: AppBar(
        backgroundColor: SiftixColors.canvas,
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
                      label: const Text('Videos (Media3)'),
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
                                  if (v) _useWebP = false;
                                }),
                      ),
                    ],
                  ],
                ),
                if (!_videoMode) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('Quality ${_quality.round()}%',
                          style: const TextStyle(fontSize: 12)),
                      Expanded(
                        child: Slider(
                          value: _quality,
                          min: 40,
                          max: 92,
                          activeColor: SiftixColors.ink,
                          onChanged: _running
                              ? null
                              : (v) => setState(() => _quality = v),
                        ),
                      ),
                    ],
                  ),
                ],
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _replaceOriginal,
                  activeThumbColor: SiftixColors.orange,
                  title: const Text('Replace original (keeps EXIF metadata)',
                      style: TextStyle(fontSize: 12.5)),
                  onChanged: _running
                      ? null
                      : (v) => setState(() => _replaceOriginal = v),
                ),
                if (_needsMediaPerm)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: SiftixColors.ink),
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
                      color: SiftixColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SiftixColors.border),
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
                          color: SiftixColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel
                                ? SiftixColors.orange
                                : SiftixColors.border,
                          ),
                        ),
                        child: CheckboxListTile(
                          dense: true,
                          value: isSel,
                          activeColor: SiftixColors.ink,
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
                          title: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            c.path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 10.5, color: SiftixColors.muted),
                          ),
                          secondary: Text(
                            formatExactBytes(c.sizeBytes),
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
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
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SiftixColors.ink,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _running ? null : _runBatch,
                  child: Text(
                    _running
                        ? 'Compressing $_doneCount... (saved ${formatExactBytes(_savedTotal)})'
                        : 'Compress ${_selected.length} selected',
                  ),
                ),
              ),
            ),
    );
  }
}
