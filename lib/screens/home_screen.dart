import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../models/storage_models.dart';
import '../screens/app_control_screen.dart';
import '../screens/deduplicator_screen.dart';
import '../screens/media_squeeze_screen.dart';
import '../screens/swiper_screen.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/tuya_motion.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final CleanerController controller;

  @override
  Widget build(BuildContext context) {
    final device = controller.currentDevice;
    final isScanning = controller.scanPhase == ScanPhase.scanning;
    final notScannedYet = device.lastScanLabel.startsWith('Not scanned');
    final hasRealCapacity = device.totalStorageGb > 1.5;
    final freeGb = (device.totalStorageGb - device.usedStorageGb).clamp(
      0.0,
      device.totalStorageGb,
    );
    final queueItems = device.items.where((i) => !i.cleaned).take(5).toList();
    final bridge = NativeStorageBridge();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        SiftixSpacing.screen,
        SiftixSpacing.xs,
        SiftixSpacing.screen,
        136,
      ),
      children: [
        // Top Header: Tuya brand mark + wordmark + real device model
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? SiftixPalette.of(context).surfaceMuted
                  : SiftixPalette.of(context).ink,
                borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SiftixPalette.of(context).border),
              ),
              child: Image.asset(
                'assets/branding/tuya_logo_light.png',
                fit: BoxFit.contain,
                semanticLabel: '$kAppName logo',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kAppName,
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontSize: 24, height: 1.05),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        device.type.icon,
                        size: 13,
                        color: SiftixPalette.of(context).muted,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: controller.shizukuReady
                              ? SiftixPalette.of(context).greenBright
                              : SiftixPalette.of(context).mutedLight,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        controller.shizukuReady ? 'Shizuku' : 'Standard',
                        style: TextStyle(
                          fontSize: 11,
                          color: SiftixPalette.of(context).muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _CircleIconButton(
              icon: Icons.calendar_today_outlined,
              tooltip: 'Schedule',
              onTap: () => controller.setTab(2),
            ),
            const SizedBox(width: 8),
            _CircleIconButton(
              icon: Icons.tune_rounded,
              tooltip: 'Settings',
              onTap: () => controller.setTab(3),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Real Storage Hero Card (zero fake graphs or percentages)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Free space',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: SiftixPalette.of(context).muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      hasRealCapacity
                          ? TuyaAnimatedCounter(
                              value: freeGb,
                              builder: (context, animated) => Text(
                                '${animated.toStringAsFixed(1)} GB free',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: SiftixTheme.displayFontFamily,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w700,
                                  color: SiftixPalette.of(context).ink,
                                  letterSpacing: -0.7,
                                  fontFeatures: SiftixTheme.tabularNumbers,
                                ),
                              ),
                            )
                          : Text(
                              'Checking storage...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: SiftixTheme.displayFontFamily,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: SiftixPalette.of(context).ink,
                                letterSpacing: -0.5,
                              ),
                            ),
                    ],
                  ),
                  if (hasRealCapacity)
                    Text(
                      '${device.usedStorageGb.toStringAsFixed(1)} GB used / ${device.totalStorageGb.toStringAsFixed(0)} GB',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: SiftixPalette.of(context).inkSecondary,
                        fontFeatures: SiftixTheme.tabularNumbers,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: isScanning
                      ? controller.scanProgress
                      : (hasRealCapacity ? device.usedRatio : 0.0),
                  minHeight: 7,
                  backgroundColor: SiftixPalette.of(context).surfaceMuted,
                  color:
                      isScanning || (hasRealCapacity && device.usedRatio > 0.85)
                      ? SiftixPalette.of(context).orange
                      : SiftixPalette.of(context).ink,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (isScanning) ...[
                    const TuyaScanPulse(active: true, size: 7),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      isScanning
                          ? 'Scanning media & accessible folders…'
                          : notScannedYet
                          ? 'Not scanned yet'
                          : device.items.where((i) => !i.cleaned).isEmpty
                          ? 'No review items found · Last scan complete'
                          : '${device.items.where((i) => !i.cleaned).length} ${device.items.where((i) => !i.cleaned).length == 1 ? 'item' : 'items'} to review · ${formatExactBytes(device.reclaimableBytes)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: SiftixPalette.of(context).inkSecondary,
                        fontFeatures: SiftixTheme.tabularNumbers,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'Scope: media & accessible folders. Shizuku & root remain optional.',
                style: TextStyle(
                  fontSize: 11,
                  color: SiftixPalette.of(context).muted,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  onPressed: isScanning ? null : controller.runQuickScan,
                  style: FilledButton.styleFrom(
                    backgroundColor: SiftixPalette.of(context).orange,
                    disabledBackgroundColor: SiftixPalette.of(context)
                        .surfaceMuted,
                    foregroundColor: contrastForeground(
                      SiftixPalette.of(context).orange,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SiftixRadii.pill),
                    ),
                  ),
                  icon: isScanning
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: SiftixPalette.of(context).inkSecondary,
                          ),
                        )
                      : const Icon(Icons.radar_rounded, size: 18),
                  label: Text(
                    isScanning ? 'Scanning...' : 'Scan Phone',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: SiftixPalette.of(context).divider),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: 'Last scan',
                      value: notScannedYet ? 'Never' : device.lastScanLabel,
                    ),
                  ),
                  Expanded(
                    child: _MiniStat(
                      label: 'To review',
                      value: notScannedYet
                          ? '-'
                          : '${device.items.where((i) => !i.cleaned).length}',
                    ),
                  ),
                  Expanded(
                    child: _MiniStat(
                      label: 'Reclaimable',
                      value: notScannedYet
                          ? '-'
                          : formatExactBytes(device.reclaimableBytes),
                    ),
                  ),
                ],
              ),
              if (notScannedYet) ...[
                const SizedBox(height: 6),
                Text(
                  'Stats appear after your first scan.',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: SiftixPalette.of(context).mutedLight,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Clean 2×2 Tools Grid
        Text('Tools', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ToolGridCard(
                icon: Icons.filter_none_rounded,
                iconBg: SiftixPalette.of(context).greenSoft,
                iconColor: SiftixPalette.of(context).green,
                title: 'Duplicates',
                subtitle: 'Exact & similar',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DeduplicatorScreen(
                      controller: controller,
                      bridge: bridge,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ToolGridCard(
                icon: Icons.swipe_rounded,
                iconBg: SiftixPalette.of(context).orangeSoft,
                iconColor: SiftixPalette.of(context).orange,
                title: 'Swiper',
                subtitle: 'Swipe to review',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        SwiperScreen(controller: controller, bridge: bridge),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ToolGridCard(
                icon: Icons.compress_rounded,
                iconBg: SiftixPalette.of(context).blueSoft,
                iconColor: SiftixPalette.of(context).blue,
                title: 'Media Squeeze',
                subtitle: 'Shrink big files',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MediaSqueezeScreen(
                      controller: controller,
                      bridge: bridge,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ToolGridCard(
                icon: Icons.apps_rounded,
                iconBg: SiftixPalette.of(context).surfaceSoft,
                iconColor: SiftixPalette.of(context).ink,
                title: 'AppControl',
                subtitle: 'Apps & APK export',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AppControlScreen(bridge: bridge),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Latest Scan Results (truthful empty state before first scan)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Scan Results', style: Theme.of(context).textTheme.titleLarge),
            if (queueItems.isNotEmpty)
              TextButton(
                onPressed: () {
                  controller.setCategoryFilter(null);
                  controller.setTab(1);
                },
                style: TextButton.styleFrom(
                  foregroundColor: SiftixPalette.of(context).inkSecondary,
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
              color: SiftixPalette.of(context).surface,
              borderRadius: BorderRadius.circular(SiftixRadii.card),
              boxShadow: SiftixShadows.card,
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: notScannedYet
                        ? SiftixPalette.of(context).surfaceSoft
                        : SiftixPalette.of(context).greenSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    notScannedYet ? Icons.search_rounded : Icons.check_rounded,
                    color: notScannedYet
                        ? SiftixPalette.of(context).ink
                        : SiftixPalette.of(context).green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    notScannedYet
                        ? 'Not scanned yet - tap Scan Phone.'
                        : 'Nothing to clean from last scan.',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: SiftixPalette.of(context).ink,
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
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: SiftixPalette.of(context).surface,
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: SiftixShadows.card,
          ),
          child: Icon(icon, size: 19, color: SiftixPalette.of(context).ink),
        ),
      ),
    );
    if (tooltip == null) return btn;
    return Semantics(button: true, label: tooltip, child: btn);
  }
}

class _ToolGridCard extends StatelessWidget {
  const _ToolGridCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixPalette.of(context).surface,
      borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(height: 9),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SiftixPalette.of(context).ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: SiftixPalette.of(context).muted,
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
      color: SiftixPalette.of(context).surface,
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
                      ? SiftixPalette.of(context).greenBright
                      : SiftixPalette.of(context).orange,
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
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: SiftixPalette.of(context).ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category.title} · ${item.safeToClean ? 'Safe to clean' : 'Review first'}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: SiftixPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatExactBytes(item.sizeBytes),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: SiftixPalette.of(context).ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: SiftixPalette.of(context).muted,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: SiftixPalette.of(context).ink,
            fontFeatures: SiftixTheme.tabularNumbers,
          ),
        ),
      ],
    );
  }
}
