import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../models/storage_models.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/cleanup_result_sheet.dart';
import '../widgets/modules_panel.dart';
import '../widgets/file_preview_sheet.dart';
import '../widgets/removal_review_dialog.dart';
import '../widgets/tuya_motion.dart';

class CleanerScreen extends StatefulWidget {
  const CleanerScreen({super.key, required this.controller});

  final CleanerController controller;

  @override
  State<CleanerScreen> createState() => _CleanerScreenState();
}

class _CleanerScreenState extends State<CleanerScreen> {
  bool _showModules = false;

  Widget _reviewPreview(String path) {
    final lower = path.toLowerCase();
    final isImage = const [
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
    final isVideo = const [
      '.mp4',
      '.mkv',
      '.mov',
      '.webm',
      '.avi',
      '.3gp',
    ].any(lower.endsWith);
    if (isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(path),
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          cacheWidth: 112,
          errorBuilder: (_, _, _) => Icon(
            Icons.broken_image_outlined,
            color: SiftixPalette.of(context).muted,
          ),
        ),
      );
    }
    return Icon(
      isVideo
          ? Icons.videocam_rounded
          : lower.endsWith('.apk')
          ? Icons.android_rounded
          : Icons.insert_drive_file_outlined,
      color: SiftixPalette.of(context).inkSecondary,
    );
  }

  bool _isPreviewImage(String path) => const [
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
    '.heif',
    '.gif',
    '.bmp',
    '.avif',
  ].any(path.toLowerCase().endsWith);

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final device = controller.currentDevice;
    final items = controller.filteredItems;
    final isCleaning = controller.scanPhase == ScanPhase.cleaning;
    final notScannedYet = device.lastScanLabel.startsWith('Not scanned');
    final hasSafeItems = device.items.any(
      (i) =>
          !i.cleaned &&
          i.safeToClean &&
          !controller.isPathProtected(i.path, moduleId: 'systemCleaner'),
    );

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(
            SiftixSpacing.screen,
            SiftixSpacing.md,
            SiftixSpacing.screen,
            200,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tuya Cleaner',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        notScannedYet
                            ? '${device.name} · Not scanned yet'
                            : '${device.name} · ${formatBytes(device.reclaimableMb)} found',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (!_showModules)
                  Tooltip(
                    message: hasSafeItems
                        ? 'Select all safe items'
                        : 'No safe candidates available yet',
                    child: TextButton(
                      onPressed: hasSafeItems
                          ? controller.selectAllSafeItems
                          : null,
                      style: TextButton.styleFrom(
                        backgroundColor: SiftixPalette.of(context).surface,
                        foregroundColor: SiftixPalette.of(context).ink,
                        disabledForegroundColor: SiftixPalette.of(context)
                            .mutedLight,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(SiftixRadii.pill),
                        ),
                      ),
                      child: const Text(
                        'Select safe',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // Instant Queue / Tools switcher (zero animation overhead)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).surface,
                borderRadius: BorderRadius.circular(SiftixRadii.pill),
                border: Border.all(color: SiftixPalette.of(context).border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeTabButton(
                      label: 'Queue',
                      selected: !_showModules,
                      onTap: () => setState(() => _showModules = false),
                    ),
                  ),
                  Expanded(
                    child: _ModeTabButton(
                      label: 'Modules (6)',
                      selected: _showModules,
                      onTap: () => setState(() => _showModules = true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_showModules)
              ModulesPanel(controller: controller)
            else ...[
              // Category Filter Pills with live counts (incl. 0) and fade edge
              SizedBox(
                height: 36,
                child: TuyaFadeScrollEdge(
                  fadeColor: SiftixPalette.of(context).canvas,
                  child: ListView(
                    padding: const EdgeInsets.only(right: 20),
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChipPill(
                        label:
                            'All (${device.items.where((i) => !i.cleaned && !controller.isPathProtected(i.path, moduleId: 'systemCleaner')).length})',
                        selected: controller.selectedCategoryFilter == null,
                        onTap: () => controller.setCategoryFilter(null),
                      ),
                      const SizedBox(width: 8),
                      ...CleanupCategoryId.values.map((cat) {
                        final count = device.items
                            .where(
                              (i) =>
                                  !i.cleaned &&
                                  !controller.isPathProtected(
                                    i.path,
                                    moduleId: 'systemCleaner',
                                  ) &&
                                  i.category == cat,
                            )
                            .length;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterChipPill(
                            label: '${cat.title} ($count)',
                            selected: controller.selectedCategoryFilter == cat,
                            onTap: () => controller.setCategoryFilter(cat),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (items.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 34,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: SiftixPalette.of(context).surface,
                    borderRadius: BorderRadius.circular(SiftixRadii.card),
                    boxShadow: SiftixShadows.card,
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: SiftixPalette.of(context).greenSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.verified_rounded,
                          color: SiftixPalette.of(context).green,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        notScannedYet
                            ? 'Review queue is empty'
                            : 'No review items here',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notScannedYet
                            ? 'Found items appear here for your review before anything is removed.'
                            : hasSafeItems
                            ? 'No items match this filter. Select safe is enabled for other categories.'
                            : 'Select safe is disabled because there are no safe review candidates right now.',
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: SiftixPalette.of(context).ink,
                          foregroundColor: contrastForeground(
                            SiftixPalette.of(context).ink,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              SiftixRadii.pill,
                            ),
                          ),
                        ),
                        onPressed: () {
                          if (controller.selectedCategoryFilter != null) {
                            controller.setCategoryFilter(null);
                          } else {
                            controller.setTab(0);
                            controller.runQuickScan();
                          }
                        },
                        child: Text(
                          controller.selectedCategoryFilter != null
                              ? 'Reset filter'
                              : 'Scan Phone',
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SelectableItemCard(
                      item: item,
                      onToggle: () => controller.toggleItemSelection(item.id),
                    ),
                  ),
                ),
            ],
          ],
        ),

        // Sticky Clean Selected Bar above Floating Nav
        if (!_showModules && (device.selectedBytes > 0 || isCleaning))
          Positioned(
            left: 20,
            right: 20,
            bottom: 92,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).ink,
                borderRadius: BorderRadius.circular(SiftixRadii.pill),
                boxShadow: SiftixShadows.floatingNav,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isCleaning
                              ? 'Cleaning ${(controller.scanProgress * 100).round()}%'
                              : '${formatExactBytes(device.selectedBytes)} selected',
                          style: TextStyle(
                            color: contrastForeground(
                              SiftixPalette.of(context).ink,
                            ),
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          'Confirm before removing',
                          style: TextStyle(
                            color: contrastForeground(
                              SiftixPalette.of(context).ink,
                            ).withValues(alpha: 0.78),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: isCleaning
                        ? null
                        : () async {
                            final selectedItems = device.items
                                .where((i) => !i.cleaned && i.selected)
                                .toList();
                            final mediaCount = selectedItems
                                .where(
                                  (i) => CleanerController.isLikelyMediaPath(
                                    i.path,
                                  ),
                                )
                                .length;
                            final nonMediaCount =
                                selectedItems.length - mediaCount;
                            final countWord = selectedItems.length == 1
                                ? 'item'
                                : 'items';
                            final actionLines = <String>[
                              if (mediaCount > 0)
                                '• $mediaCount media ${mediaCount == 1 ? 'file' : 'files'} will be moved to Android Trash.',
                              if (nonMediaCount > 0)
                                '• $nonMediaCount non-media ${nonMediaCount == 1 ? 'file' : 'files'} will be permanently deleted.',
                            ].join('\n');
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: SiftixPalette.of(context)
                                    .surface,
                                title: Text(
                                  'Clean ${selectedItems.length} selected $countWord?',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                content: SizedBox(
                                  width: double.maxFinite,
                                  height: 360,
                                  child: ListView(
                                    children: [
                                      Text(
                                        'Selected size: ${formatExactBytes(device.selectedBytes)}.\n\n'
                                        '$actionLines\n\n'
                                        'Protected folders are always skipped. Cancel to leave every file untouched.',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: SiftixPalette.of(context)
                                              .inkSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      for (final item in selectedItems)
                                        ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          leading: _reviewPreview(item.path),
                                          onTap: () {
                                            if (_isPreviewImage(item.path) ||
                                                isVideoReviewPath(item.path)) {
                                              showFilePreviewSheet(
                                                context,
                                                path: item.path,
                                                sizeBytes: item.sizeBytes,
                                                bridge: NativeStorageBridge(),
                                                status: 'Selected for removal',
                                                isVideo: isVideoReviewPath(
                                                  item.path,
                                                ),
                                              );
                                            }
                                          },
                                          title: Text(
                                            item.name,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          subtitle: Text(
                                            '${item.path}\n${item.category.title} · ${item.lastModified}',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                            ),
                                          ),
                                          trailing: Text(
                                            formatExactBytes(item.sizeBytes),
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                            ),
                                          ),
                                        ),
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
                                      backgroundColor: SiftixPalette.of(context)
                                          .orange,
                                    ),
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Clean'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true) {
                              await controller.cleanSelectedItems();
                              final outcome = controller.lastCleanupOutcome;
                              if (context.mounted && outcome != null) {
                                controller.clearToast();
                                await showCleanupResultSheet(context, outcome);
                                controller.clearCleanupOutcome();
                              }
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: SiftixPalette.of(context).orange,
                      foregroundColor: contrastForeground(
                        SiftixPalette.of(context).orange,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(SiftixRadii.pill),
                      ),
                    ),
                    child: Text(
                      isCleaning ? 'Working...' : 'Clean now',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? SiftixPalette.of(context).ink : Colors.transparent,
      borderRadius: BorderRadius.circular(SiftixRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected
                  ? contrastForeground(SiftixPalette.of(context).ink)
                  : SiftixPalette.of(context).inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? SiftixPalette.of(context).ink
          : SiftixPalette.of(context).surface,
      borderRadius: BorderRadius.circular(SiftixRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: selected
                  ? contrastForeground(SiftixPalette.of(context).ink)
                  : SiftixPalette.of(context).inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectableItemCard extends StatelessWidget {
  const _SelectableItemCard({required this.item, required this.onToggle});

  final CleanupItem item;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixPalette.of(context).surface,
      borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
            border: Border.all(
              color: item.selected
                  ? SiftixPalette.of(context).ink.withValues(alpha: 0.16)
                  : Colors.transparent,
            ),
            boxShadow: SiftixShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: item.category
                      .tintFor(SiftixPalette.of(context))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.category.icon,
                  color: item.category.tintFor(SiftixPalette.of(context)),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: SiftixPalette.of(context).ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: item.safeToClean
                                ? SiftixPalette.of(context).greenSoft
                                : SiftixPalette.of(context).orangeSoft,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            item.safeToClean ? 'SAFE' : 'REVIEW',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: item.safeToClean
                                  ? SiftixPalette.of(context).green
                                  : SiftixPalette.of(context).orange,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            relativeStoragePath(item.path, folderOnly: true),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: SiftixPalette.of(context).muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatExactBytes(item.sizeBytes),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: SiftixPalette.of(context).ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: item.selected
                          ? SiftixPalette.of(context).ink
                          : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: item.selected
                            ? SiftixPalette.of(context).ink
                            : SiftixPalette.of(context).mutedLight,
                        width: 1.5,
                      ),
                    ),
                    child: item.selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: contrastForeground(
                              SiftixPalette.of(context).ink,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
