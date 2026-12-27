import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/siftix_theme.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.activeIndex,
    required this.onSelect,
    required this.onAddPressed,
    required this.onLongPress,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAddPressed;
  final ValueChanged<int> onLongPress;

  static const _items = [
    (icon: Icons.home_rounded, label: 'Home'),
    (icon: Icons.cleaning_services_rounded, label: 'Clean'),
    (icon: Icons.calendar_today_rounded, label: 'Schedule'),
    (icon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          SiftixSpacing.md,
          0,
          SiftixSpacing.md,
          SiftixSpacing.sm,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: SiftixPalette.of(context).surface,
                  borderRadius: BorderRadius.circular(SiftixRadii.pill),
                  border: Border.all(color: SiftixPalette.of(context).border),
                  boxShadow: SiftixShadows.floatingNav,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(_items.length, (i) {
                    return Expanded(
                      child: _NavButton(
                        icon: _items[i].icon,
                        label: _items[i].label,
                        selected: activeIndex == i,
                        onTap: () => onSelect(i),
                        onLongPress: () => onLongPress(i),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(width: SiftixSpacing.xs),
            Semantics(
              button: true,
              label: 'Quick actions',
              child: Material(
                color: SiftixPalette.of(context).ink,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onAddPressed,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 58,
                    height: 58,
                    child: Icon(
                      Icons.add_rounded,
                      color: SiftixPalette.of(context).surface,
                      size: 27,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      hint: 'Hold for shortcuts',
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(SiftixRadii.pill),
        child: Container(
          height: 52,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? SiftixPalette.of(context).canvas
                : Colors.transparent,
            borderRadius: BorderRadius.circular(SiftixRadii.pill),
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? SiftixPalette.of(context).ink
                      : SiftixPalette.of(context).mutedLight,
                ),
                const SizedBox(height: 2),
                ExcludeSemantics(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: -0.15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? SiftixPalette.of(context).ink
                          : SiftixPalette.of(context).mutedLight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
