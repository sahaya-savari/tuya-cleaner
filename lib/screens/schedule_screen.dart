import 'package:flutter/material.dart';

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
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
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
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 132),
      children: [
        // Top Header (matches right screen of reference image)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _HeaderCircleBtn(
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => controller.setTab(0),
            ),
            const Text(
              'Schedule',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: SiftixColors.ink,
                letterSpacing: -0.2,
              ),
            ),
            _HeaderCircleBtn(
              icon: Icons.more_horiz_rounded,
              onTap: () => showAddScheduleDialog(context, controller),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _LiveSchedulerStatusCard(controller: controller),
        const SizedBox(height: 14),

        // Month selector + Device chip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  monthLabel,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: SiftixColors.ink,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.unfold_more_rounded,
                  size: 16,
                  color: SiftixColors.muted,
                ),
              ],
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: SiftixColors.surface,
                  borderRadius: BorderRadius.circular(SiftixRadii.pill),
                ),
                child: Text(
                  controller.currentDevice.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: SiftixColors.inkSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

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
                  color: active ? SiftixColors.surface : Colors.transparent,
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
                            ? SiftixColors.ink
                            : SiftixColors.mutedLight,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      days[i].date,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight:
                            active ? FontWeight.w700 : FontWeight.w600,
                        color: active ? SiftixColors.ink : SiftixColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),

        // Vertical Hourly Timeline
        if (tasks.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: SiftixColors.surface,
              borderRadius: BorderRadius.circular(SiftixRadii.card),
              boxShadow: SiftixShadows.card,
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.event_available_rounded,
                  size: 32,
                  color: SiftixColors.mutedLight,
                ),
                const SizedBox(height: 10),
                Text(
                  'No auto-cleans on ${days[controller.selectedDayIndex].label}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap Add schedule below to configure a sweep for ${days[controller.selectedDayIndex].label}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: SiftixColors.muted),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => showAddScheduleDialog(context, controller),
                  style: FilledButton.styleFrom(
                    backgroundColor: SiftixColors.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SiftixRadii.pill),
                    ),
                  ),
                  child: const Text('Add schedule'),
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
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: SiftixColors.mutedLight,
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

  @override
  Widget build(BuildContext context) {
    final st = _status;
    final lastText = (st != null && st.lastRunMs > 0)
        ? 'Last run found ${st.lastCount} item(s) (${formatExactBytes(st.lastBytes)})'
        : 'No background scan completed yet';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SiftixColors.surface,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        border: Border.all(color: SiftixColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded,
              color: SiftixColors.ink, size: 20),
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
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                Text(
                  st?.enabled == true
                      ? '$lastText · Android Doze/battery rules may delay exact run time.'
                      : '$lastText · Enable Scheduled Auto-Clean in Settings or tap Add schedule.',
                  style:
                      const TextStyle(fontSize: 11, color: SiftixColors.muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              final excl = widget.controller.exclusions
                  .where((e) => e.enabled)
                  .map((e) => e.pathPrefix)
                  .toList();
              await _bridge.syncSchedulerConfig(
                exclusions: excl,
                customRules: widget.controller.customRules,
              );
              await _load();
            },
            child: const Text('Sync', style: TextStyle(fontSize: 11.5)),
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
      color: SiftixColors.surface,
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
          child: Icon(icon, size: 17, color: SiftixColors.ink),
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
      color: SiftixColors.surface,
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
                      color: task.status.accentColor,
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
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: SiftixColors.ink,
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
                                  color: SiftixColors.surfaceSoft,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Icon(
                                  Icons.more_horiz_rounded,
                                  size: 14,
                                  color: SiftixColors.muted,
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
                                    color: SiftixColors.surfaceSoft,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 14,
                                    color: SiftixColors.muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          task.status.label,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: SiftixColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const SizedBox(width: 13),
                  ...task.categories.map(
                    (cat) => Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: cat.tint.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Icon(cat.icon, size: 12, color: cat.tint),
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.access_time_rounded,
                    size: 12,
                    color: SiftixColors.mutedLight,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    task.timeRange,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: SiftixColors.muted,
                    ),
                  ),
                ],
              ),
              if (task.expanded)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 12, left: 13),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: SiftixColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SiftixColors.divider),
                  ),
                  child: Text(
                    task.description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: SiftixColors.inkSecondary,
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
