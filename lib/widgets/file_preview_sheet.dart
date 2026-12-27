import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';

Future<void> showFilePreviewSheet(
  BuildContext context, {
  required String path,
  required int sizeBytes,
  required NativeStorageBridge bridge,
  String? status,
  int? modifiedMs,
  int? compressedBytes,
  bool isVideo = false,
}) async {
  final name =
      path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty).lastOrNull ??
      path;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: SiftixPalette.of(context).surface,
    builder: (sheetContext) => _FilePreviewSheet(
      path: path,
      name: name,
      sizeBytes: sizeBytes,
      bridge: bridge,
      status: status,
      modifiedMs: modifiedMs,
      compressedBytes: compressedBytes,
      isVideo: isVideo,
    ),
  );
}

class FilePreviewThumbnail extends StatefulWidget {
  const FilePreviewThumbnail({
    super.key,
    required this.path,
    required this.isVideo,
    required this.bridge,
    this.size = 52,
  });

  final String path;
  final bool isVideo;
  final NativeStorageBridge bridge;
  final double size;

  @override
  State<FilePreviewThumbnail> createState() => _FilePreviewThumbnailState();
}

class _FilePreviewThumbnailState extends State<FilePreviewThumbnail> {
  Uint8List? _videoThumbnail;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) _loadVideoThumbnail();
  }

  @override
  void didUpdateWidget(covariant FilePreviewThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.isVideo != widget.isVideo) {
      _videoThumbnail = null;
      if (widget.isVideo) _loadVideoThumbnail();
    }
  }

  Future<void> _loadVideoThumbnail() async {
    setState(() => _loading = true);
    final bytes = await widget.bridge.getVideoPreviewThumbnail(widget.path);
    if (!mounted) return;
    setState(() {
      _videoThumbnail = bytes;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final image = widget.isVideo
        ? _videoThumbnail == null
              ? null
              : Image.memory(
                  _videoThumbnail!,
                  fit: BoxFit.cover,
                  width: widget.size,
                  height: widget.size,
                )
        : Image.file(
            File(widget.path),
            fit: BoxFit.cover,
            width: widget.size,
            height: widget.size,
            cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(context))
                .round(),
            errorBuilder: (_, _, _) => _placeholder(context, false),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: palette.surfaceSoft),
            ?image,
            if (image == null)
              Center(
                child: _loading
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.muted,
                        ),
                      )
                    : _placeholder(context, widget.isVideo),
              ),
            if (widget.isVideo && image != null)
              Center(
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  color: Colors.white,
                  size: widget.size * 0.45,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(BuildContext context, bool video) => Icon(
    video ? Icons.video_file_outlined : Icons.broken_image_outlined,
    size: 22,
    color: SiftixPalette.of(context).muted,
  );
}

class _FilePreviewSheet extends StatefulWidget {
  const _FilePreviewSheet({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.bridge,
    required this.isVideo,
    this.status,
    this.modifiedMs,
    this.compressedBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;
  final NativeStorageBridge bridge;
  final bool isVideo;
  final String? status;
  final int? modifiedMs;
  final int? compressedBytes;

  @override
  State<_FilePreviewSheet> createState() => _FilePreviewSheetState();
}

class _FilePreviewSheetState extends State<_FilePreviewSheet> {
  Uint8List? _videoThumbnail;
  bool _loadingThumbnail = false;
  String? _openError;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) {
      _loadVideoThumbnail();
    }
  }

  Future<void> _loadVideoThumbnail() async {
    setState(() => _loadingThumbnail = true);
    final result = await widget.bridge.getVideoPreviewThumbnail(widget.path);
    if (!mounted) return;
    setState(() {
      _videoThumbnail = result;
      _loadingThumbnail = false;
    });
  }

  Future<void> _openWithAndroid() async {
    final opened = await widget.bridge.openPreviewFile(widget.path);
    if (!mounted) return;
    if (!opened) {
      setState(() => _openError = 'No Android app could open this file.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final date = widget.modifiedMs != null && widget.modifiedMs! > 0
        ? DateTime.fromMillisecondsSinceEpoch(widget.modifiedMs!)
              .toLocal()
              .toString()
              .substring(0, 16)
        : null;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 1.25,
                  child: widget.isVideo
                      ? _videoThumbnail != null
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.memory(
                                    _videoThumbnail!,
                                    fit: BoxFit.contain,
                                  ),
                                  const Center(
                                    child: Icon(
                                      Icons.play_circle_fill_rounded,
                                      size: 56,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              )
                            : Container(
                                color: palette.surfaceSoft,
                                child: Center(
                                  child: _loadingThumbnail
                                      ? const CircularProgressIndicator()
                                      : Icon(
                                          Icons.video_file_outlined,
                                          size: 56,
                                          color: palette.muted,
                                        ),
                                ),
                              )
                      : Image.file(
                          File(widget.path),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Container(
                            color: palette.surfaceSoft,
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 52,
                              color: palette.muted,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              if (widget.status != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.status!,
                    style: TextStyle(
                      color: palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Current size',
                value: formatExactBytes(widget.sizeBytes),
              ),
              if (widget.compressedBytes != null) ...[
                _DetailRow(
                  label: 'Compressed copy',
                  value: formatExactBytes(widget.compressedBytes!),
                ),
                _DetailRow(
                  label: 'Estimated saved',
                  value: formatExactBytes(
                    (widget.sizeBytes - widget.compressedBytes!).clamp(
                      0,
                      widget.sizeBytes,
                    ),
                  ),
                ),
              ],
              if (date != null) _DetailRow(label: 'Modified', value: date),
              const SizedBox(height: 8),
              Text(
                'Full path',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.inkSecondary,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                widget.path,
                style: TextStyle(fontSize: 12, color: palette.muted),
              ),
              if (_openError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _openError!,
                  style: TextStyle(color: palette.danger, fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _openWithAndroid,
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Open with Android'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: SiftixPalette.of(context).muted,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
