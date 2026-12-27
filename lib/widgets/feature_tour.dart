import 'package:material_ui/material_ui.dart';

import '../theme/siftix_theme.dart';
import 'tuya_motion.dart';

Future<void> showFeatureTour(BuildContext context) => showDialog<void>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: 0.68),
  builder: (_) => const _FeatureTourDialog(),
);

class _FeatureTourDialog extends StatefulWidget {
  const _FeatureTourDialog();

  @override
  State<_FeatureTourDialog> createState() => _FeatureTourDialogState();
}

class _FeatureTourDialogState extends State<_FeatureTourDialog> {
  int _step = 0;

  static const _steps = [
    (
      icon: Icons.home_rounded,
      title: 'Your storage at a glance',
      body: 'Home shows storage health and your latest scan. Start a scan to build a review you control.',
    ),
    (
      icon: Icons.cleaning_services_rounded,
      title: 'Review before cleaning',
      body: 'Clean groups safe candidates and protected paths. Check the preview before you remove anything.',
    ),
    (
      icon: Icons.calendar_today_rounded,
      title: 'Plan scans your way',
      body: 'Schedules can scan and notify. Tuya never deletes files automatically.',
    ),
    (
      icon: Icons.touch_app_rounded,
      title: 'Quick shortcuts are close',
      body: 'Tap a bottom tab to switch screens, or press and hold it for useful shortcuts.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];
    final palette = SiftixPalette.of(context);
    final reduce = TuyaMotion.reduceMotion(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: AnimatedSwitcher(
        duration: reduce ? Duration.zero : TuyaMotion.standard,
        child: Container(
          key: ValueKey(_step),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.orangeSoft,
                      border: Border.all(
                        color: palette.orange.withValues(alpha: 0.35),
                        width: 2,
                      ),
                    ),
                    child: Icon(step.icon, color: palette.orange),
                  ),
                  const Spacer(),
                  Text(
                    '${_step + 1} / ${_steps.length}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(step.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(step.body, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Skip tour'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        if (_step == _steps.length - 1) {
                          Navigator.pop(context);
                        } else {
                          setState(() => _step++);
                        }
                      },
                      child: Text(_step == _steps.length - 1 ? 'Done' : 'Next'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
