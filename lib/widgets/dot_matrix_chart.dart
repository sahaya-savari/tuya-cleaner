import 'package:material_ui/material_ui.dart';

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
    final palette = SiftixPalette.of(context);
    return SizedBox(
      height: 82,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DotMatrixPainter(
                  bars: bars,
                  highlightScanning: scanning,
                  inkColor: palette.ink,
                  orangeColor: palette.orange,
                  mutedColor: palette.surfaceMuted,
                ),
              ),
            ),
          ),
          Positioned(
            right: 26,
            top: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: palette.greenSoft,
                borderRadius: BorderRadius.circular(SiftixRadii.pill),
                border: Border.all(
                  color: palette.greenBright.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_outward_rounded,
                    size: 11,
                    color: palette.green,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: palette.green,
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
    required this.highlightScanning,
    required this.inkColor,
    required this.orangeColor,
    required this.mutedColor,
  });

  final List<double> bars;
  final bool highlightScanning;
  final Color inkColor;
  final Color orangeColor;
  final Color mutedColor;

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
      ..color = highlightScanning ? orangeColor : inkColor
      ..style = PaintingStyle.fill;
    final inactivePaint = Paint()
      ..color = mutedColor
      ..style = PaintingStyle.fill;

    for (var col = 0; col < columns; col++) {
      final value = bars[col].clamp(0.0, 1.0);
      final activeRows = (value * rows).round().clamp(1, rows);

      for (var row = 0; row < rows; row++) {
        final left = offsetX + col * (dotSize + gap);
        final top = bottomY - (row + 1) * dotSize - row * gap;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, dotSize, dotSize),
          Radius.circular(dotSize * 0.28),
        );
        canvas.drawRRect(rect, row < activeRows ? activePaint : inactivePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixPainter oldDelegate) {
    return oldDelegate.bars != bars ||
        oldDelegate.highlightScanning != highlightScanning ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.orangeColor != orangeColor ||
        oldDelegate.mutedColor != mutedColor;
  }
}
