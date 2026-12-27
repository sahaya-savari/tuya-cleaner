import 'package:material_ui/material_ui.dart';

import '../models/storage_models.dart';
import '../screens/app_control_screen.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';

Future<void> showQuickActionSheet(
  BuildContext context,
  CleanerController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        decoration: BoxDecoration(
          color: SiftixPalette.of(context).surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: SiftixShadows.floatingNav,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: SiftixPalette.of(context).surfaceMuted,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Quick Actions',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Active device: ${controller.currentDevice.name}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              _ActionRow(
                icon: Icons.radar_rounded,
                iconBg: SiftixPalette.of(context).orangeSoft,
                iconColor: SiftixPalette.of(context).orange,
                title: 'Scan Phone',
                subtitle: 'Check real cache, leftovers & temp files',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  controller.setTab(0);
                  controller.runQuickScan();
                },
              ),
              const SizedBox(height: 10),
              _ActionRow(
                icon: Icons.schedule_rounded,
                iconBg: SiftixPalette.of(context).greenSoft,
                iconColor: SiftixPalette.of(context).green,
                title: 'Cleanup Planner',
                subtitle: 'Save in-app plans to review cleanup tasks',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showAddScheduleDialog(context, controller);
                },
              ),
              const SizedBox(height: 10),
              _ActionRow(
                icon: Icons.apps_rounded,
                iconBg: SiftixPalette.of(context).blueSoft,
                iconColor: SiftixPalette.of(context).blue,
                title: 'AppControl',
                subtitle: 'Inspect installed apps, sizes & APK export',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          AppControlScreen(bridge: NativeStorageBridge()),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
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
      color: SiftixPalette.of(context).surfaceSoft,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: iconColor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: SiftixPalette.of(context).mutedLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showAddScheduleDialog(
  BuildContext context,
  CleanerController controller,
) {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  var selectedHour = 16;
  final selectedCats = <CleanupCategoryId>{CleanupCategoryId.cache};

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).surface,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add Cleanup Plan',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: _inputDecoration(
                      context,
                      'Plan title (e.g., Review app caches)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: _inputDecoration(
                      context,
                      'Short note (optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Start hour',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [9, 11, 14, 16, 19].map((h) {
                      final active = selectedHour == h;
                      final label = h > 12 ? '${h - 12} PM' : '$h AM';
                      return ChoiceChip(
                        label: Text(label),
                        selected: active,
                        selectedColor: SiftixPalette.of(context).ink,
                        labelStyle: TextStyle(
                          color: active
                              ? contrastForeground(
                                  SiftixPalette.of(context).ink,
                                )
                              : SiftixPalette.of(context).ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        backgroundColor: SiftixPalette.of(context).surfaceSoft,
                        side: BorderSide.none,
                        onSelected: (_) =>
                            setModalState(() => selectedHour = h),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Targets',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: CleanupCategoryId.values.take(4).map((cat) {
                      final active = selectedCats.contains(cat);
                      return FilterChip(
                        label: Text(cat.title),
                        selected: active,
                        selectedColor: SiftixPalette.of(context).orangeSoft,
                        checkmarkColor: SiftixPalette.of(context).orange,
                        labelStyle: TextStyle(
                          color: active
                              ? SiftixPalette.of(context).orange
                              : SiftixPalette.of(context).ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        backgroundColor: SiftixPalette.of(context).surfaceSoft,
                        side: BorderSide.none,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedCats.add(cat);
                            } else if (selectedCats.length > 1) {
                              selectedCats.remove(cat);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: SiftixPalette.of(context).ink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(SiftixRadii.pill),
                        ),
                      ),
                      onPressed: () {
                        controller.addScheduleTask(
                          title: titleCtrl.text,
                          description: descCtrl.text,
                          startHour: selectedHour,
                          categories: selectedCats.toList(),
                        );
                        controller.setTab(2);
                        Navigator.pop(sheetCtx);
                      },
                      child: const Text(
                        'Save Plan',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> showAddDeviceDialog(
  BuildContext context,
  CleanerController controller,
) {
  final nameCtrl = TextEditingController();
  var selectedType = DeviceType.androidPhone;
  var capacity = 128.0;

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).surface,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add Device',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: _inputDecoration(
                      context,
                      'Device name (e.g., Galaxy S25)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Type', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: DeviceType.values.map((t) {
                      final active = selectedType == t;
                      return ChoiceChip(
                        avatar: Icon(
                          t.icon,
                          size: 15,
                          color: active
                              ? contrastForeground(
                                  SiftixPalette.of(context).ink,
                                )
                              : SiftixPalette.of(context).ink,
                        ),
                        label: Text(t.label),
                        selected: active,
                        selectedColor: SiftixPalette.of(context).ink,
                        labelStyle: TextStyle(
                          color: active
                              ? contrastForeground(
                                  SiftixPalette.of(context).ink,
                                )
                              : SiftixPalette.of(context).ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        backgroundColor: SiftixPalette.of(context).surfaceSoft,
                        side: BorderSide.none,
                        onSelected: (_) =>
                            setModalState(() => selectedType = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Capacity: ${capacity.round()} GB',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Slider(
                    value: capacity,
                    min: 64,
                    max: 512,
                    divisions: 7,
                    activeColor: SiftixPalette.of(context).ink,
                    onChanged: (v) => setModalState(() => capacity = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: SiftixPalette.of(context).ink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(SiftixRadii.pill),
                        ),
                      ),
                      onPressed: () {
                        controller.addDeviceProfile(
                          name: nameCtrl.text,
                          type: selectedType,
                          totalStorageGb: capacity,
                        );
                        Navigator.pop(sheetCtx);
                      },
                      child: const Text(
                        'Add Device',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

InputDecoration _inputDecoration(BuildContext context, String hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: SiftixPalette.of(context).mutedLight,
      fontSize: 13.5,
    ),
    filled: true,
    fillColor: SiftixPalette.of(context).surfaceSoft,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
  );
}
