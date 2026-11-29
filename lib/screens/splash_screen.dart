import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import 'home_screen.dart';
import 'landing_screen.dart';

/// Splash: "one line". On the linen ground the web loader left, a pen touches
/// down on the floor and draws the whole room (walls, roof, hanging lamp,
/// plant, armchair) in one continuous line, then colour and the wordmark come
/// in. Hands off after 2.6s.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_route);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _route() {
    if (!mounted) return;
    final auth = context.read<AuthNotifier>();
    final next = auth.isAuthenticated ? const HomeScreen() : const LandingScreen();
    Navigator.pushReplacement(context, ForgeAnimations.fadeThrough(next));
  }

  /// Eased 0..1 progress of the slice [start, start + length] of the timeline.
  double _t(double start, double length, Curve curve) =>
      curve.transform(((_c.value - start) / length).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: ForgeColors.chalk,
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          // Pen draws for 1.8s, then colour and type settle in.
          final draw = still ? 1.0 : _t(0.0, 0.69, Curves.easeInOutCubic);
          final after = still ? 1.0 : _t(0.69, 0.23, ForgeMotion.easeOut);
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 168,
                  child: CustomPaint(painter: _OneLinePainter(draw: draw, tint: after)),
                ),
                const SizedBox(height: 20),
                Opacity(
                  opacity: after,
                  child: Transform.translate(
                    offset: Offset(0, (1 - after) * 8),
                    child: Text(
                      'ForgeRoom',
                      key: const ValueKey('splash-wordmark'),
                      style: ForgeType.display(fontSize: 44, height: 1.1, color: ForgeColors.ink),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: after,
                  child: Text(
                    'AI interior design',
                    style: ForgeType.ui(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0.2, color: ForgeColors.clay),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The room in one pen line on a 120×120 grid, plus the soft fills that come
/// in after the pen lifts. Same drawing as the splash mockup (Option G).
class _OneLinePainter extends CustomPainter {
  _OneLinePainter({required this.draw, required this.tint});

  final double draw; // 0..1 of the line drawn
  final double tint; // 0..1 opacity of fills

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
      canvas.drawCircle(const Offset(52, 60), 17, fill(const Color(0xFFF3C08A), 0.5));
      canvas.drawPath(_shade, fill(const Color(0xFFE9B872)));
      canvas.drawPath(_chair, fill(const Color(0xFFE7C2AE)));
      canvas.drawPath(_leaves, fill(const Color(0xFF9DBF8F)));
    }

    final len = _metric.length * draw;
    canvas.drawPath(
      _metric.extractPath(0, len),
      Paint()
        ..color = ForgeColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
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
  bool shouldRepaint(_OneLinePainter old) => old.draw != draw || old.tint != tint;
}
