import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_mark.dart';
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
                  child: CustomPaint(painter: ForgeMarkPainter(draw: draw, tint: after)),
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
                    'AI-assisted interior design',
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
