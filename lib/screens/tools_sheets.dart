import 'package:material_ui/material_ui.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';

Future<void> showCustomRulesSheet(
  BuildContext context,
  CleanerController controller,
  NativeStorageBridge bridge,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SiftixPalette.of(context).canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return ListenableBuilder(
        listenable: controller,
        builder: (_, _) {
          final rules = controller.customRules;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: rules.isEmpty ? 0.36 : 0.65,
            minChildSize: 0.3,
            maxChildSize: 0.9,
            builder: (_, scrollCtrl) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Custom Cleaner Rules',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Import rule JSON',
                              onPressed: () async {
                                final raw = await bridge.importBackupJson();
                                if (!ctx.mounted || raw == null) return;
                                final ok = controller.importCustomRulesJson(raw);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(ok ? 'Custom rules imported.' : 'Invalid custom-rules JSON.')),
                                );
                              },
                              icon: const Icon(Icons.file_open_outlined),
                            ),
                            IconButton(
                              tooltip: 'Export rule JSON',
                              onPressed: () async {
                                final ok = await bridge.exportBackupJson(
                                  controller.exportCustomRulesJson(),
                                  fileName: 'tuya_custom_rules.json',
                                );
                                if (!ctx.mounted) return;
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(ok ? 'Custom rules exported.' : 'Custom rule export cancelled.')),
                                );
                              },
                              icon: const Icon(Icons.file_download_outlined),
                            ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: SiftixPalette.of(context).ink,
                              ),
                              onPressed: () => _showAddCustomRuleDialog(ctx, controller),
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: const Text('Add'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: rules.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.rule_rounded,
                                    size: 32,
                                    color: SiftixPalette.of(context).mutedLight,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'No custom rules yet. Match by extension (e.g. bak, old) or filename keyword.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: SiftixPalette.of(context).muted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              controller: scrollCtrl,
                              itemCount: rules.length,
                              itemBuilder: (_, i) {
                                final r = rules[i];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: SiftixPalette.of(context).surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: SiftixPalette.of(context).border,
                                    ),
                                  ),
                                  child: ListTile(
                                    title: Text(
                                      r.name,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'ext: ${r.extensions.isEmpty ? "any" : r.extensions.join(", ")} · name: ${r.nameContains.isEmpty ? "any" : r.nameContains} · ≥${r.minAgeDays}d',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: SiftixPalette.of(context).muted,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Switch(
                                          value: r.enabled,
                                          onChanged: (_) =>
                                              controller.toggleCustomRule(r.id),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () =>
                                              controller.removeCustomRule(r.id),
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
            },
          );
        },
      );
    },
  );
}

Future<void> _showAddCustomRuleDialog(
  BuildContext context,
  CleanerController controller,
) async {
  final nameCtrl = TextEditingController();
  final extCtrl = TextEditingController();
  final matchCtrl = TextEditingController();
  final patternCtrl = TextEditingController();
  final sizeCtrl = TextEditingController(text: '0');
  final ageCtrl = TextEditingController(text: '0');
  var patternMode = 'contains';
  var targetType = 'files';

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return AlertDialog(
        backgroundColor: SiftixPalette.of(context).surface,
        title: const Text(
          'New Custom Rule',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Rule name'),
            ),
            TextField(
              controller: extCtrl,
              decoration: const InputDecoration(
                labelText: 'Extensions (comma separated)',
                hintText: 'bak, old, dmp',
              ),
            ),
            TextField(
              controller: matchCtrl,
              decoration: const InputDecoration(
                labelText: 'Filename contains (optional)',
                hintText: 'crash_report',
              ),
            ),
            TextField(
              controller: patternCtrl,
              decoration: const InputDecoration(
                labelText: 'Filename or folder pattern (optional)',
                hintText: 'Glob: *.tmp  ·  Regex: ^cache_.*',
              ),
            ),
            StatefulBuilder(
              builder: (ctx, setDialogState) => Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: patternMode,
                      decoration: const InputDecoration(labelText: 'Match'),
                      items: const [
                        DropdownMenuItem(value: 'contains', child: Text('Contains')),
                        DropdownMenuItem(value: 'glob', child: Text('Glob')),
                        DropdownMenuItem(value: 'regex', child: Text('Regex')),
                      ],
                      onChanged: (value) => setDialogState(() => patternMode = value ?? 'contains'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: targetType,
                      decoration: const InputDecoration(labelText: 'Target'),
                      items: const [
                        DropdownMenuItem(value: 'files', child: Text('Files')),
                        DropdownMenuItem(value: 'folders', child: Text('Folders')),
                        DropdownMenuItem(value: 'both', child: Text('Both')),
                      ],
                      onChanged: (value) => setDialogState(() => targetType = value ?? 'files'),
                    ),
                  ),
                ],
              ),
            ),
            TextField(
              controller: sizeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minimum size (MB)'),
            ),
            TextField(
              controller: ageCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Minimum age (days)',
              ),
            ),
              ],
            ),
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
              final exts = extCtrl.text
                  .split(',')
                  .map((e) => e.trim().replaceFirst('.', '').toLowerCase())
                  .where((e) => e.isNotEmpty)
                  .toList();
              final rule = CustomCleanerRule(
                id: 'cr_${DateTime.now().millisecondsSinceEpoch}',
                name: nameCtrl.text.trim().isEmpty
                    ? 'Custom Rule'
                    : nameCtrl.text.trim(),
                extensions: exts,
                nameContains: matchCtrl.text.trim(),
                namePattern: patternCtrl.text.trim(),
                namePatternMode: patternMode,
                targetType: targetType,
                minSizeBytes: (int.tryParse(sizeCtrl.text.trim()) ?? 0)
                    .clamp(0, 1 << 30) * 1024 * 1024,
                minAgeDays: int.tryParse(ageCtrl.text.trim()) ?? 0,
              );
              controller.addCustomRule(rule);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      );
    },
  );
}

Future<void> showReportsSheet(
  BuildContext context,
  CleanerController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SiftixPalette.of(context).canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return ListenableBuilder(
        listenable: controller,
        builder: (_, _) {
          final reports = controller.reports;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: reports.isEmpty ? 0.34 : 0.6,
            minChildSize: 0.28,
            maxChildSize: 0.88,
            builder: (_, scrollCtrl) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Cleaning Reports',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (reports.isNotEmpty)
                          TextButton(
                            onPressed: controller.clearReports,
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: reports.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    size: 32,
                                    color: SiftixPalette.of(context).mutedLight,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'No cleaning reports yet. Completed actions appear here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: SiftixPalette.of(context).muted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              controller: scrollCtrl,
                              itemCount: reports.length,
                              itemBuilder: (_, i) {
                                final rep = reports[i];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: SiftixPalette.of(context).surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: SiftixPalette.of(context).border,
                                    ),
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    title: Text(
                                      rep.tool,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      rep.summary,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: SiftixPalette.of(context).muted,
                                      ),
                                    ),
                                    trailing: Text(
                                      formatExactBytes(rep.bytesFreed),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: SiftixPalette.of(context).green,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}
