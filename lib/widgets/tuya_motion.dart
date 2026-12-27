import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/siftix_theme.dart';

/// Shared lightweight animation tokens. Zero third-party animation dependencies.
class TuyaMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration standard = Duration(milliseconds: 260);
  static const Duration emphasis = Duration(milliseconds: 420);
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve settle = Curves.easeOutBack;

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }
}

/// Smoothly animates a numeric readout using tabular figures.
class TuyaAnimatedCounter extends StatelessWidget {
  const TuyaAnimatedCounter({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 550),
  });

  final double value;
  final Widget Function(BuildContext context, double animatedValue) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (TuyaMotion.reduceMotion(context)) {
      return builder(context, value);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: duration,
      curve: TuyaMotion.easeOut,
      builder: (context, v, _) => builder(context, v),
    );
  }
}

/// Subtle staggered fade + upward slide entry for cards and sections.
class TuyaStaggeredReveal extends StatefulWidget {
  const TuyaStaggeredReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offsetY = 10,
  });

  final Widget child;
  final Duration delay;
  final double offsetY;

  @override
  State<TuyaStaggeredReveal> createState() => _TuyaStaggeredRevealState();
}

class _TuyaStaggeredRevealState extends State<TuyaStaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: TuyaMotion.standard);
    _opacity = CurvedAnimation(parent: _ctrl, curve: TuyaMotion.easeOut);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 48),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: TuyaMotion.easeOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (TuyaMotion.reduceMotion(context)) {
      _ctrl.value = 1;
      return;
    }
    if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Tactile press scale with optional subtle haptic feedback.
class TuyaPressableScale extends StatefulWidget {
  const TuyaPressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.97,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final bool haptic;

  @override
  State<TuyaPressableScale> createState() => _TuyaPressableScaleState();
}

class _TuyaPressableScaleState extends State<TuyaPressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduce = TuyaMotion.reduceMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapCancel: () {
        if (_pressed) setState(() => _pressed = false);
      },
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              if (widget.haptic) {
                HapticFeedback.selectionClick();
              }
              widget.onTap?.call();
            },
      child: AnimatedScale(
        scale: (_pressed && !reduce) ? widget.scaleDown : 1.0,
        duration: TuyaMotion.fast,
        curve: TuyaMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Warm-neutral pulsing shimmer skeleton for loading lists and cards.
class TuyaShimmerSkeleton extends StatefulWidget {
  const TuyaShimmerSkeleton({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.radius = 16,
  });

  final double height;
  final double width;
  final double radius;

  @override
  State<TuyaShimmerSkeleton> createState() => _TuyaShimmerSkeletonState();
}

class _TuyaShimmerSkeletonState extends State<TuyaShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    if (TuyaMotion.reduceMotion(context)) {
      return Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: palette.surfaceMuted,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final c = Color.lerp(
          palette.surfaceMuted,
          palette.surfaceSoft,
          Curves.easeInOut.transform(_ctrl.value),
        );
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Animated circular ring gauge for storage usage and permission readiness.
class TuyaProgressRing extends StatelessWidget {
  const TuyaProgressRing({
    super.key,
    required this.progress,
    this.size = 64,
    this.strokeWidth = 6,
    this.color,
    this.trackColor,
    this.child,
  });

  final double progress;
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? trackColor;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final duration = TuyaMotion.reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 520);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: clamped),
        duration: duration,
        curve: TuyaMotion.easeOut,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _RingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              color: color ?? palette.orange,
              trackColor: trackColor ?? palette.surfaceMuted,
            ),
            child: Center(child: child),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Calm pulsing dot/halo shown next to active scans.
class TuyaScanPulse extends StatefulWidget {
  const TuyaScanPulse({
    super.key,
    required this.active,
    this.color,
    this.size = 10,
  });

  final bool active;
  final Color? color;
  final double size;

  @override
  State<TuyaScanPulse> createState() => _TuyaScanPulseState();
}

class _TuyaScanPulseState extends State<TuyaScanPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(TuyaScanPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.reset();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? SiftixPalette.of(context).orange;
    if (!widget.active || TuyaMotion.reduceMotion(context)) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );
    }
    return SizedBox(
      width: widget.size * 2.2,
      height: widget.size * 2.2,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = _ctrl.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1.0 + t * 1.1,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: (1 - t) * 0.4),
                  ),
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Horizontal fade-edge wrapper so scrollable chip bars never look abruptly cut.
class TuyaFadeScrollEdge extends StatelessWidget {
  const TuyaFadeScrollEdge({
    super.key,
    required this.child,
    this.fadeColor,
    this.width = 24,
  });

  final Widget child;
  final Color? fadeColor;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = fadeColor ?? SiftixPalette.of(context).canvas;
    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: width,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                colors: [color.withValues(alpha: 0.0), color],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Consistent illustrated empty/restricted state card with an actionable button.
class TuyaEmptyState extends StatelessWidget {
  const TuyaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor,
    this.iconBg,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color? iconColor;
  final Color? iconBg;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SiftixRadii.card),
        boxShadow: SiftixShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: iconBg ?? palette.surfaceSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: iconColor ?? palette.ink),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: palette.muted,
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: SiftixPalette.of(context).ink,
                foregroundColor: contrastForeground(
                  SiftixPalette.of(context).ink,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SiftixRadii.pill),
                ),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
