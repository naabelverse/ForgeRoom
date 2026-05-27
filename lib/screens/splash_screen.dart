import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/particle_field.dart';
import 'home_screen.dart';
import 'landing_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _logoController;
  late final AnimationController _textController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _textController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _logoScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutCubic),
    );
    _logoFade = CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeOut,
    );
    _textFade = CurvedAnimation(
      parent: _textController,
      curve: Curves.easeOut,
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );

    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 380), () {
      if (mounted) _textController.forward();
    });

    Future.delayed(const Duration(milliseconds: 1700), _route);
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _route() {
    if (!mounted) return;
    final auth = context.read<AuthNotifier>();
    final next = auth.isAuthenticated
        ? const HomeScreen()
        : const LandingScreen();
    Navigator.pushReplacement(context, ForgeAnimations.fadeThrough(next));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.forgeBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _AmbientBackdrop(),
          const Positioned.fill(
            child: ParticleField(
              count: 50,
              color: ForgeColors.forgeAmber,
              maxRadius: 2.2,
              speed: 0.8,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 5),
                FadeTransition(
                  opacity: _logoFade,
                  child: ScaleTransition(
                    scale: _logoScale,
                    child: _GlowLogo(),
                  ),
                ),
                const SizedBox(height: 28),
                FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textSlide,
                    child: Column(
                      children: [
                        Text(
                          'FORGEROOM',
                          style: GoogleFonts.cinzel(
                            color: ForgeColors.forgeCream,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Design your space, your way.',
                          style: GoogleFonts.fraunces(
                            color: ForgeColors.forgeSlate,
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(flex: 6),
                FadeTransition(
                  opacity: _textFade,
                  child: const _BrandProgressBar(),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ],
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

class _GlowLogo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: ForgeColors.forgeAmber.withValues(alpha: 0.28),
            blurRadius: 60,
            spreadRadius: 6,
          ),
          BoxShadow(
            color: ForgeColors.forgeRust.withValues(alpha: 0.18),
            blurRadius: 120,
            spreadRadius: 16,
          ),
        ],
      ),
      child: Image.asset(
        'assets/logo.png',
        width: 240,
        height: 240,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.bolt,
          color: ForgeColors.forgeAmber,
          size: 140,
        ),
      ),
    );
  }
}

class _BrandProgressBar extends StatefulWidget {
  const _BrandProgressBar();

  @override
  State<_BrandProgressBar> createState() => _BrandProgressBarState();
}

class _BrandProgressBarState extends State<_BrandProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          return Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Align(
                alignment: Alignment(-1 + 2 * t, 0),
                child: Container(
                  width: 36,
                  height: 2,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0x00D18B43),
                        ForgeColors.forgeAmber,
                        Color(0x00D18B43),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(2),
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
