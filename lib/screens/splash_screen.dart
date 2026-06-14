import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import 'home_screen.dart';
import 'landing_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _word = 'FORGEROOM';

  late final AnimationController _c;
  late final double _wordWidth;
  bool _routed = false;

  @override
  void initState() {
    super.initState();

    // Measure the rendered word width once so the underline can use an
    // explicit width (no fragile FractionallySizedBox / IntrinsicWidth).
    final tp = TextPainter(
      text: TextSpan(text: _word, style: _letterStyle()),
      textDirection: TextDirection.ltr,
    )..layout();
    _wordWidth = tp.width;

    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    )..forward();

    _c.addListener(() {
      if (!_routed && _c.value >= 0.90) {
        _routed = true;
        _route();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  TextStyle _letterStyle({Color color = ForgeColors.forgeCream}) {
    return GoogleFonts.cinzel(
      color: color,
      fontSize: 44,
      fontWeight: FontWeight.w700,
      letterSpacing: 6,
      height: 1.0,
      shadows: [
        Shadow(
          color: Colors.black.withValues(alpha: 0.55),
          blurRadius: 18,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }

  void _route() {
    if (!mounted) return;
    final auth = context.read<AuthNotifier>();
    final next = auth.isAuthenticated
        ? const HomeScreen()
        : const LandingScreen();
    Navigator.pushReplacement(context, ForgeAnimations.circleReveal(next));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.forgeBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _AmbientBackdrop(),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => _wordmark(_c.value),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wordmark(double t) {
    final underlineP =
        Curves.easeInOut.transform(((t - 0.62) / 0.12).clamp(0.0, 1.0));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _word.length; i++) _letter(i, t),
          ],
        ),
        const SizedBox(height: 14),
        // Underline with an explicit width — grows left-to-right.
        SizedBox(
          width: _wordWidth,
          height: 3,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: _wordWidth * underlineP,
              height: 3,
              decoration: BoxDecoration(
                color: ForgeColors.forgeAmber,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _letter(int i, double t) {
    final start = 0.10 + (i / _word.length) * 0.42;
    final p = ((t - start) / 0.10).clamp(0.0, 1.0);
    final fade = Curves.easeOut.transform(p);
    final ease = Curves.easeOutBack.transform(p); // overshoot: 0 → >1 → 1

    // Squash-stretch: wide & short → overshoot tall → settle to 1.0.
    final sy = 0.5 + 0.5 * ease;
    final sx = 1.2 - 0.2 * ease;
    final dy = (1 - fade) * 16;

    return Transform.translate(
      offset: Offset(0, dy),
      child: Transform.scale(
        scaleX: sx,
        scaleY: sy,
        alignment: Alignment.bottomCenter,
        child: Text(
          _word[i],
          style: _letterStyle(
            color: ForgeColors.forgeCream.withValues(alpha: fade),
          ),
        ),
      ),
    );
  }
}

class _AmbientBackdrop extends StatelessWidget {
  const _AmbientBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF1B1612),
                Color(0xFF0E0B09),
                Color(0xFF050403),
              ],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.15),
              radius: 0.85,
              colors: [
                Color(0x55D18B43),
                Color(0x22B86A30),
                Color(0x00000000),
              ],
              stops: [0.0, 0.35, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}
