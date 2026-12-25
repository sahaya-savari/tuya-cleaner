import 'package:flutter/material.dart';

import '../models/storage_models.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/dot_matrix_chart.dart';
import '../widgets/mini_trend_chart.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final CleanerController controller;

  @override
  Widget build(BuildContext context) {
    final device = controller.currentDevice;
    final isScanning = controller.scanPhase == ScanPhase.scanning;
    final queueItems = device.items.where((i) => !i.cleaned).take(4).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        // Top Greeting Row
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome, $kAppName',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 2),
                  InkWell(
                    onTap: () => controller.setTab(3),
                    borderRadius: BorderRadius.circular(SiftixRadii.pill),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            device.type.icon,
                            size: 13,
                            color: SiftixColors.muted,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              '${device.name} · ${formatBytes(device.reclaimableMb)} reclaimable',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 15,
                            color: SiftixColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _CircleIconButton(
              icon: Icons.notifications_none_rounded,
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: SiftixColors.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    content: Text(
                      '${device.name} last scanned: ${device.lastScanLabel}',
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            _CircleIconButton(
              icon: Icons.calendar_today_outlined,
              onTap: () => controller.setTab(2),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Pill Search Bar + Filter
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: SiftixColors.surface,
            borderRadius: BorderRadius.circular(SiftixRadii.pill),
            boxShadow: SiftixShadows.card,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                size: 19,
                color: SiftixColors.mutedLight,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  onChanged: (v) {
                    controller.setSearchQuery(v);
                    if (v.trim().isNotEmpty) {
                      controller.setTab(1);
                    }
                  },
                  style: const TextStyle(fontSize: 13.5, color: SiftixColors.ink),
                  decoration: const InputDecoration(
                    hintText: 'Search cache, folder, duplicate...',
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: SiftixColors.mutedLight,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              InkWell(
                onTap: () => controller.setTab(1),
                borderRadius: BorderRadius.circular(99),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.tune_rounded,
                    size: 18,
                    color: SiftixColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Hero Performance / Storage Health Card
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 16, 16),
          decoration: BoxDecoration(
            color: SiftixColors.surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isScanning
                              ? 'Scanning\n${(controller.scanProgress * 100).round()}%'
                              : 'See your\nstorage health',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: SiftixColors.ink,
                            height: 1.25,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 34,
                          child: FilledButton(
                            onPressed: isScanning ? null : controller.runQuickScan,
                            style: FilledButton.styleFrom(
                              backgroundColor: SiftixColors.ink,
                              disabledBackgroundColor: SiftixColors.surfaceMuted,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(SiftixRadii.pill),
                              ),
                            ),
                            child: Text(
                              isScanning ? 'Scanning...' : 'Scan now',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isScanning
                                    ? SiftixColors.inkSecondary
                                    : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: DotMatrixChart(
                      bars: device.weeklyBars,
                      badgeLabel: '+${device.trendPercent.toStringAsFixed(2)}%',
                      scanning: isScanning,
                    ),
                  ),
                ],
              ),
              if (isScanning) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: controller.scanProgress,
                    minHeight: 4,
                    backgroundColor: SiftixColors.surfaceMuted,
                    color: SiftixColors.orange,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),

        // Quick Cleaners Horizontal Section (matches "Projects" in reference)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Cleaners',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            TextButton(
              onPressed: () {
                controller.setCategoryFilter(null);
                controller.setTab(1);
              },
              style: TextButton.styleFrom(
                foregroundColor: SiftixColors.inkSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 28),
              ),
              child: const Text(
                'See all',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 204,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              _CleanerTrendCard(
                title: 'App Cache Sweep',
                subtitle:
                    '${formatBytes(controller.categorySizeMb(CleanupCategoryId.cache))} safe cache ready to clear.',
                progress: 0.72,
                values: const [0.32, 0.54, 0.90, 0.58, 0.44],
                peakIndex: 2,
                onTap: () {
                  controller.setCategoryFilter(CleanupCategoryId.cache);
                  controller.setTab(1);
                },
              ),
              const SizedBox(width: 12),
              _CleanerCategoryCard(
                title: 'Leftover & Temp',
                subtitle:
                    '${formatBytes(controller.categorySizeMb(CleanupCategoryId.corpses) + controller.categorySizeMb(CleanupCategoryId.residuals))} orphaned folders found.',
                progress: 0.46,
                categories: const [
                  CleanupCategoryId.corpses,
                  CleanupCategoryId.residuals,
                ],
                onTap: () {
                  controller.setCategoryFilter(CleanupCategoryId.corpses);
                  controller.setTab(1);
                },
              ),
              const SizedBox(width: 12),
              _CleanerCategoryCard(
                title: 'Duplicates & Media',
                subtitle:
                    '${formatBytes(controller.categorySizeMb(CleanupCategoryId.duplicates) + controller.categorySizeMb(CleanupCategoryId.largeMedia))} reviewable media.',
                progress: 0.34,
                categories: const [
                  CleanupCategoryId.duplicates,
                  CleanupCategoryId.largeMedia,
                ],
                onTap: () {
                  controller.setCategoryFilter(CleanupCategoryId.duplicates);
                  controller.setTab(1);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // Today's Cleanup Queue (matches "Today's tasks" in reference)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Today's queue",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            TextButton(
              onPressed: () {
                controller.setCategoryFilter(null);
                controller.setTab(1);
              },
              style: TextButton.styleFrom(
                foregroundColor: SiftixColors.inkSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 28),
              ),
              child: const Text(
                'See all',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (queueItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: SiftixColors.surface,
              borderRadius: BorderRadius.circular(SiftixRadii.card),
              boxShadow: SiftixShadows.card,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: SiftixColors.greenSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: SiftixColors.green,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'All caught up! Your device storage is clean.',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: SiftixColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...queueItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _QueueRowCard(
                item: item,
                onTap: () {
                  controller.setCategoryFilter(item.category);
                  controller.setTab(1);
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixColors.surface,
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: SiftixShadows.card,
          ),
          child: Icon(icon, size: 19, color: SiftixColors.ink),
        ),
      ),
    );
  }
}

class _CleanerTrendCard extends StatelessWidget {
  const _CleanerTrendCard({
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.values,
    required this.peakIndex,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final double progress;
  final List<double> values;
  final int peakIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixColors.surface,
      borderRadius: BorderRadius.circular(SiftixRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.card),
        child: Container(
          width: 210,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MiniTrendChart(values: values, peakIndex: peakIndex),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SiftixColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: SiftixColors.muted,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: SiftixColors.surfaceMuted,
                  color: SiftixColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CleanerCategoryCard extends StatelessWidget {
  const _CleanerCategoryCard({
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.categories,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final double progress;
  final List<CleanupCategoryId> categories;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixColors.surface,
      borderRadius: BorderRadius.circular(SiftixRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.card),
        child: Container(
          width: 182,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: categories.map((cat) {
                  return Container(
                    width: 44,
                    height: 44,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: cat.tint.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(cat.icon, color: cat.tint, size: 22),
                  );
                }).toList(),
              ),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SiftixColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: SiftixColors.muted,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: SiftixColors.surfaceMuted,
                  color: SiftixColors.orange,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueueRowCard extends StatelessWidget {
  const _QueueRowCard({required this.item, required this.onTap});

  final CleanupItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixColors.surface,
      borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 13, 14, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
            boxShadow: SiftixShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 36,
                decoration: BoxDecoration(
                  color: item.safeToClean
                      ? SiftixColors.greenBright
                      : SiftixColors.ink,
                  borderRadius: BorderRadius.circular(99),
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
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: SiftixColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category.title} · ${item.safeToClean ? 'Safe to clean' : 'Review first'}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: SiftixColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatBytes(item.sizeMb),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: SiftixColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.lastModified,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: SiftixColors.mutedLight,
                    ),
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
