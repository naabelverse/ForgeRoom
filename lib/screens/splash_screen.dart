import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import 'home_screen.dart';
import 'landing_screen.dart';

/// Splash screen: a terracotta "type-in" intro that reveals the ForgeRoom
/// wordmark left-to-right with a blinking cursor, followed by a tagline and a
/// loading spinner, then routes (auth-aware) via the signature circle reveal.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _brand = 'FORGEROOM';
  static const double _cursorHeight = 48;

  // Master timeline (8s); the individual phases are intervals of this value.
  late final AnimationController _master;
  // Always-on loops: cursor blink, breathing glow, spinner rotation.
  late final AnimationController _blink;
  late final AnimationController _glow;
  late final AnimationController _spin;

  late final double _wordWidth;
  late final double _wordHeight;
  bool _routed = false;

  @override
  void initState() {
    super.initState();

    // Measure the rendered wordmark once so the cursor can sit exactly on the
    // reveal edge (uses the same style the Text renders with).
    final tp = TextPainter(
      text: TextSpan(text: _brand, style: _brandStyle()),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    _wordWidth = tp.width;
    _wordHeight = tp.height;

    _master = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    )..forward();
    _master.addListener(() {
      if (!_routed && _master.value >= 0.90) {
        _routed = true;
        _route();
      }
    });

    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1060),
    )..repeat(reverse: true);

    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _master.dispose();
    _blink.dispose();
    _glow.dispose();
    _spin.dispose();
    super.dispose();
  }

  void _route() {
    if (!mounted) return;
    final auth = context.read<AuthNotifier>();
    final next = auth.isAuthenticated
        ? const HomeScreen()
        : const LandingScreen();
    Navigator.pushReplacement(context, ForgeAnimations.cinematicDip(next));
  }

  // ---- styles -------------------------------------------------------------

  TextStyle _brandStyle() => GoogleFonts.bricolageGrotesque(
        color: ForgeColors.splashCream,
        fontSize: 54,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.5,
        height: 1.0,
      );

  TextStyle _taglineStyle() => GoogleFonts.spaceMono(
        color: const Color(0xB8F6ECDC), // 0.72 alpha
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 2.5,
      );

  TextStyle _captionStyle() => GoogleFonts.spaceMono(
        color: const Color(0xB8F6ECDC), // 0.72 alpha
        fontSize: 10,
        fontWeight: FontWeight.w400,
        letterSpacing: 2.0,
      );

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.terracotta,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: ForgeColors.terracotta),
          _buildGlow(),
          const _Vignette(),
          _buildContent(),
          _buildLoader(),
        ],
      ),
    );
  }

  Widget _buildGlow() {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _glow,
        builder: (_, __) {
          final t = _glow.value;
          return Opacity(
            opacity: 0.7 + 0.3 * t,
            child: Transform.scale(
              scale: 1.0 + 0.1 * t,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.05),
                    radius: 1.4,
                    // Wide, gradual falloff so the halo melts into the
                    // terracotta with no visible edge/seam.
                    colors: [
                      Color(0x33FFEBD7), // 0.20 alpha at center
                      Color(0x1AFFEBD7), // ~0.10 alpha midway
                      Color(0x00FFEBD7), // fully transparent
                    ],
                    stops: [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent() {
    return Center(
      child: AnimatedBuilder(
        animation: _master,
        builder: (_, __) {
          final m = _master.value;
          final enter = _phase(m, 0.0, 0.10, Curves.easeOut);
          final wipe = _phase(m, 0.10, 0.42, Curves.easeInOutCubic);
          final tagP = _phase(m, 0.50, 0.62, Curves.easeOut);
          return Opacity(
            opacity: enter,
            child: Transform.translate(
              offset: Offset(0, (1 - enter) * 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildWordmark(wipe),
                  const SizedBox(height: 22),
                  Opacity(
                    opacity: tagP,
                    child: Transform.translate(
                      offset: Offset(0, (1 - tagP) * 8),
                      child: Text(
                        'AI-ASSISTED INTERIOR DESIGN',
                        style: _taglineStyle(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWordmark(double wipe) {
    final clamped = wipe.clamp(0.0, 1.0);
    return RepaintBoundary(
      child: SizedBox(
        width: _wordWidth,
        height: _wordHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Left-to-right reveal: Align(widthFactor) shrinks the visible box
            // while the text stays anchored left; ClipRect hides the remainder.
            ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: clamped.clamp(0.0001, 1.0),
                child: Text(
                  _brand,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: _brandStyle(),
                ),
              ),
            ),
            // Blinking cursor parked on the reveal edge.
            Positioned(
              left: (clamped * _wordWidth) - 3,
              top: (_wordHeight - _cursorHeight) / 2,
              child: AnimatedBuilder(
                animation: _blink,
                builder: (_, child) => Opacity(
                  opacity: _blink.value < 0.5 ? 1.0 : 0.0,
                  child: child,
                ),
                child: Container(
                  width: 6,
                  height: _cursorHeight,
                  color: ForgeColors.splashCream,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoader() {
    return Align(
      alignment: const Alignment(0, 0.82),
      child: AnimatedBuilder(
        animation: _master,
        builder: (_, __) {
          final loadP = _phase(_master.value, 0.66, 0.78, Curves.easeOut);
          return Opacity(
            opacity: loadP,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  child: RotationTransition(
                    turns: _spin,
                    child: const SizedBox(
                      width: 34,
                      height: 34,
                      child: CustomPaint(painter: _ArcSpinnerPainter()),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('SETTING UP YOUR SPACE', style: _captionStyle()),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Eases a sub-interval of a 0..1 driver into its own 0..1 value.
double _phase(double t, double start, double end, Curve curve) {
  if (end <= start) return t >= end ? 1.0 : 0.0;
  final p = ((t - start) / (end - start)).clamp(0.0, 1.0);
  return curve.transform(p);
}

class _Vignette extends StatelessWidget {
  const _Vignette();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 1.0,
          colors: [Color(0x00000000), Color(0x1F000000)], // -> 0.12 black
          stops: [0.55, 1.0],
        ),
      ),
    );
  }
}

/// A fixed-length arc over a faint full-circle track. Rotation is supplied by
/// the enclosing [RotationTransition], so the painter itself never repaints.
class _ArcSpinnerPainter extends CustomPainter {
  const _ArcSpinnerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.0;
    const inset = stroke / 2;
    final arcRect = Rect.fromLTWH(
      inset,
      inset,
      size.width - stroke,
      size.height - stroke,
    );

    final track = Paint()
      ..color = const Color(0x2EF6ECDC) // faint cream track (~0.18 alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, 0, 2 * math.pi, false, track);

    final arc = Paint()
      ..color = ForgeColors.splashCream
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    // ~28% of the circle (matches the mock's 26/200 dash ratio).
    canvas.drawArc(arcRect, -math.pi / 2, 2 * math.pi * 0.28, false, arc);
  }

  @override
  bool shouldRepaint(covariant _ArcSpinnerPainter oldDelegate) => false;
}
