import 'package:material_ui/material_ui.dart';

import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';

Future<void> showCleanupResultSheet(
  BuildContext context,
  CleanupOutcome outcome, {
  String title = 'Cleanup complete',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (sheetContext) {
      final palette = SiftixPalette.of(sheetContext);
      final succeeded = outcome.deleted + outcome.trashed;
      final rows = [
        ('Deleted', outcome.deleted, Icons.delete_outline_rounded),
        ('Moved to Trash', outcome.trashed, Icons.restore_from_trash_rounded),
        ('Skipped', outcome.skipped, Icons.do_not_disturb_on_outlined),
        ('Failed', outcome.failed, Icons.error_outline_rounded),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: succeeded > 0
                          ? palette.greenSoft
                          : palette.orangeSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      succeeded > 0
                          ? Icons.done_rounded
                          : Icons.info_outline_rounded,
                      color: succeeded > 0 ? palette.green : palette.orange,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(sheetContext).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          succeeded > 0
                              ? '$succeeded item${succeeded == 1 ? '' : 's'} handled'
                              : 'Nothing was removed. Your files are still there.',
                          style: Theme.of(sheetContext).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Icon(row.$3, size: 20, color: palette.muted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          row.$1,
                          style: Theme.of(sheetContext).textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        '${row.$2}',
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              Divider(color: palette.divider, height: 16),
              Row(
                children: [
                  Icon(Icons.savings_outlined, size: 20, color: palette.green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Bytes freed',
                      style: Theme.of(sheetContext).textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    _formatBytes(outcome.bytesFreed),
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
