import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/cleanup_result_sheet.dart';
import '../widgets/removal_review_dialog.dart';

class SwiperScreen extends StatefulWidget {
  const SwiperScreen({
    super.key,
    required this.controller,
    required this.bridge,
  });

  final CleanerController controller;
  final NativeStorageBridge bridge;

  @override
  State<SwiperScreen> createState() => _SwiperScreenState();
}

class _SwiperScreenState extends State<SwiperScreen> {
  List<SwiperCandidate> _items = const [];
  final List<String> _trashedUris = [];
  final List<bool> _history = []; // true = trashed, false = kept
  final Map<String, Uint8List?> _videoThumbs = {};
  int _index = 0;
  int _kept = 0;
  int _trashedBytes = 0;
  bool _loading = false;
  bool _needsMediaPerm = false;
  String _sortOrder = 'OLDEST_FIRST';
  String _filter = 'ALL';
  String? _status;
  late String _sessionId;

  @override
  void initState() {
    super.initState();
    _sessionId = 'sw_${DateTime.now().millisecondsSinceEpoch}';
    _loadMedia();
  }

  List<String> get _exclusions => widget.controller.exclusionsFor('swiper');

  Future<void> _loadMedia() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    final caps = await widget.bridge.getCapabilities();
    if (caps.supported && !caps.data.hasMediaPermission) {
      if (!mounted) return;
      setState(() {
        _items = const [];
        _loading = false;
        _needsMediaPerm = true;
      });
      return;
    }
    _needsMediaPerm = false;
    final res = await widget.bridge.listMediaForSwiper(
      sortOrder: _sortOrder,
      fileTypeFilter: _filter,
      limit: 120,
      exclusions: _exclusions,
    );
    if (!mounted) return;
    setState(() {
      _items = res.data;
      _index = 0;
      _kept = 0;
      _trashedBytes = 0;
      _trashedUris.clear();
      _history.clear();
      _loading = false;
      if (!res.supported) {
        _status = 'Media triage runs on Android devices.';
      } else if (res.data.isEmpty) {
        _status = 'No accessible photos or videos matched this filter.';
      }
    });
  }

  void _decide(bool trash) {
    if (_index >= _items.length) return;
    final current = _items[_index];
    setState(() {
      _history.add(trash);
      if (trash) {
        if (current.uri.isNotEmpty) _trashedUris.add(current.uri);
        _trashedBytes += current.sizeBytes;
      } else {
        _kept++;
      }
      _index++;
    });
    _persistSession();
  }

  void _persistSession() {
    widget.controller.saveSwiperSession(
      SwiperSessionRecord(
        id: _sessionId,
        label: '$_filter · $_sortOrder',
        totalItems: _items.length,
        currentIndex: _index,
        keptCount: _kept,
        trashedCount: _trashedUris.length,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        trashedUris: List<String>.from(_trashedUris),
        items: _items.map(_swiperCandidateToMap).toList(),
        history: List<bool>.from(_history),
        sortOrder: _sortOrder,
        fileTypeFilter: _filter,
      ),
    );
  }

  Map<String, dynamic> _swiperCandidateToMap(SwiperCandidate item) => {
    'uri': item.uri,
    'name': item.name,
    'path': item.path,
    'sizeBytes': item.sizeBytes,
    'modifiedMs': item.modifiedMs,
    'mimeType': item.mimeType,
  };

  void _undo() {
    if (_history.isEmpty || _index == 0) return;
    final wasTrash = _history.removeLast();
    final prev = _items[_index - 1];
    setState(() {
      _index--;
      if (wasTrash) {
        if (_trashedUris.isNotEmpty && _trashedUris.last == prev.uri) {
          _trashedUris.removeLast();
        }
        _trashedBytes = (_trashedBytes - prev.sizeBytes).clamp(0, 1 << 62);
      } else {
        _kept = (_kept - 1).clamp(0, _items.length);
      }
    });
    _persistSession();
  }

  Future<void> _commitTrash() async {
    if (_trashedUris.isEmpty) return;
    final markedForTrash = _items
        .where((item) => _trashedUris.contains(item.uri))
        .toList();
    final confirmed = await showRemovalReviewDialog(
      context,
      title: 'Review Swiper items before Trash',
      description: 'These are the items marked during this swipe session. Android will ask again before moving them to Trash.',
      items: markedForTrash
          .map(
            (item) => RemovalReviewItem(
              path: item.path,
              name: item.name,
              sizeBytes: item.sizeBytes,
              isVideo: item.isVideo,
              detail: 'Marked for Trash during this session',
            ),
          )
          .toList(),
      bridge: widget.bridge,
      confirmLabel: 'Review and continue',
      destructive: false,
    );
    if (!mounted || !confirmed) return;
    final ok = await widget.bridge.trashMedia(
      _trashedUris,
      exclusions: _exclusions,
    );
    if (!mounted) return;
    if (ok) {
      final count = _trashedUris.length;
      final bytes = _trashedBytes;
      widget.controller.recordReport(
        tool: 'Swiper',
        itemsAffected: count,
        bytesFreed: 0,
        summary:
            'Moved $count media file(s) to Android Trash (30-day recovery)',
      );
      widget.controller.removeSwiperSession(_sessionId);
      setState(() {
        _status = 'Moved $count file(s) (${formatExactBytes(bytes)}) to Trash.';
        _trashedUris.clear();
        _trashedBytes = 0;
      });
      await showCleanupResultSheet(
        context,
        CleanupOutcome(
          deleted: 0,
          trashed: count,
          skipped: 0,
          failed: 0,
          bytesFreed: 0,
        ),
        title: 'Swiper result',
      );
    } else {
      setState(() => _status = 'Trash request cancelled or unavailable.');
      await showCleanupResultSheet(
        context,
        CleanupOutcome(
          deleted: 0,
          trashed: 0,
          skipped: _trashedUris.length,
          failed: 0,
          bytesFreed: 0,
        ),
        title: 'Nothing moved',
      );
    }
  }

  Future<void> _showSavedSessions() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SiftixPalette.of(context).canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: widget.controller,
          builder: (_, _) {
            final sessions = widget.controller.swiperSessions;
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Saved Swiper Sessions',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  if (sessions.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'No saved sessions yet.',
                        style: TextStyle(
                          color: SiftixPalette.of(context).muted,
                        ),
                      ),
                    )
                  else
                    ...sessions
                        .take(10)
                        .map(
                          (s) => ListTile(
                            dense: true,
                            title: Text(
                              s.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${s.currentIndex}/${s.totalItems} · kept ${s.keptCount} · trash ${s.trashedCount}',
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() {
                                _sessionId = s.id;
                                _sortOrder = s.sortOrder;
                                _filter = s.fileTypeFilter;
                                _items = s.items
                                    .map((item) => SwiperCandidate.fromMap(item))
                                    .toList();
                                _index = s.currentIndex.clamp(0, _items.length);
                                _kept = s.keptCount;
                                _trashedUris
                                  ..clear()
                                  ..addAll(s.trashedUris);
                                _history
                                  ..clear()
                                  ..addAll(s.history.take(_index));
                                _trashedBytes = _items
                                    .where((item) => _trashedUris.contains(item.uri))
                                    .fold(0, (sum, item) => sum + item.sizeBytes);
                                _status =
                                    'Resumed session (${s.currentIndex}/${s.totalItems}).';
                              });
                            },
                            trailing: IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                              ),
                              onPressed: () =>
                                  widget.controller.removeSwiperSession(s.id),
                            ),
                          ),
                        ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _ensureVideoThumb(String path) async {
    if (_videoThumbs.containsKey(path)) return;
    _videoThumbs[path] = null;
    final bytes = await widget.bridge.getVideoThumbnail(path);
    if (!mounted) return;
    setState(() => _videoThumbs[path] = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final current = _index < _items.length ? _items[_index] : null;
    if (current != null && current.isVideo) {
      _ensureVideoThumb(current.path);
    }
    return Scaffold(
      backgroundColor: SiftixPalette.of(context).canvas,
      appBar: AppBar(
        backgroundColor: SiftixPalette.of(context).canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Swiper',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Saved sessions',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: _showSavedSessions,
          ),
          if (_history.isNotEmpty)
            IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo_rounded),
              onPressed: _undo,
            ),
          IconButton(
            tooltip: 'Reload',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadMedia,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _filter,
                    decoration: const InputDecoration(
                      labelText: 'Type',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Media')),
                      DropdownMenuItem(value: 'IMAGES', child: Text('Images')),
                      DropdownMenuItem(value: 'VIDEOS', child: Text('Videos')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _filter = v;
                      _loadMedia();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _sortOrder,
                    decoration: const InputDecoration(
                      labelText: 'Sort',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'OLDEST_FIRST',
                        child: Text('Oldest first'),
                      ),
                      DropdownMenuItem(
                        value: 'NEWEST_FIRST',
                        child: Text('Newest first'),
                      ),
                      DropdownMenuItem(
                        value: 'LARGEST_FIRST',
                        child: Text('Largest first'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _sortOrder = v;
                      _loadMedia();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: SiftixPalette.of(context).border),
              ),
              child: Text(
                'Swipe left: mark for Trash  ·  swipe right: Keep  ·  up/down: no action. Nothing moves until you confirm.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: SiftixPalette.of(context).inkSecondary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_status != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: SiftixPalette.of(context).surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: SiftixPalette.of(context).border),
                ),
                child: Text(
                  _status!,
                  style: TextStyle(
                    fontSize: 12,
                    color: SiftixPalette.of(context).ink,
                  ),
                ),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : current == null
                  ? Center(
                      child: _needsMediaPerm
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  size: 40,
                                  color: SiftixPalette.of(context).muted,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Media permission required',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Grant access to review photos and videos.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: SiftixPalette.of(context).muted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: SiftixPalette.of(context)
                                        .ink,
                                  ),
                                  onPressed: () async {
                                    await widget.bridge
                                        .requestRuntimePermissions();
                                    await _loadMedia();
                                  },
                                  child: const Text('Grant Permission'),
                                ),
                              ],
                            )
                          : _items.isEmpty
                          ? const SizedBox.shrink()
                          : Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: SiftixPalette.of(context).surface,
                                borderRadius: BorderRadius.circular(
                                  SiftixRadii.card,
                                ),
                                boxShadow: SiftixShadows.card,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 40,
                                    color: SiftixPalette.of(context).green,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Session complete',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Kept $_kept · Marked ${_trashedUris.length} for Trash (${formatExactBytes(_trashedBytes)})',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: SiftixPalette.of(context)
                                          .inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: SiftixPalette.of(context)
                                          .ink,
                                    ),
                                    onPressed: _loadMedia,
                                    child: const Text('Start another batch'),
                                  ),
                                ],
                              ),
                            ),
                    )
                  : GestureDetector(
                      onHorizontalDragEnd: (details) {
                        final vx = details.primaryVelocity ?? 0;
                        if (vx < -200) {
                          _decide(true);
                        } else if (vx > 200) {
                          _decide(false);
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: SiftixPalette.of(context).surface,
                          borderRadius: BorderRadius.circular(SiftixRadii.card),
                          boxShadow: SiftixShadows.card,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  width: double.infinity,
                                  color: SiftixPalette.of(context).surfaceSoft,
                                  child: current.isVideo
                                      ? (_videoThumbs[current.path] != null
                                            ? Image.memory(
                                                _videoThumbs[current.path]!,
                                                fit: BoxFit.contain,
                                              )
                                            : Center(
                                                child: Icon(
                                                  Icons.videocam_rounded,
                                                  size: 64,
                                                  color: SiftixPalette.of(
                                                    context,
                                                  ).inkSecondary,
                                                ),
                                              ))
                                      : Image.file(
                                          File(current.path),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Icon(
                                              Icons.image_outlined,
                                              size: 56,
                                              color: SiftixPalette.of(context)
                                                  .muted,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        middleEllipsisFilename(
                                          current.name,
                                          maxChars: 24,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${formatExactBytes(current.sizeBytes)} · ${relativeStoragePath(current.path, folderOnly: true)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: SiftixPalette.of(context)
                                              .muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SiftixPalette.of(context)
                                        .surfaceSoft,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '${_index + 1} of ${_items.length}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: SiftixPalette.of(context).ink,
                                      fontFeatures: SiftixTheme.tabularNumbers,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Undo last swipe decision',
                  child: IconButton.outlined(
                    tooltip: 'Undo',
                    onPressed: _history.isEmpty ? null : _undo,
                    icon: const Icon(Icons.undo_rounded),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Mark current item for Trash',
                    child: OutlinedButton.icon(
                      onPressed: current == null ? null : () => _decide(true),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Trash'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SiftixPalette.of(context).orange,
                        side: BorderSide(
                          color: SiftixPalette.of(context).orange,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Keep current item',
                    child: FilledButton.icon(
                      onPressed: current == null ? null : () => _decide(false),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Keep'),
                      style: FilledButton.styleFrom(
                        backgroundColor: SiftixPalette.of(context).green,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_trashedUris.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SiftixPalette.of(context).ink,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: _commitTrash,
                  child: Text(
                    'Move ${_trashedUris.length} to Trash (${formatExactBytes(_trashedBytes)})',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
