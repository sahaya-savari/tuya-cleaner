import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/cleaner_modules.dart';
import '../models/storage_models.dart';
import '../services/native_storage_bridge.dart';
import '../state/cleaner_controller.dart';
import '../theme/siftix_theme.dart';
import '../widgets/quick_action_sheet.dart';

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, required this.controller});

  final CleanerController controller;

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<({String label, String date})> _currentWeekDays() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return List.generate(7, (i) {
      final d = monday.add(Duration(days: i));
      return (label: _dayLabels[i], date: '${d.day}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final tasks = controller.schedulesForSelectedDay;
    final days = _currentWeekDays();
    final now = DateTime.now();
    final monthLabel = '${_monthNames[now.month - 1]} ${now.year}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        SiftixSpacing.screen,
        SiftixSpacing.md,
        SiftixSpacing.screen,
        132,
      ),
      children: [
        // Top Header (matches right screen of reference image)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _HeaderCircleBtn(
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => controller.setTab(0),
            ),
            Expanded(
              child: Text(
                'Schedule',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: SiftixPalette.of(context).ink,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            _HeaderCircleBtn(
              icon: Icons.more_horiz_rounded,
              onTap: () => showAddScheduleDialog(context, controller),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _LiveSchedulerStatusCard(controller: controller),
        const SizedBox(height: 16),

        // Month selector + Device chip
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: SiftixSpacing.xs,
            runSpacing: SiftixSpacing.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    monthLabel,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: SiftixPalette.of(context).ink,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.unfold_more_rounded,
                    size: 16,
                    color: SiftixPalette.of(context).muted,
                  ),
                ],
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.52,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SiftixPalette.of(context).surface,
                    borderRadius: BorderRadius.circular(SiftixRadii.pill),
                  ),
                  child: Text(
                    controller.currentDevice.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: SiftixPalette.of(context).inkSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 7-Day Horizontal Strip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(days.length, (i) {
            final active = controller.selectedDayIndex == i;
            return GestureDetector(
              onTap: () => controller.setSelectedDay(i),
              child: Container(
                width: 44,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: active
                      ? SiftixPalette.of(context).surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: active ? SiftixShadows.card : null,
                ),
                child: Column(
                  children: [
                    Text(
                      days[i].label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: active
                            ? SiftixPalette.of(context).ink
                            : SiftixPalette.of(context).mutedLight,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      days[i].date,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active
                            ? SiftixPalette.of(context).ink
                            : SiftixPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 24),

        // Vertical Hourly Timeline
        if (tasks.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: SiftixPalette.of(context).surface,
              borderRadius: BorderRadius.circular(SiftixRadii.card),
              boxShadow: SiftixShadows.card,
            ),
            child: Column(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 32,
                  color: SiftixPalette.of(context).mutedLight,
                ),
                const SizedBox(height: 8),
                Text(
                  'No cleanup plan on ${days[controller.selectedDayIndex].label}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Save an in-app plan to review later. The automatic background scan above only scans and notifies; it never cleans files.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: SiftixPalette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => showAddScheduleDialog(context, controller),
                  style: FilledButton.styleFrom(
                    backgroundColor: SiftixPalette.of(context).ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SiftixRadii.pill),
                    ),
                  ),
                  child: const Text('Add plan'),
                ),
              ],
            ),
          )
        else
          ...tasks.map((task) {
            final hourLabel = task.startHour > 12
                ? '${task.startHour - 12} PM'
                : task.startHour == 12
                ? '12 PM'
                : '${task.startHour} AM';
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 44,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        hourLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: SiftixPalette.of(context).mutedLight,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _TimelineTaskCard(
                      task: task,
                      onToggleExpand: () =>
                          controller.toggleScheduleExpanded(task.id),
                      onCycleStatus: () =>
                          controller.cycleScheduleStatus(task.id),
                      onDelete: () => controller.removeScheduleTask(task.id),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _LiveSchedulerStatusCard extends StatefulWidget {
  const _LiveSchedulerStatusCard({required this.controller});

  final CleanerController controller;

  @override
  State<_LiveSchedulerStatusCard> createState() =>
      _LiveSchedulerStatusCardState();
}

class _LiveSchedulerStatusCardState extends State<_LiveSchedulerStatusCard> {
  final _bridge = NativeStorageBridge();
  SchedulerStatus? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _bridge.getSchedulerStatus();
    if (!mounted) return;
    setState(() => _status = s);
  }

  Future<void> _configureAutoScan() async {
    final current = _status ?? const SchedulerStatus();
    var enabled = current.enabled;
    var intervalHours = current.intervalHours > 0 ? current.intervalHours : 24;
    var requireCharging = current.requireCharging;
    var customInterval = !const {24, 72, 168}.contains(intervalHours);
    final intervalController = TextEditingController(text: '$intervalHours');

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: SiftixPalette.of(context).surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Configure Auto-Scan',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: enabled,
                title: const Text(
                  'Enable background scan',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Notifies you when reviewable files are found. Never deletes automatically.',
                  style: TextStyle(
                    fontSize: 11,
                    color: SiftixPalette.of(context).muted,
                  ),
                ),
                onChanged: (v) => setDialogState(() => enabled = v),
              ),
              const SizedBox(height: 8),
              const Text(
                'Repeat every',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final opt in const [
                    (24, 'Daily'),
                    (72, '3 days'),
                    (168, 'Weekly'),
                  ])
                    ChoiceChip(
                      label: Text(opt.$2),
                      selected: !customInterval && intervalHours == opt.$1,
                      onSelected: (_) => setDialogState(() {
                        customInterval = false;
                        intervalHours = opt.$1;
                      }),
                    ),
                  ChoiceChip(
                    label: const Text('Custom'),
                    selected: customInterval,
                    onSelected: (_) =>
                        setDialogState(() => customInterval = true),
                  ),
                ],
              ),
              if (customInterval) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: intervalController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Hours between scans',
                    helperText: '1-720 hours; Android may run scans later.',
                    isDense: true,
                  ),
                  onChanged: (value) => setDialogState(() {
                    final parsed = int.tryParse(value);
                    if (parsed != null) intervalHours = parsed;
                  }),
                ),
                if (intervalHours < 1 || intervalHours > 720)
                  Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Enter a value from 1 to 720 hours.',
                      style: TextStyle(
                        color: SiftixPalette.of(context).danger,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: requireCharging,
                title: const Text(
                  'Only while charging',
                  style: TextStyle(fontSize: 13),
                ),
                onChanged: (v) =>
                    setDialogState(() => requireCharging = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SiftixPalette.of(context).ink,
              ),
              onPressed: intervalHours < 1 || intervalHours > 720
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    intervalController.dispose();
    if (save != true || !mounted) return;

    widget.controller.toggleAutoClean(enabled);
    final excl = widget.controller.exclusionsFor('systemCleaner');
    await _bridge.syncSchedulerConfig(
      exclusions: excl,
      customRules: widget.controller.customRules,
    );
    await _bridge.scheduleSweep(
      enabled: enabled,
      intervalHours: intervalHours,
      requireCharging: requireCharging,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final st = _status;
    final lastText = (st != null && st.lastRunMs > 0)
        ? 'Last scan found ${st.lastCount} ${st.lastCount == 1 ? 'item' : 'items'} (${formatExactBytes(st.lastBytes)})'
        : 'No background scan completed yet';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SiftixPalette.of(context).surface,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        border: Border.all(color: SiftixPalette.of(context).border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.schedule_rounded,
            color: SiftixPalette.of(context).ink,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  st?.enabled == true
                      ? 'Auto-Scan ON (every ${st?.intervalHours ?? 24}h${st?.requireCharging == true ? ", charging" : ""})'
                      : 'Auto-Scan OFF · Paused',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  st?.enabled == true
                      ? '$lastText · Android battery rules may delay exact run time.'
                      : '$lastText · Scans only and never deletes files automatically.',
                  style: TextStyle(
                    fontSize: 11,
                    color: SiftixPalette.of(context).muted,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _configureAutoScan,
            child: const Text('Configure', style: TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleBtn extends StatelessWidget {
  const _HeaderCircleBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixPalette.of(context).surface,
      shape: const CircleBorder(),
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
          child: Icon(icon, size: 17, color: SiftixPalette.of(context).ink),
        ),
      ),
    );
  }
}

class _TimelineTaskCard extends StatelessWidget {
  const _TimelineTaskCard({
    required this.task,
    required this.onToggleExpand,
    required this.onCycleStatus,
    required this.onDelete,
  });

  final ScheduleTask task;
  final VoidCallback onToggleExpand;
  final VoidCallback onCycleStatus;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SiftixPalette.of(context).surface,
      borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
      child: InkWell(
        onTap: onToggleExpand,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 13, 14, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 3,
                    height: 36,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      color: task.status.accentColorFor(
                        SiftixPalette.of(context),
                      ),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                task.title,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: SiftixPalette.of(context).ink,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: onCycleStatus,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: SiftixPalette.of(context).surfaceSoft,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Icon(
                                  Icons.more_horiz_rounded,
                                  size: 14,
                                  color: SiftixPalette.of(context).muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Semantics(
                              label: 'Remove schedule ${task.title}',
                              button: true,
                              child: GestureDetector(
                                onTap: onDelete,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SiftixPalette.of(context)
                                        .surfaceSoft,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 14,
                                    color: SiftixPalette.of(context).muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          task.status.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: SiftixPalette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 13),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: SiftixSpacing.xs,
                  runSpacing: SiftixSpacing.xs,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: task.categories
                          .map(
                            (cat) => Container(
                              width: 24,
                              height: 24,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                color: cat
                                    .tintFor(SiftixPalette.of(context))
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                cat.icon,
                                size: 12,
                                color: cat.tintFor(SiftixPalette.of(context)),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: SiftixPalette.of(context).mutedLight,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          task.timeRange,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: SiftixPalette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (task.expanded)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 12, left: 13),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: SiftixPalette.of(context).surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: SiftixPalette.of(context).divider,
                    ),
                  ),
                  child: Text(
                    task.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: SiftixPalette.of(context).inkSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
