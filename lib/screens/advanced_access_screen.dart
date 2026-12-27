import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';
import 'advanced_app_controls_screen.dart';

class AdvancedAccessScreen extends StatefulWidget {
  const AdvancedAccessScreen({super.key});

  @override
  State<AdvancedAccessScreen> createState() => _AdvancedAccessScreenState();
}

class _AdvancedAccessScreenState extends State<AdvancedAccessScreen> {
  final NativeStorageBridge _bridge = NativeStorageBridge();
  DeviceCapabilities _caps = const DeviceCapabilities();
  bool _loading = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final result = await _bridge.getCapabilities();
    if (!mounted) return;
    setState(() {
      _caps = result.data;
      _loading = false;
    });
  }

  Future<void> _openAccessibilitySettings() async {
    final enable = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Enable the guided cache helper?'),
        content: const Text(
          'Tuya can guide a cache-only batch through Android Settings after you enable its service. It runs only when you start a batch, shows each app in turn, and never taps Clear storage, Uninstall, or confirmation buttons. You can stop it from Android Accessibility settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Open Accessibility settings'),
          ),
        ],
      ),
    );
    if (enable != true) return;
    await _bridge.openAccessibilitySettings();
  }

  Future<void> _requestShizuku() async {
    if (_caps.shizukuRunning) {
      final requested = await _bridge.requestShizukuPermission();
      if (mounted) {
        setState(() {
          _message = requested
              ? 'Return here after approving the request in Shizuku.'
              : 'Could not request access. Start Shizuku and try again.';
        });
      }
    } else if (_caps.shizukuInstalled) {
      final opened = await _bridge.openShizukuApp();
      if (mounted && !opened) {
        setState(() => _message = 'Open Shizuku and start its wireless debugging service, then return here.');
      }
    } else if (mounted) {
      setState(() => _message = 'Shizuku is optional. Install it from its official source to use advanced Android/data access.');
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final shizukuStatus = !_caps.shizukuInstalled
        ? 'Not installed'
        : !_caps.shizukuRunning
        ? 'Installed, not running'
        : !_caps.shizukuPermissionGranted
        ? 'Running, permission not granted'
        : _caps.shizukuServiceBound
        ? 'Connected'
        : 'Authorized';
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: const Text('Advanced Access'),
        backgroundColor: palette.canvas,
        surfaceTintColor: Colors.transparent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Text(
                  'Optional tools for people who need extra Android access. Tuya works without these permissions.',
                  style: TextStyle(color: palette.inkSecondary),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(_message!, style: TextStyle(color: palette.ink)),
                ],
                const SizedBox(height: 16),
                _section(
                  context,
                  title: 'Android permissions',
                  children: [
                    _accessTile(
                      context,
                      icon: Icons.query_stats_rounded,
                      title: 'Usage access',
                      subtitle: _caps.hasUsageAccess
                          ? 'Granted'
                          : 'Lets Tuya show per-app storage estimates.',
                      onTap: _bridge.openUsageAccessSettings,
                    ),
                    _accessTile(
                      context,
                      icon: Icons.folder_open_rounded,
                      title: 'All-files access',
                      subtitle: _caps.hasAllFilesAccess
                          ? 'Granted'
                          : 'Optional. Android controls which folders are visible.',
                      onTap: _bridge.openAllFilesSettings,
                    ),
                    _accessTile(
                      context,
                      icon: Icons.photo_library_outlined,
                      title: 'Media access',
                      subtitle: _caps.hasMediaPermission
                          ? 'Granted'
                          : 'Needed for photo and video review tools.',
                      onTap: () async {
                        await _bridge.requestRuntimePermissions();
                        await _refresh();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _section(
                  context,
                  title: 'Optional advanced services',
                  children: [
                    ListTile(
                      leading: const Icon(Icons.hub_outlined),
                      title: const Text('Shizuku'),
                      subtitle: Text(shizukuStatus),
                      trailing: OutlinedButton(
                        onPressed: _requestShizuku,
                        child: Text(
                          !_caps.shizukuInstalled
                              ? 'Setup'
                              : !_caps.shizukuRunning
                              ? 'Open'
                              : !_caps.shizukuPermissionGranted
                              ? 'Authorize'
                              : 'Refresh',
                        ),
                      ),
                    ),
                    _accessTile(
                      context,
                      icon: Icons.pause_circle_outline_rounded,
                      title: 'Freeze or restore user apps',
                      subtitle: 'Shizuku only. System apps are protected.',
                      onTap: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => const AdvancedAppControlsScreen(),
                          ),
                        );
                        await _refresh();
                      },
                    ),
                    _accessTile(
                      context,
                      icon: Icons.cleaning_services_outlined,
                      title: 'Guided cache helper',
                      subtitle: _caps.accessibilityEnabled
                          ? 'Enabled. It runs only after you start a reviewed batch.'
                          : 'Off. Requires explicit Android Accessibility opt-in.',
                      onTap: _openAccessibilitySettings,
                    ),
                    SwitchListTile(
                      value: _caps.uninstallWatcherEnabled,
                      onChanged: (value) async {
                        await _bridge.setUninstallWatcherEnabled(value);
                        await _refresh();
                      },
                      title: const Text('Uninstall watcher'),
                      subtitle: const Text(
                        'Record public leftover folders after an app is removed.',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    'Shizuku and the guided helper are optional. Private app data remains protected by Android and is not included in scans.',
                    style: TextStyle(fontSize: 12, color: palette.inkSecondary),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _section(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) =>
      Container(
        decoration: BoxDecoration(
          color: SiftixPalette.of(context).surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SiftixPalette.of(context).border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ...children,
          ],
        ),
      );

  Widget _accessTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: onTap,
      );
}
