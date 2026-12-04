import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Subtle eight-pointed-star lattice used as a quiet background motif.
class GeometricPatternPainter extends CustomPainter {
  GeometricPatternPainter({required this.color, this.cell = 56});

  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final r = cell * 0.36;
    for (double y = 0; y < size.height + cell; y += cell) {
      for (double x = 0; x < size.width + cell; x += cell) {
        _star(canvas, Offset(x, y), r, paint);
      }
    }
    for (double y = cell / 2; y < size.height + cell; y += cell) {
      for (double x = cell / 2; x < size.width + cell; x += cell) {
        canvas.drawCircle(Offset(x, y), r * 0.28, paint);
      }
    }
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    for (final rotation in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = rotation + i * math.pi / 2;
        final p = Offset(
          c.dx + r * math.cos(a) * 1.4142,
          c.dy + r * math.sin(a) * 1.4142,
        );
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(GeometricPatternPainter old) =>
      old.color != color || old.cell != cell;
}

class GeometricPattern extends StatelessWidget {
  const GeometricPattern({super.key, this.color, this.opacity = 0.12});

  final Color? color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final c = (color ?? Theme.of(context).colorScheme.primary).withValues(
      alpha: opacity,
    );
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: GeometricPatternPainter(color: c),
          size: Size.infinite,
        ),
      ),
    );
  }
}
