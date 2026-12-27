import 'dart:math' show min;

import 'package:material_ui/material_ui.dart';

import '../theme/siftix_theme.dart';

class MiniTrendChart extends StatelessWidget {
  const MiniTrendChart({
    super.key,
    required this.values,
    required this.peakIndex,
    this.accentColor,
  });

  final List<double> values;
  final int peakIndex;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final palette = SiftixPalette.of(context);
    final accent = accentColor ?? palette.orange;
    return SizedBox(
      height: 76,
      width: double.infinity,
      child: CustomPaint(
        painter: _MiniTrendPainter(
          values: values,
          peakIndex: peakIndex,
          accentColor: accent,
          inkColor: palette.ink,
          mutedColor: palette.muted,
          surfaceColor: palette.surface,
          barColor: palette.surfaceMuted,
        ),
      ),
    );
  }
}

class _MiniTrendPainter extends CustomPainter {
  _MiniTrendPainter({
    required this.values,
    required this.peakIndex,
    required this.accentColor,
    required this.inkColor,
    required this.mutedColor,
    required this.surfaceColor,
    required this.barColor,
  });

  final List<double> values;
  final int peakIndex;
  final Color accentColor;
  final Color inkColor;
  final Color mutedColor;
  final Color surfaceColor;
  final Color barColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final barCount = values.length;
    final slotW = size.width / barCount;
    final barW = (slotW * 0.56).clamp(12.0, 26.0);
    final maxBarH = size.height - 26;

    final points = <Offset>[];
    final barTops = <double>[];

    for (var i = 0; i < barCount; i++) {
      final v = values[i].clamp(0.15, 1.0);
      final h = v * maxBarH;
      final cx = slotW * i + slotW / 2;
      final top = size.height - h;
      barTops.add(top);

      final barPaint = Paint()
        ..color = i == peakIndex ? inkColor : barColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.fill;

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, top, barW, h),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      canvas.drawRRect(rect, barPaint);

      final lineY = top + (i == peakIndex ? 12 : 4);
      points.add(Offset(cx, lineY));
    }

    // Soft smooth orange line across bar peaks
    final linePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }
    canvas.drawPath(path, linePaint);

    // Draw nodes and peak percentage labels
    final nodeFill = Paint()..color = surfaceColor;
    final nodeStroke = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 3.2, nodeFill);
      canvas.drawCircle(p, 3.2, nodeStroke);

      final percent = '${(values[i] * 40).round()}%';
      final tp = TextPainter(
        text: TextSpan(
          text: percent,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: i == peakIndex ? FontWeight.w700 : FontWeight.w600,
            color: i == peakIndex ? inkColor : mutedColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelTop = (min(barTops[i], p.dy) - tp.height - 4).clamp(
        0.0,
        size.height - tp.height,
      );
      tp.paint(canvas, Offset(p.dx - tp.width / 2, labelTop));
    }
  }

  @override
  bool shouldRepaint(covariant _MiniTrendPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.peakIndex != peakIndex ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.mutedColor != mutedColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.barColor != barColor;
  }
}
