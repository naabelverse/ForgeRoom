import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import 'home_screen.dart';
import 'landing_screen.dart';

/// Splash: "lights on". A warm living room starts in the dark; the room
/// brightens and a warm glow spreads from the ceiling light while the house
/// logo appears and the wordmark rises letter by letter. Hands off after 2s.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const _word = 'ForgeRoom';

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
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
  double _t(double start, double length, {Curve curve = ForgeMotion.easeOut}) =>
      curve.transform(((_c.value - start) / length).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    const cream = ForgeColors.forgeCream;
    return Scaffold(
      backgroundColor: ForgeColors.ink,
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          double t(double s, double l, {Curve curve = ForgeMotion.easeOut}) => still ? 1 : _t(s, l, curve: curve);
          final lights = t(0.0, 0.6, curve: ForgeMotion.easeInOut);
          final logo = t(0.2, 0.3);
          final tagline = t(0.7, 0.2);
          return Stack(
            fit: StackFit.expand,
            children: [
              Transform.scale(
                scale: 1.05 - 0.05 * lights,
                child: Image.asset(
                  'assets/images/landing_bg.jpg',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, 0.2),
                  errorBuilder: (_, __, ___) => const ColoredBox(color: ForgeColors.ink),
                ),
              ),
              // The dark room: lifts as the lights come on, but keeps enough
              // depth for cream type to read.
              ColoredBox(color: ForgeColors.ink.withValues(alpha: 0.94 - 0.42 * lights)),
              // Warm glow spreading from the ceiling light.
              Opacity(
                opacity: lights,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.1, -0.55),
                      radius: 0.85,
                      colors: [Color(0x55F3C08A), Color(0x00F3C08A)],
                    ),
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, -0.38),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: logo,
                      child: Transform.translate(
                        offset: Offset(0, (1 - logo) * 10),
                        child: Image.asset('assets/logo.png', width: 200, height: 200, color: cream, errorBuilder: (_, __, ___) => const SizedBox(height: 200)),
                      ),
                    ),
                    Semantics(
                      label: _word,
                      excludeSemantics: true,
                      child: Row(
                        key: const ValueKey('splash-wordmark'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < _word.length; i++)
                            Builder(builder: (_) {
                              final l = t(0.35 + i * 0.035, 0.25);
                              return Opacity(
                                opacity: l,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - l) * 14),
                                  child: Text(_word[i], style: ForgeType.display(fontSize: 54, height: 1.1, color: cream)),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Opacity(
                      opacity: tagline,
                      child: Text('AI interior design', style: ForgeType.ui(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 0.2, color: cream.withValues(alpha: 0.92))),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
