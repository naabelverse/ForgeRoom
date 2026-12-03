import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../utils/theme.dart';

/// ForgeRoom's mark: the room (walls, roof, hanging lamp, plant, armchair)
/// drawn in one continuous pen line on a 120×120 grid, with soft fills.
///
/// The one source of the logo. The splash animates it ([draw], [tint]);
/// everything else shows it at rest. assets/admin/forge_mark.svg, web/index.html
/// and the PWA/launcher icons are drawn from the same path data — change them
/// together.
class ForgeMarkPainter extends CustomPainter {
  ForgeMarkPainter({this.draw = 1, this.tint = 1, this.strokeWidth = 2.6});

  final double draw; // 0..1 of the line drawn
  final double tint; // 0..1 opacity of fills
  final double strokeWidth; // in grid units; thicker for small sizes

  static final Path _line = _buildLine();
  static final PathMetric _metric = _line.computeMetrics().first;

  static Path _buildLine() {
    const r6 = Radius.circular(6), r7 = Radius.circular(7), r10 = Radius.circular(10);
    return Path()
      ..moveTo(24, 100)
      ..lineTo(24, 46.25) // left wall
      ..lineTo(12, 56) // eave
      ..lineTo(52, 23.5) // roof, up to the lamp cord
      ..lineTo(52, 42) // cord
      ..arcToPoint(const Offset(62, 52), radius: r10) // shade
      ..lineTo(42, 52)
      ..arcToPoint(const Offset(52, 42), radius: r10)
      ..lineTo(52, 23.5) // back up the cord
      ..lineTo(60, 17) // ridge
      ..lineTo(108, 56)
      ..lineTo(96, 46.25)
      ..lineTo(96, 100) // right wall
      ..lineTo(86, 100) // floor to the pot
      ..lineTo(88, 86)
      ..lineTo(80, 86)
      ..lineTo(80, 77) // stem
      ..relativeCubicTo(-7, 0, -10, -4, -10, -10) // left leaf
      ..relativeCubicTo(7, 0, 10, 4, 10, 10)
      ..lineTo(80, 72)
      ..relativeCubicTo(0, -7, 4, -10, 10, -10) // right leaf
      ..relativeCubicTo(0, 7, -4, 10, -10, 10)
      ..lineTo(80, 66)
      ..lineTo(80, 86)
      ..lineTo(72, 86)
      ..lineTo(74, 100)
      ..lineTo(61, 100) // floor to the chair
      ..lineTo(61, 92)
      ..lineTo(64, 92)
      ..lineTo(64, 90) // arm
      ..arcToPoint(const Offset(58, 84), radius: r6, clockwise: false)
      ..lineTo(49, 84)
      ..lineTo(49, 78) // back
      ..arcToPoint(const Offset(35, 78), radius: r7, clockwise: false)
      ..lineTo(35, 92)
      ..lineTo(38, 92)
      ..lineTo(38, 100) // legs and seat
      ..lineTo(38, 92)
      ..lineTo(61, 92)
      ..lineTo(61, 100)
      ..lineTo(24, 100); // floor home
  }

  static final Path _shade = Path()
    ..moveTo(42, 52)
    ..arcToPoint(const Offset(62, 52), radius: const Radius.circular(10))
    ..close();
  static final Path _chair = Path()
    ..moveTo(35, 92)
    ..lineTo(35, 78)
    ..arcToPoint(const Offset(49, 78), radius: const Radius.circular(7))
    ..lineTo(49, 84)
    ..lineTo(58, 84)
    ..arcToPoint(const Offset(64, 90), radius: const Radius.circular(6))
    ..lineTo(64, 92)
    ..close();
  static final Path _leaves = Path()
    ..moveTo(80, 77)
    ..relativeCubicTo(-7, 0, -10, -4, -10, -10)
    ..relativeCubicTo(7, 0, 10, 4, 10, 10)
    ..close()
    ..moveTo(80, 72)
    ..relativeCubicTo(0, -7, 4, -10, 10, -10)
    ..relativeCubicTo(0, 7, -4, 10, -10, 10)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120, size.height / 120);

    if (tint > 0) {
      Paint fill(Color c, [double a = 1]) => Paint()..color = c.withValues(alpha: a * tint);
      // Lamp light: warm yellow fading out, so it reads as light, not a disc.
      const glow = Color(0xFFFFD978);
      final glowRect = Rect.fromCircle(center: const Offset(52, 60), radius: 30);
      canvas.drawCircle(
        glowRect.center,
        30,
        Paint()
          ..shader = RadialGradient(
            colors: [glow.withValues(alpha: tint), glow.withValues(alpha: 0.75 * tint), glow.withValues(alpha: 0)],
            stops: const [0, 0.45, 1],
          ).createShader(glowRect),
      );
      canvas.drawPath(_shade, fill(ForgeColors.ink));
      canvas.drawPath(_chair, fill(ForgeColors.clay));
      canvas.drawPath(_leaves, fill(ForgeColors.olive));
    }

    final len = _metric.length * draw;
    canvas.drawPath(
      _metric.extractPath(0, len),
      Paint()
        ..color = ForgeColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // The pen tip, from the first frame (where the web loader's pen rests)
    // until the line is done.
    if (draw < 1) {
      final tip = _metric.getTangentForOffset(len)?.position;
      if (tip != null) {
        canvas.drawCircle(
          tip,
          4.5,
          Paint()
            ..color = ForgeColors.clay.withValues(alpha: 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        canvas.drawCircle(tip, 2, Paint()..color = ForgeColors.ink);
      }
    }
  }

  @override
  bool shouldRepaint(ForgeMarkPainter old) => old.draw != draw || old.tint != tint || old.strokeWidth != strokeWidth;
}

/// The mark at rest. Small sizes get a heavier line so it stays legible.
class ForgeMark extends StatelessWidget {
  const ForgeMark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: ForgeMarkPainter(strokeWidth: size < 64 ? 5 : 3.6)),
      );
}

/// The app icon: the mark on a linen tile, as on the home screen.
class ForgeMarkTile extends StatelessWidget {
  const ForgeMarkTile({super.key, this.size = 56});
  final double size;

  /// A darker sand than [ForgeColors.line], which vanishes on linen.
  /// Same as the web loader's tile (web/index.html).
  static const borderColor = Color(0xFFC9B79F);

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: ForgeColors.chalk,
          borderRadius: BorderRadius.circular(size * 0.27),
          // 1px on small tiles, growing to 2px at the loader's 112px.
          border: Border.all(color: borderColor, width: (size / 56).clamp(1.0, 2.0)),
        ),
        alignment: Alignment.center,
        child: ForgeMark(size: size * 0.78),
      );
}
