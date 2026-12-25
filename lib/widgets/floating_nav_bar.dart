import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/siftix_theme.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.activeIndex,
    required this.onSelect,
    required this.onAddPressed,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAddPressed;

  static const _items = [
    (icon: Icons.home_rounded, label: 'Home'),
    (icon: Icons.cleaning_services_rounded, label: 'Clean'),
    (icon: Icons.calendar_today_rounded, label: 'Schedule'),
    (icon: Icons.devices_rounded, label: 'Devices'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(SiftixRadii.pill),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    height: 60,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: SiftixColors.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(SiftixRadii.pill),
                      border: Border.all(
                        color: SiftixColors.surface.withValues(alpha: 0.9),
                      ),
                      boxShadow: SiftixShadows.floatingNav,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(_items.length, (i) {
                        final selected = activeIndex == i;
                        return _NavButton(
                          icon: _items[i].icon,
                          label: _items[i].label,
                          selected: selected,
                          onTap: () => onSelect(i),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: onAddPressed,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: SiftixColors.ink,
                  shape: BoxShape.circle,
                  boxShadow: SiftixShadows.floatingNav,
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: SiftixColors.surface,
                  size: 28,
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
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SiftixRadii.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 48,
          height: 44,
          decoration: BoxDecoration(
            color: selected ? SiftixColors.canvas : Colors.transparent,
            borderRadius: BorderRadius.circular(SiftixRadii.pill),
          ),
          child: Icon(
            icon,
            size: 22,
            color: selected ? SiftixColors.ink : SiftixColors.mutedLight,
          ),
        ),
      ),
    );
  }
}
