import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../models/storage_models.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/feature_tour.dart';
import 'advanced_access_screen.dart';
import 'legal_about_screen.dart';

class DevicesSettingsScreen extends StatelessWidget {
  const DevicesSettingsScreen({super.key, required this.controller});

  final CleanerController controller;

  @override
  Widget build(BuildContext context) {
    final devices = controller.devices;
    final activeId = controller.currentDevice.id;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        SiftixSpacing.screen,
        SiftixSpacing.sm,
        SiftixSpacing.screen,
        164,
      ),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Device & Settings',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    controller.totalReclaimedAllDevicesMb > 0
                        ? '${formatBytes(controller.totalReclaimedAllDevicesMb)} freed on ${controller.currentDevice.name}'
                        : 'Real device storage & safety preferences',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: SiftixSpacing.md),

        // Multi-device switcher cards
        ...devices.map((device) {
          final isSelected = device.id == activeId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: SiftixPalette.of(context).surface,
              borderRadius: BorderRadius.circular(SiftixRadii.card),
              child: InkWell(
                onTap: () => controller.selectDevice(device.id),
                borderRadius: BorderRadius.circular(SiftixRadii.card),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(SiftixRadii.card),
                    border: Border.all(
                      color: isSelected
                          ? SiftixPalette.of(context).ink
                          : Colors.transparent,
                      width: 1.5,
                    ),
                    boxShadow: SiftixShadows.card,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? SiftixPalette.of(context).ink
                                  : SiftixPalette.of(context).surfaceSoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              device.type.icon,
                              color:
                                  isSelected &&
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                  ? contrastForeground(
                                      SiftixPalette.of(context).ink,
                                    )
                                  : isSelected
                                  ? Colors.white
                                  : SiftixPalette.of(context).ink,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  device.name,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: SiftixPalette.of(context).ink,
                                  ),
                                ),
                                Text(
                                  '${device.type.label}${controller.realAndroidRelease.isNotEmpty ? " ${controller.realAndroidRelease}" : ""} · ${device.lastScanLabel}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: SiftixPalette.of(context).muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: SiftixPalette.of(context).greenSoft,
                                borderRadius: BorderRadius.circular(
                                  SiftixRadii.pill,
                                ),
                              ),
                              child: Text(
                                'Active',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: SiftixPalette.of(context).green,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${device.usedStorageGb.toStringAsFixed(1)} GB of ${device.totalStorageGb.round()} GB used',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: SiftixPalette.of(context).inkSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            device.lastScanLabel.startsWith('Not scanned')
                                ? 'Not scanned yet'
                                : '${formatBytes(device.reclaimableMb)} junk',
                            style: TextStyle(
                              fontSize: 11.5,
                              color:
                                  device.lastScanLabel.startsWith('Not scanned')
                                  ? SiftixPalette.of(context).muted
                                  : SiftixPalette.of(context).orange,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: device.usedRatio,
                          minHeight: 5,
                          backgroundColor: SiftixPalette.of(context)
                              .surfaceMuted,
                          color: device.usedRatio > 0.78
                              ? SiftixPalette.of(context).orange
                              : SiftixPalette.of(context).ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 16),

        Text('Preferences', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Material(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  minVerticalPadding: 8,
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance'),
                  subtitle: const Text(
                    'Warm light, charcoal dark, or follow device',
                  ),
                  trailing: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: controller.themeModePreference,
                      borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
                      items: const [
                        DropdownMenuItem(
                          value: 'system',
                          child: Text('System'),
                        ),
                        DropdownMenuItem(value: 'light', child: Text('Light')),
                        DropdownMenuItem(value: 'dark', child: Text('Dark')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          controller.setThemeModePreference(value);
                        }
                      },
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 56, endIndent: 16),
                SwitchListTile(
                  value: controller.autoCleanEnabled,
                  onChanged: (value) async {
                    controller.toggleAutoClean(value);
                    final bridge = NativeStorageBridge();
                    final schedule = await bridge.getSchedulerStatus();
                    final excl = controller.exclusions
                        .where((e) => e.enabled)
                        .map((e) => e.pathPrefix)
                        .toList();
                    await bridge.syncSchedulerConfig(
                      exclusions: excl,
                      customRules: controller.customRules,
                    );
                    await bridge.scheduleSweep(
                      enabled: value,
                      intervalHours: schedule.intervalHours > 0
                          ? schedule.intervalHours
                          : 24,
                      requireCharging: schedule.requireCharging,
                    );
                  },
                  title: const Text(
                    'Scheduled Auto-Scan',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Run background scans and notify you (never deletes automatically)',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: SiftixPalette.of(context).divider,
                ),
                ListTile(
                  onTap: () => _checkForUpdates(context),
                  leading: Icon(
                    Icons.system_update_rounded,
                    color: SiftixPalette.of(context).ink,
                  ),
                  title: const Text(
                    'Check for Updates',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Install the newest signed APK directly over Tuya',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: SiftixPalette.of(context).divider,
                ),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: const Text(
                    'Advanced Access',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Optional Android permissions and expert tools',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AdvancedAccessScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Protected Paths',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            TextButton.icon(
              onPressed: () => _showAddExclusionDialog(context, controller),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add'),
              style: TextButton.styleFrom(
                foregroundColor: SiftixPalette.of(context).ink,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Skipped by the selected tools during scans and delete checks.',
            style: TextStyle(
              fontSize: 11.5,
              color: SiftixPalette.of(context).muted,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Material(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            clipBehavior: Clip.antiAlias,
            child: controller.exclusions.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No excluded folders yet. Tap Add to protect a path.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: SiftixPalette.of(context).muted,
                      ),
                    ),
                  )
                : Column(
                    children: List.generate(controller.exclusions.length, (i) {
                      final rule = controller.exclusions[i];
                      return Column(
                        children: [
                          if (i > 0)
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: SiftixPalette.of(context).divider,
                            ),
                          ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(
                              16,
                              4,
                              8,
                              4,
                            ),
                            title: Text(
                              rule.pathPrefix,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: SiftixPalette.of(context).ink,
                              ),
                            ),
                            subtitle: Text(
                              '${rule.moduleScopes == null ? 'All tools' : '${rule.moduleScopes!.length} tools'} · ${rule.note}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: SiftixPalette.of(context).muted,
                              ),
                            ),
                            trailing:
                                CleanerController.isMandatoryExclusion(rule)
                                ? Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SiftixPalette.of(context)
                                          .greenSoft,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      'Always protected',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: SiftixPalette.of(context).green,
                                      ),
                                    ),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Switch(
                                        value: rule.enabled,
                                        onChanged: (_) => controller
                                            .toggleExclusionRule(rule.id),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: SiftixPalette.of(context)
                                              .muted,
                                        ),
                                        onPressed: () => controller
                                            .removeExclusionRule(rule.id),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      );
                    }),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Text('About & Legal', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Material(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AboutCollaborateScreen(
                        onReplayOnboarding: controller.replayOnboarding,
                      ),
                    ),
                  ),
                  leading: Icon(
                    Icons.handshake_outlined,
                    color: SiftixPalette.of(context).ink,
                  ),
                  title: const Text(
                    'Open Source & Collaborate',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'GitHub repo, issues, GPL-3.0 & contributors',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixPalette.of(context).mutedLight,
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixPalette.of(context).divider,
                ),
                ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LegalDocumentScreen(
                        title: 'Terms & Conditions',
                        subtitle: 'Tuya Cleaner · GPL-3.0 open-source terms',
                        sections: LegalDocuments.termsConditions,
                        externalUrl: LegalDocuments.licenseUrl,
                      ),
                    ),
                  ),
                  leading: Icon(
                    Icons.description_outlined,
                    color: SiftixPalette.of(context).ink,
                  ),
                  title: const Text(
                    'Terms & Conditions',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixPalette.of(context).mutedLight,
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixPalette.of(context).divider,
                ),
                ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LegalDocumentScreen(
                        title: 'Privacy Policy',
                        subtitle:
                            'Tuya Cleaner · Local-first privacy guarantee',
                        sections: LegalDocuments.privacyPolicy,
                        externalUrl: LegalDocuments.repoUrl,
                      ),
                    ),
                  ),
                  leading: Icon(
                    Icons.privacy_tip_outlined,
                    color: SiftixPalette.of(context).ink,
                  ),
                  title: const Text(
                    'Privacy Policy',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixPalette.of(context).mutedLight,
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixPalette.of(context).divider,
                ),
                ListTile(
                  onTap: () {
                    controller.markFeatureTourSeen();
                    showFeatureTour(context);
                  },
                  leading: Icon(
                    Icons.explore_outlined,
                    color: SiftixPalette.of(context).ink,
                  ),
                  title: const Text(
                    'Replay app tour',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'A short guide to tabs and cleanup',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixPalette.of(context).mutedLight,
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixPalette.of(context).divider,
                ),
                ListTile(
                  onTap: controller.replayOnboarding,
                  leading: Icon(
                    Icons.waving_hand_outlined,
                    color: SiftixPalette.of(context).ink,
                  ),
                  title: const Text(
                    'Replay Welcome & Permissions',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixPalette.of(context).mutedLight,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showAddExclusionDialog(
    BuildContext context,
    CleanerController controller,
  ) {
    final pathCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    const scopeLabels = <String, String>{
      'appCleaner': 'App Cleaner',
      'deduplicator': 'Deduplicator',
      'corpseFinder': 'Corpse Finder',
      'systemCleaner': 'System Cleaner',
      'storageAnalyzer': 'Storage',
      'mediaSqueeze': 'Media Squeeze',
      'largeFiles': 'Large Files',
      'swiper': 'Swiper',
      'messengerJunk': 'Messenger Junk',
    };
    final selectedScopes = scopeLabels.keys.toSet();
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) => AlertDialog(
            backgroundColor: SiftixPalette.of(context).surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Protect Path',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: pathCtrl,
                    decoration: const InputDecoration(
                      hintText: '/DCIM/Camera',
                      labelText: 'Folder or path keyword',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Keep original photos safe',
                      labelText: 'Note (optional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Apply to tools', style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 0,
                    children: scopeLabels.entries.map((entry) {
                      final selected = selectedScopes.contains(entry.key);
                      return FilterChip(
                        label: Text(entry.value),
                        selected: selected,
                        onSelected: (value) => setDialogState(() {
                          if (value) {
                            selectedScopes.add(entry.key);
                          } else if (selectedScopes.length > 1) {
                            selectedScopes.remove(entry.key);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SiftixPalette.of(context).ink,
                ),
                onPressed: () {
                  controller.addExclusionRule(
                    pathPrefix: pathCtrl.text,
                    note: noteCtrl.text,
                    moduleScopes: selectedScopes.length == scopeLabels.length
                        ? null
                        : selectedScopes,
                  );
                  Navigator.pop(dialogCtx);
                },
                child: const Text('Save'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    final bridge = NativeStorageBridge();
    final res = await bridge.getLatestRelease();
    if (!context.mounted) return;

    final ok = (res['ok'] as bool?) ?? false;
    final current = (res['currentVersion'] as String?) ?? '1.0.0';
    final latestTag = (res['latestTag'] as String?) ?? '';
    final apkUrl = (res['apkUrl'] as String?) ?? '';
    final releaseUrl = (res['releaseUrl'] as String?) ?? '';
    final noPublishedRelease = (res['noPublishedRelease'] as bool?) ?? false;
    final hasUpdate =
        ok && latestTag.isNotEmpty && isNewerVersion(latestTag, current);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: SiftixPalette.of(context).surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            !ok
                ? noPublishedRelease
                      ? 'No published release yet'
                      : 'Update Check'
                : hasUpdate
                ? 'Update Available ($latestTag)'
                : 'Up to Date',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: Text(
            !ok
                ? noPublishedRelease
                      ? 'Tuya does not have a published GitHub release yet. You can check the Releases page for future builds.'
                      : '${res['message'] ?? 'Unable to check releases.'}'
                : hasUpdate
                ? 'Installed: v$current\nLatest: $latestTag\n\nDownload and tap the APK to update Tuya directly without losing data.'
                : 'You are already running the latest version (v$current).',
            style: TextStyle(
              fontSize: 13,
              color: SiftixPalette.of(context).inkSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Close'),
            ),
            if (hasUpdate && apkUrl.isNotEmpty)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SiftixPalette.of(context).ink,
                ),
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  bridge.openUrl(apkUrl);
                },
                child: const Text('Download APK'),
              ),
            if (noPublishedRelease && releaseUrl.isNotEmpty)
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  bridge.openUrl(releaseUrl);
                },
                child: const Text('Open Releases'),
              ),
          ],
        );
      },
    );
  }
}
