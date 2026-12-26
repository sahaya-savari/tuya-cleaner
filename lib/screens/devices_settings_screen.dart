import 'package:flutter/material.dart';

import '../models/cleaner_modules.dart';
import '../models/storage_models.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import 'legal_about_screen.dart';

class DevicesSettingsScreen extends StatelessWidget {
  const DevicesSettingsScreen({super.key, required this.controller});

  final CleanerController controller;

  @override
  Widget build(BuildContext context) {
    final devices = controller.devices;
    final activeId = controller.currentDevice.id;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 164),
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
        const SizedBox(height: 16),

        // Multi-device switcher cards
        ...devices.map((device) {
          final isSelected = device.id == activeId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: SiftixColors.surface,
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
                          ? SiftixColors.ink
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
                                  ? SiftixColors.ink
                                  : SiftixColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              device.type.icon,
                              color: isSelected
                                  ? Colors.white
                                  : SiftixColors.ink,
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
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: SiftixColors.ink,
                                  ),
                                ),
                                Text(
                                  '${device.type.label}${controller.realAndroidRelease.isNotEmpty ? " ${controller.realAndroidRelease}" : ""} · ${device.lastScanLabel}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: SiftixColors.muted,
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
                                color: SiftixColors.greenSoft,
                                borderRadius:
                                    BorderRadius.circular(SiftixRadii.pill),
                              ),
                              child: const Text(
                                'Active',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: SiftixColors.green,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${device.usedStorageGb.toStringAsFixed(1)} GB of ${device.totalStorageGb.round()} GB used',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: SiftixColors.inkSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            device.lastScanLabel.startsWith('Not scanned')
                                ? 'Not scanned yet'
                                : '${formatBytes(device.reclaimableMb)} junk',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: device.lastScanLabel
                                      .startsWith('Not scanned')
                                  ? SiftixColors.muted
                                  : SiftixColors.orange,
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
                          backgroundColor: SiftixColors.surfaceMuted,
                          color: device.usedRatio > 0.78
                              ? SiftixColors.orange
                              : SiftixColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 14),

        Text(
          'Preferences',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Material(
            color: SiftixColors.surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            clipBehavior: Clip.antiAlias,
            child: Column(
            children: [
              SwitchListTile(
                value: controller.autoCleanEnabled,
                onChanged: (value) async {
                  controller.toggleAutoClean(value);
                  final bridge = NativeStorageBridge();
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
                    intervalHours: 24,
                    requireCharging: true,
                  );
                },
                title: const Text(
                  'Scheduled Auto-Scan',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Run background scans and notify you (never deletes automatically)',
                  style: TextStyle(fontSize: 11.5, color: SiftixColors.muted),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16, color: SiftixColors.divider),
              ListTile(
                onTap: () => _checkForUpdates(context),
                leading: const Icon(
                  Icons.system_update_rounded,
                  color: SiftixColors.ink,
                ),
                title: const Text(
                  'Check for Updates',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Install the newest signed APK directly over Tuya',
                  style: TextStyle(fontSize: 11.5, color: SiftixColors.muted),
                ),
              ),
            ],
          ),
          ),
        ),
        const SizedBox(height: 18),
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
                foregroundColor: SiftixColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Always skipped by Smart Scan, SystemCleaner, Deduplicator, Large Files, and Media Squeeze.',
            style: TextStyle(fontSize: 11.5, color: SiftixColors.muted),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Material(
            color: SiftixColors.surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            clipBehavior: Clip.antiAlias,
            child: controller.exclusions.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No excluded folders yet. Tap Add to protect a path.',
                      style: TextStyle(fontSize: 12.5, color: SiftixColors.muted),
                    ),
                  )
                : Column(
                    children: List.generate(controller.exclusions.length, (i) {
                      final rule = controller.exclusions[i];
                      return Column(
                        children: [
                          if (i > 0)
                            const Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: SiftixColors.divider,
                            ),
                          ListTile(
                            contentPadding:
                                const EdgeInsets.fromLTRB(16, 4, 8, 4),
                            title: Text(
                              rule.pathPrefix,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: SiftixColors.ink,
                              ),
                            ),
                            subtitle: Text(
                              rule.note,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: SiftixColors.muted,
                              ),
                            ),
                            trailing: CleanerController.isMandatoryExclusion(rule)
                                ? Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SiftixColors.greenSoft,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: const Text(
                                      'Always protected',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: SiftixColors.green,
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
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: SiftixColors.muted,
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
        const SizedBox(height: 18),
        Text(
          'About & Legal',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Material(
            color: SiftixColors.surface,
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
                  leading: const Icon(
                    Icons.handshake_outlined,
                    color: SiftixColors.ink,
                  ),
                  title: const Text(
                    'Open Source & Collaborate',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'GitHub repo, issues, GPL-3.0 & contributors',
                    style: TextStyle(fontSize: 11.5, color: SiftixColors.muted),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixColors.mutedLight,
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixColors.divider,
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
                  leading: const Icon(
                    Icons.description_outlined,
                    color: SiftixColors.ink,
                  ),
                  title: const Text(
                    'Terms & Conditions',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixColors.mutedLight,
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixColors.divider,
                ),
                ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LegalDocumentScreen(
                        title: 'Privacy Policy',
                        subtitle: 'Tuya Cleaner · Local-first privacy guarantee',
                        sections: LegalDocuments.privacyPolicy,
                        externalUrl: LegalDocuments.repoUrl,
                      ),
                    ),
                  ),
                  leading: const Icon(
                    Icons.privacy_tip_outlined,
                    color: SiftixColors.ink,
                  ),
                  title: const Text(
                    'Privacy Policy',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixColors.mutedLight,
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: SiftixColors.divider,
                ),
                ListTile(
                  onTap: controller.replayOnboarding,
                  leading: const Icon(
                    Icons.waving_hand_outlined,
                    color: SiftixColors.ink,
                  ),
                  title: const Text(
                    'Replay Welcome & Permissions',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: SiftixColors.mutedLight,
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
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: SiftixColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Protect Path',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pathCtrl,
                decoration: const InputDecoration(
                  hintText: '/DCIM/Camera',
                  labelText: 'Folder or path keyword',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  hintText: 'Keep original photos safe',
                  labelText: 'Note (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: SiftixColors.ink),
              onPressed: () {
                controller.addExclusionRule(
                  pathPrefix: pathCtrl.text,
                  note: noteCtrl.text,
                );
                Navigator.pop(dialogCtx);
              },
              child: const Text('Save'),
            ),
          ],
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
    final hasUpdate =
        ok && latestTag.isNotEmpty && isNewerVersion(latestTag, current);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: SiftixColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            !ok
                ? 'Update Check'
                : hasUpdate
                    ? 'Update Available ($latestTag)'
                    : 'Up to Date',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: Text(
            !ok
                ? '${res['message'] ?? 'Unable to check releases.'}'
                : hasUpdate
                    ? 'Installed: v$current\nLatest: $latestTag\n\nDownload and tap the APK to update Tuya directly without losing data.'
                    : 'You are already running the latest version (v$current).',
            style: const TextStyle(fontSize: 13, color: SiftixColors.inkSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Close'),
            ),
            if (hasUpdate && apkUrl.isNotEmpty)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: SiftixColors.ink),
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  bridge.openUrl(apkUrl);
                },
                child: const Text('Download APK'),
              ),
          ],
        );
      },
    );
  }
}
