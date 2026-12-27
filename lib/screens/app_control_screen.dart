import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';
import '../widgets/tuya_motion.dart';
import '../widgets/app_icon_preview.dart';

class AppControlScreen extends StatefulWidget {
  const AppControlScreen({super.key, required this.bridge});

  final NativeStorageBridge bridge;

  @override
  State<AppControlScreen> createState() => _AppControlScreenState();
}

class _AppControlScreenState extends State<AppControlScreen> {
  List<InstalledAppInfo> _apps = const [];
  bool _loading = true;
  bool _showSystem = false;
  String _query = '';
  String _sortBy = 'size';
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.bridge.scanInstalledApps().timeout(
        const Duration(seconds: 20),
      );
      if (!mounted) return;
      setState(() {
        _apps = res.data;
        _loading = false;
        _status = res.supported ? null : 'AppControl runs on Android devices.';
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Reading installed apps took too long on this device. Tap Retry to try again.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load installed apps: $e';
      });
    }
  }

  List<InstalledAppInfo> get _filtered {
    final q = _query.trim().toLowerCase();
    final list = _apps.where((app) {
      if (!_showSystem && app.isSystem) return false;
      if (q.isEmpty) return true;
      return app.appLabel.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();

    switch (_sortBy) {
      case 'cache':
        list.sort((a, b) => b.cacheBytes.compareTo(a.cacheBytes));
      case 'name':
        list.sort((a, b) => a.appLabel.compareTo(b.appLabel));
      case 'used':
        list.sort((a, b) => b.lastTimeUsedMs.compareTo(a.lastTimeUsedMs));
      default:
        list.sort((a, b) {
          final sa = a.totalBytes > 0 ? a.totalBytes : a.apkSizeBytes;
          final sb = b.totalBytes > 0 ? b.totalBytes : b.apkSizeBytes;
          return sb.compareTo(sa);
        });
    }
    return list;
  }

  Future<void> _showAppActions(InstalledAppInfo app) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SiftixPalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIconPreview(
                      bridge: widget.bridge,
                      packageName: app.packageName,
                      size: 52,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        app.appLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '${app.packageName} · v${app.versionName}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: SiftixPalette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Open Android App Info'),
                  subtitle: const Text(
                    'Review storage, clear cache, or force stop',
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.bridge.openAppSettings(app.packageName);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.archive_outlined),
                  title: Text(
                    'Export APK (${formatExactBytes(app.apkSizeBytes)})',
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await widget.bridge.exportApk(app.packageName);
                    if (!mounted) return;
                    setState(() {
                      _status = ok
                          ? 'Exported ${app.packageName}.apk'
                          : 'APK export cancelled or failed.';
                    });
                  },
                ),
                if (!app.isSystem)
                  ListTile(
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: SiftixPalette.of(context).orange,
                    ),
                    title: Text(
                      'Uninstall',
                      style: TextStyle(color: SiftixPalette.of(context).orange),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      if (await _confirmUninstall(app)) {
                        await widget.bridge.uninstallApp(app.packageName);
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _confirmUninstall(InstalledAppInfo app) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: SiftixPalette.of(context).surface,
          title: const Text('Review app before uninstalling'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconPreview(
                bridge: widget.bridge,
                packageName: app.packageName,
                size: 80,
              ),
              const SizedBox(height: 12),
              Text(
                app.appLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              SelectableText(
                '${app.packageName}\nVersion ${app.versionName}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: SiftixPalette.of(context).inkSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Android will ask for final approval. Uninstalling may remove this app’s local data.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: SiftixPalette.of(context).inkSecondary,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep app'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SiftixPalette.of(context).danger,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Continue to Android'),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final apps = _filtered;
    return Scaffold(
      backgroundColor: SiftixPalette.of(context).canvas,
      appBar: AppBar(
        backgroundColor: SiftixPalette.of(context).canvas,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _loading ? 'AppControl' : 'AppControl (${apps.length})',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadApps,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search apps or package name...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      label: Text(
                        _showSystem ? 'System apps: ON' : 'System apps',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _showSystem
                              ? contrastForeground(
                                  SiftixPalette.of(context).ink,
                                )
                              : SiftixPalette.of(context).inkSecondary,
                        ),
                      ),
                      selected: _showSystem,
                      selectedColor: SiftixPalette.of(context).ink,
                      backgroundColor: SiftixPalette.of(context).surface,
                      checkmarkColor: contrastForeground(
                        SiftixPalette.of(context).ink,
                      ),
                      side: BorderSide(
                        color: _showSystem
                            ? SiftixPalette.of(context).ink
                            : SiftixPalette.of(context).border,
                      ),
                      onSelected: (v) => setState(() => _showSystem = v),
                    ),
                    const Spacer(),
                    DropdownButton<String>(
                      value: _sortBy,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: 'size',
                          child: Text('Sort: Size'),
                        ),
                        DropdownMenuItem(
                          value: 'cache',
                          child: Text('Sort: Cache'),
                        ),
                        DropdownMenuItem(
                          value: 'used',
                          child: Text('Sort: Last used'),
                        ),
                        DropdownMenuItem(
                          value: 'name',
                          child: Text('Sort: Name'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _sortBy = v);
                      },
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Sizes show APK + app data when Usage Access is granted.',
                      style: TextStyle(
                        fontSize: 11,
                        color: SiftixPalette.of(context).muted,
                      ),
                    ),
                  ),
                ),
                if (_status != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SiftixPalette.of(context).surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: SiftixPalette.of(context).border,
                      ),
                    ),
                    child: Text(_status!, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: 7,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) => idx == 0
                        ? Padding(
                            padding: EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Loading installed apps...',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: SiftixPalette.of(context).muted,
                              ),
                            ),
                          )
                        : const TuyaShimmerSkeleton(height: 68, radius: 16),
                  )
                : apps.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: TuyaEmptyState(
                      icon: _error != null
                          ? Icons.error_outline_rounded
                          : _query.trim().isNotEmpty
                          ? Icons.search_off_rounded
                          : Icons.apps_outlined,
                      title: _error != null
                          ? 'Could not load apps'
                          : _query.trim().isNotEmpty
                          ? 'No matching apps'
                          : 'No apps loaded',
                      subtitle:
                          _error ??
                          (_query.trim().isNotEmpty
                              ? 'Try another name or package keyword.'
                              : 'Tap Retry to reload installed apps.'),
                      actionLabel: _error != null || _query.trim().isEmpty
                          ? 'Retry'
                          : null,
                      onAction: _error != null || _query.trim().isEmpty
                          ? _loadApps
                          : null,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: apps.length,
                    itemBuilder: (_, idx) {
                      final app = apps[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: SiftixPalette.of(context).surface,
                          borderRadius: BorderRadius.circular(
                            SiftixRadii.cardSm,
                          ),
                          boxShadow: SiftixShadows.card,
                        ),
                        child: ListTile(
                          onTap: () => _showAppActions(app),
                          leading: AppIconPreview(
                            bridge: widget.bridge,
                            packageName: app.packageName,
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  app.appLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (app.isArchived) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SiftixPalette.of(context)
                                        .surfaceSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'ARCHIVED',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                              if (!app.isEnabled) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SiftixPalette.of(context)
                                        .surfaceSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'DISABLED',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            '${app.isEnabled ? '' : 'Frozen · '}${app.packageName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: SiftixPalette.of(context).muted,
                            ),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatExactBytes(
                                  app.totalBytes > 0
                                      ? app.totalBytes
                                      : app.apkSizeBytes,
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (app.cacheBytes > 0)
                                Text(
                                  '${formatExactBytes(app.cacheBytes)} cache',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: SiftixPalette.of(context).orange,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
