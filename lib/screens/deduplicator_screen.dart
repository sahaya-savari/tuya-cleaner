import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';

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
  bool _loading = true;
  bool _needsMediaPerm = false;
  String _policy = 'keep_oldest';
  final TextEditingController _preferredCtrl = TextEditingController();
  String? _status;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _preferredCtrl.dispose();
    super.dispose();
  }

  List<String> get _exclusions => widget.controller.exclusions
      .where((e) => e.enabled)
      .map((e) => e.pathPrefix)
      .toList();

  Future<void> _scan() async {
    setState(() {
      _loading = true;
      _selected.clear();
      _status = null;
    });
    final caps = await widget.bridge.getCapabilities();
    if (caps.supported && caps.data != null && !caps.data!.hasMediaPermission) {
      if (!mounted) return;
      setState(() {
        _groups = const [];
        _loading = false;
        _needsMediaPerm = true;
        _status = 'Grant media permission to scan for duplicates.';
      });
      return;
    }
    _needsMediaPerm = false;
    final res = _similarMode
        ? await widget.bridge.scanSimilarPhotos(exclusions: _exclusions)
        : await widget.bridge.scanDuplicates(exclusions: _exclusions);
    if (!mounted) return;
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

  Future<void> _removeSelected({required bool useTrash}) async {
    if (_selected.isEmpty) return;
    final targets = _selected.toList();
    if (useTrash) {
      final ok = await widget.bridge.trashMediaByPaths(targets);
      if (!mounted) return;
      if (ok) {
        widget.controller.recordReport(
          tool: 'Deduplicator',
          itemsAffected: targets.length,
          bytesFreed: 0,
          summary: 'Moved ${targets.length} duplicate(s) to Android Trash',
        );
        _scan();
      } else {
        setState(() => _status = 'Trash cancelled or not supported for these files.');
      }
      return;
    }

    final res = await widget.bridge.deleteFiles(
      paths: targets,
      exclusions: _exclusions,
    );
    if (!mounted) return;
    widget.controller.recordReport(
      tool: 'Deduplicator',
      itemsAffected: res.deletedCount,
      bytesFreed: res.freedBytes,
      summary: 'Deleted ${res.deletedCount} duplicate(s)',
    );
    setState(() {
      _status =
          'Freed ${formatExactBytes(res.freedBytes)} (${res.deletedCount} deleted).';
    });
    _scan();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SiftixColors.canvas,
      appBar: AppBar(
        backgroundColor: SiftixColors.canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Deduplicator',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _scan,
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
                      label: const Text('Exact (SHA-256)'),
                      selected: !_similarMode,
                      onSelected: (_) {
                        setState(() => _similarMode = false);
                        _scan();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Similar (dHash)'),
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
                          value: 'keep_oldest', child: Text('Keep oldest')),
                      DropdownMenuItem(
                          value: 'keep_newest', child: Text('Keep newest')),
                      DropdownMenuItem(
                          value: 'keep_shortest',
                          child: Text('Keep shortest path')),
                      DropdownMenuItem(
                          value: 'preferred_folder',
                          child: Text('Keep preferred folder')),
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
                ],
                if (_needsMediaPerm)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: SiftixColors.ink),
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                    itemCount: _groups.length,
                    itemBuilder: (_, idx) {
                      final g = _groups[idx];
                      return Card(
                        color: SiftixColors.surface,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: SiftixColors.border),
                        ),
                        child: ExpansionTile(
                          title: Text(
                            '${g.paths.length} ${g.isSimilar ? "similar" : "exact"} copies (${g.hash})',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${formatExactBytes(g.sizeBytes)} each · ${formatExactBytes(g.reclaimableBytes)} savable',
                            style: const TextStyle(
                                fontSize: 11, color: SiftixColors.muted),
                          ),
                          children: g.paths.map((p) {
                            final sel = _selected.contains(p);
                            return CheckboxListTile(
                              dense: true,
                              value: sel,
                              activeColor: SiftixColors.orange,
                              title: Text(
                                p.split('/').last,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              subtitle: Text(
                                p,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 10, color: SiftixColors.muted),
                              ),
                              onChanged: (_) => _toggleFile(g, p),
                            );
                          }).toList(),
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
                        onPressed: () => _removeSelected(useTrash: true),
                        child: Text('Trash (${_selected.length})'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: SiftixColors.orange),
                        onPressed: () => _removeSelected(useTrash: false),
                        child: Text('Delete (${_selected.length})'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
