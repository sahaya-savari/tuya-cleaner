import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';
import '../widgets/app_icon_preview.dart';

class AdvancedAppControlsScreen extends StatefulWidget {
  const AdvancedAppControlsScreen({super.key});

  @override
  State<AdvancedAppControlsScreen> createState() =>
      _AdvancedAppControlsScreenState();
}

class _AdvancedAppControlsScreenState extends State<AdvancedAppControlsScreen> {
  final NativeStorageBridge _bridge = NativeStorageBridge();
  List<InstalledAppInfo> _apps = const [];
  bool _loading = true;
  String _query = '';
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await _bridge.scanInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps =
          result.data.where((app) => !app.isSystem && !app.isArchived).toList()
            ..sort(
              (a, b) =>
                  a.appLabel.toLowerCase().compareTo(b.appLabel.toLowerCase()),
            );
      _loading = false;
      _status = result.message;
    });
  }

  Future<void> _changeState(InstalledAppInfo app) async {
    final enable = !app.isEnabled;
    final proceed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              enable ? 'Restore ${app.appLabel}?' : 'Freeze ${app.appLabel}?',
            ),
            content: Text(
              enable ? 'Android will re-enable this app for the current user.' : 'The app will stop and its notifications and background work may pause. Its data is kept. You can restore it from this screen. System apps, Tuya, and your current launcher and keyboard are protected.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(enable ? 'Restore app' : 'Freeze app'),
              ),
            ],
          ),
        ) ??
        false;
    if (!proceed || !mounted) return;

    setState(
      () => _status = enable
          ? 'Restoring ${app.appLabel}…'
          : 'Freezing ${app.appLabel}…',
    );
    final result = await _bridge.setUserAppEnabled(
      app.packageName,
      enabled: enable,
    );
    if (!mounted) return;
    final actionStatus =
        result['message']?.toString() ?? 'App state not changed.';
    await _load();
    if (mounted) setState(() => _status = actionStatus);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final query = _query.trim().toLowerCase();
    final apps = _apps.where((app) {
      return query.isEmpty ||
          app.appLabel.toLowerCase().contains(query) ||
          app.packageName.toLowerCase().contains(query);
    }).toList();
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: const Text('Advanced app controls'),
        backgroundColor: palette.canvas,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Refresh apps',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    labelText: 'Find a user app',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Requires Shizuku authorization. Freezing pauses the app but keeps its data. Tuya protects system apps, itself, your current launcher, and keyboard.',
                  style: TextStyle(fontSize: 12, color: palette.inkSecondary),
                ),
                if (_status != null) ...[
                  const SizedBox(height: 8),
                  Text(_status!, style: TextStyle(color: palette.inkSecondary)),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : apps.isEmpty
                ? Center(
                    child: Text(
                      _apps.isEmpty
                          ? 'No user apps are available.'
                          : 'No matching apps.',
                      style: TextStyle(color: palette.inkSecondary),
                    ),
                  )
                : ListView.builder(
                    itemCount: apps.length,
                    itemBuilder: (context, index) {
                      final app = apps[index];
                      return ListTile(
                        leading: AppIconPreview(
                          bridge: _bridge,
                          packageName: app.packageName,
                          size: 44,
                        ),
                        title: Text(app.appLabel),
                        subtitle: Text(
                          app.isEnabled
                              ? 'Enabled'
                              : 'Frozen · ${app.packageName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: OutlinedButton(
                          onPressed: () => _changeState(app),
                          child: Text(app.isEnabled ? 'Freeze' : 'Restore'),
                        ),
                        onTap: () => _changeState(app),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
