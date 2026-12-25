import 'package:flutter/material.dart';

import '../theme/siftix_theme.dart';

class DotMatrixChart extends StatelessWidget {
  const DotMatrixChart({
    super.key,
    required this.bars,
    required this.badgeLabel,
    this.scanning = false,
  });

  final List<double> bars;
  final String badgeLabel;
  final bool scanning;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              tween: Tween<double>(begin: 0.7, end: 1.0),
              builder: (context, progress, _) {
                return CustomPaint(
                  painter: _DotMatrixPainter(
                    bars: bars,
                    scale: progress,
                    highlightScanning: scanning,
                  ),
                );
              },
            ),
          ),
          Positioned(
            right: 26,
            top: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: SiftixColors.greenSoft,
                borderRadius: BorderRadius.circular(SiftixRadii.pill),
                border: Border.all(
                  color: SiftixColors.greenBright.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.arrow_outward_rounded,
                    size: 11,
                    color: SiftixColors.green,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    badgeLabel,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: SiftixColors.green,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DotMatrixPainter extends CustomPainter {
  _DotMatrixPainter({
    required this.bars,
    required this.scale,
    required this.highlightScanning,
  });

  final List<double> bars;
  final double scale;
  final bool highlightScanning;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = bars.isEmpty ? 8 : bars.length;
    const rows = 7;
    const gap = 4.0;

    final cellW = (size.width - (columns - 1) * gap) / columns;
    final cellH = (size.height - (rows - 1) * gap) / rows;
    final dotSize = cellW < cellH ? cellW : cellH;

    final totalW = columns * dotSize + (columns - 1) * gap;
    final offsetX = (size.width - totalW) / 2;
    final bottomY = size.height;

    final activePaint = Paint()
      ..color = highlightScanning ? SiftixColors.orange : SiftixColors.ink
      ..style = PaintingStyle.fill;
    final inactivePaint = Paint()
      ..color = SiftixColors.surfaceMuted
      ..style = PaintingStyle.fill;

    for (var col = 0; col < columns; col++) {
      final value = (bars[col] * scale).clamp(0.0, 1.0);
      final activeRows = (value * rows).round().clamp(1, rows);

      for (var row = 0; row < rows; row++) {
        final left = offsetX + col * (dotSize + gap);
        final top = bottomY - (row + 1) * dotSize - row * gap;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, dotSize, dotSize),
          Radius.circular(dotSize * 0.28),
        );
        canvas.drawRRect(
          rect,
          row < activeRows ? activePaint : inactivePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixPainter oldDelegate) {
    return oldDelegate.bars != bars ||
        oldDelegate.scale != scale ||
        oldDelegate.highlightScanning != highlightScanning;
  }
}
