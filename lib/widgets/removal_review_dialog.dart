import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';
import 'app_icon_preview.dart';
import 'file_preview_sheet.dart';

bool isVideoReviewPath(String path) => const [
  '.mp4',
  '.mkv',
  '.mov',
  '.webm',
  '.avi',
  '.3gp',
].any(path.toLowerCase().endsWith);

class RemovalReviewItem {
  const RemovalReviewItem({
    required this.path,
    this.name,
    this.detail,
    this.sizeBytes = 0,
    this.isVideo = false,
    this.keep = false,
    this.appPackageName,
    this.mimeType,
  });

  final String path;
  final String? name;
  final String? detail;
  final int sizeBytes;
  final bool isVideo;
  final bool keep;
  final String? appPackageName;
  final String? mimeType;
}

Future<bool> showRemovalReviewDialog(
  BuildContext context, {
  required String title,
  required String description,
  required List<RemovalReviewItem> items,
  required NativeStorageBridge bridge,
  required String confirmLabel,
  bool destructive = true,
}) async {
  if (items.isEmpty) return false;
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: SiftixPalette.of(context).surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
          ),
          title: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.sizeOf(context).height * 0.58,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: SiftixPalette.of(context).inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Review each item. Tap a photo or video for a larger preview.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: SiftixPalette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) =>
                        RemovalReviewTile(item: items[index], bridge: bridge),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: destructive
                    ? SiftixPalette.of(context).danger
                    : SiftixPalette.of(context).ink,
                foregroundColor: contrastForeground(
                  destructive
                      ? SiftixPalette.of(context).danger
                      : SiftixPalette.of(context).ink,
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ) ??
      false;
}

class RemovalReviewTile extends StatelessWidget {
  const RemovalReviewTile({
    super.key,
    required this.item,
    required this.bridge,
  });

  final RemovalReviewItem item;
  final NativeStorageBridge bridge;

  String get _name {
    if (item.name?.trim().isNotEmpty == true) return item.name!.trim();
    final parts = item.path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty);
    return parts.isEmpty ? item.path : parts.last;
  }

  bool get _isImage {
    final lower = item.path.toLowerCase();
    return const [
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.heic',
      '.heif',
      '.gif',
      '.bmp',
      '.avif',
    ].any(lower.endsWith);
  }

  bool get _isVideo => item.isVideo || isVideoReviewPath(item.path);

  bool get _isUriImage =>
      item.mimeType?.toLowerCase().startsWith('image/') == true;

  bool get _canOpenPreview => _isImage || _isVideo || _isUriImage;

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final icon = item.keep
        ? Icons.check_circle_outline_rounded
        : item.path.toLowerCase().endsWith('.apk')
        ? Icons.android_rounded
        : Icons.insert_drive_file_outlined;
    return Material(
      color: item.keep
          ? palette.greenSoft.withValues(alpha: 0.35)
          : palette.surfaceSoft,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: !_canOpenPreview
            ? null
            : () => item.path.startsWith('content://')
            ? _showContentPreview(context)
            : showFilePreviewSheet(
                context,
                path: item.path,
                sizeBytes: item.sizeBytes,
                bridge: bridge,
                status: item.keep ? 'Will be kept' : 'Selected for removal',
                isVideo: _isVideo,
              ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: item.appPackageName?.isNotEmpty == true
                      ? AppIconPreview(
                          bridge: bridge,
                          packageName: item.appPackageName!,
                          size: 52,
                        )
                      : _isUriImage && item.path.startsWith('content://')
                      ? FutureBuilder<Uint8List?>(
                          future: bridge.cachedContentUriPreview(item.path),
                          builder: (context, snapshot) => snapshot.data == null
                              ? _fallback(context, Icons.image_outlined)
                              : Image.memory(
                                  snapshot.data!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _fallback(
                                    context,
                                    Icons.broken_image_outlined,
                                  ),
                                ),
                        )
                      : _isImage
                      ? Image.file(
                          File(item.path),
                          fit: BoxFit.cover,
                          cacheWidth: 128,
                          errorBuilder: (_, _, _) => _fallback(context, icon),
                        )
                      : _fallback(
                          context,
                          _isVideo ? Icons.videocam_rounded : icon,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        if (item.keep)
                          Text(
                            'KEEP',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: palette.green,
                            ),
                          ),
                      ],
                    ),
                    if (item.detail?.isNotEmpty == true)
                      Text(
                        item.detail!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: palette.muted),
                      ),
                    Text(
                      item.path,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: palette.muted),
                    ),
                  ],
                ),
              ),
              if (item.sizeBytes > 0) ...[
                const SizedBox(width: 8),
                Text(
                  formatExactBytes(item.sizeBytes),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: palette.inkSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showContentPreview(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: SiftixPalette.of(context).surface,
      builder: (sheetContext) {
        final palette = SiftixPalette.of(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name, style: Theme.of(sheetContext).textTheme.titleLarge),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 1.15,
                    child: FutureBuilder<Uint8List?>(
                      future: bridge.cachedContentUriPreview(item.path),
                      builder: (context, snapshot) => snapshot.data == null
                          ? ColoredBox(
                              color: palette.surfaceSoft,
                              child: Center(
                                child: Icon(
                                  Icons.image_not_supported_outlined,
                                  size: 48,
                                  color: palette.muted,
                                ),
                              ),
                            )
                          : Image.memory(
                              snapshot.data!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => ColoredBox(
                                color: palette.surfaceSoft,
                                child: Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 48,
                                    color: palette.muted,
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  item.keep ? 'Will be kept' : 'Selected for removal',
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(formatExactBytes(item.sizeBytes)),
                const SizedBox(height: 8),
                Text(
                  item.path,
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _fallback(BuildContext context, IconData icon) => Container(
    color: SiftixPalette.of(context).surface,
    child: Center(
      child: Icon(
        icon,
        size: 24,
        color: SiftixPalette.of(context).inkSecondary,
      ),
    ),
  );
}
