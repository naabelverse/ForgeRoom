import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import 'home_screen.dart';
import 'landing_screen.dart';

/// Splash: a warm room photo full-bleed under a soft dark wash, the house
/// logo and serif wordmark in cream. The photo settles from a slight zoom
/// while the mark fades up, then an auth-aware hand-off after ~1.6s.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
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

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    const cream = ForgeColors.forgeCream;
    return Scaffold(
      backgroundColor: ForgeColors.ink,
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final zoom = still ? 1.0 : 1.08 - 0.08 * ForgeMotion.easeOut.transform(_c.value);
          final mark = still ? 1.0 : ForgeMotion.easeOut.transform(((_c.value - 0.15) / 0.4).clamp(0.0, 1.0));
          return Stack(
            fit: StackFit.expand,
            children: [
              Transform.scale(
                scale: zoom,
                child: Image.asset(
                  'assets/images/hero_collage_2.jpg',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, 0.3),
                  errorBuilder: (_, __, ___) => const ColoredBox(color: ForgeColors.ink),
                ),
              ),
              // Legibility wash: deepest where the mark sits.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.3),
                    radius: 0.9,
                    colors: [Color(0xCC2B211A), Color(0x802B211A)],
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, -0.3),
                child: Opacity(
                  opacity: mark,
                  child: Transform.translate(
                    offset: Offset(0, (1 - mark) * 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/logo.png', width: 190, height: 190, color: cream, errorBuilder: (_, __, ___) => const SizedBox(height: 190)),
                        const SizedBox(height: 6),
                        Text('ForgeRoom', style: ForgeType.display(fontSize: 44, height: 1, color: cream)),
                        const SizedBox(height: 10),
                        Text('AI interior design', style: ForgeType.ui(fontSize: 15.5, fontWeight: FontWeight.w500, color: cream.withValues(alpha: 0.85))),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
