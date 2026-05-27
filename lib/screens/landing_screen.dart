import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/particle_field.dart';
import 'login_screen.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: ForgeColors.forgeBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _ParallaxBackground(),
          _ScrimOverlay(),
          const Positioned.fill(
            child: ParticleField(
              count: 36,
              color: Color(0xFFF5EFE6),
              maxRadius: 1.8,
              speed: 0.6,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: size.height * 0.06),
                  ForgeAnimations.fadeInUp(const _CompassBadge()),
                  const SizedBox(height: 24),
                  ForgeAnimations.fadeInUp(
                    const _BrandWordmark(),
                    delay: const Duration(milliseconds: 120),
                  ),
                  const Spacer(),
                  ForgeAnimations.fadeInUp(
                    const _Headline(),
                    delay: const Duration(milliseconds: 240),
                  ),
                  const SizedBox(height: 28),
                  ForgeAnimations.fadeInUp(
                    _GetStartedButton(
                      onTap: () => Navigator.pushReplacement(
                        context,
                        ForgeAnimations.fadeThrough(const LoginScreen()),
                      ),
                    ),
                    delay: const Duration(milliseconds: 360),
                  ),
                  const SizedBox(height: 18),
                  ForgeAnimations.fadeInUp(
                    const _TrustBadges(),
                    delay: const Duration(milliseconds: 460),
                  ),
                  SizedBox(height: size.height * 0.04),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParallaxBackground extends StatefulWidget {
  const _ParallaxBackground();

  @override
  State<_ParallaxBackground> createState() => _ParallaxBackgroundState();
}

class _ParallaxBackgroundState extends State<_ParallaxBackground>
    with SingleTickerProviderStateMixin {
  static const _remoteUrl =
      'https://images.unsplash.com/photo-1774812184032-8f55b7e18af8?fm=jpg&q=85&w=1600&auto=format&fit=crop';

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_c.value);
        final scale = 1.06 + t * 0.10;
        final dx = (t - 0.5) * 18;
        final tilt = (t - 0.5) * 0.025;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0008)
            ..rotateY(tilt)
            ..scaleByDouble(scale, scale, 1, 1)
            ..translateByDouble(dx, -dx * 0.6, 0, 1),
          child: child,
        );
      },
      child: const _BackgroundImage(remoteUrl: _remoteUrl),
    );
  }
}

class _BackgroundImage extends StatelessWidget {
  const _BackgroundImage({required this.remoteUrl});
  final String remoteUrl;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/landing_bg.jpg',
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => CachedNetworkImage(
        imageUrl: remoteUrl,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 350),
        placeholder: (_, __) => const _AmbientFallback(),
        errorWidget: (_, __, ___) => const _AmbientFallback(),
      ),
    );
  }
}

class _AmbientFallback extends StatelessWidget {
  const _AmbientFallback();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF3A2E22),
                Color(0xFF1A1410),
                Color(0xFF080605),
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.4, -0.6),
              radius: 1.1,
              colors: [
                Color(0x66E8A75A),
                Color(0x22B86A30),
                Color(0x00000000),
              ],
              stops: [0.0, 0.35, 1.0],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x77000000)],
              stops: [0.55, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScrimOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.55),
                Colors.black.withValues(alpha: 0.40),
                Colors.black.withValues(alpha: 0.55),
                Colors.black.withValues(alpha: 0.88),
              ],
              stops: const [0.0, 0.30, 0.60, 1.0],
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.35),
              radius: 0.9,
              colors: [
                Colors.black.withValues(alpha: 0.45),
                Colors.black.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompassBadge extends StatelessWidget {
  const _CompassBadge();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Image.asset(
        'assets/logo.png',
        width: 200,
        height: 200,
        errorBuilder: (_, __, ___) => Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: const Icon(
            Icons.architecture,
            color: ForgeColors.forgeCream,
            size: 26,
          ),
        ),
      ),
    );
  }
}

class _BrandWordmark extends StatefulWidget {
  const _BrandWordmark();

  @override
  State<_BrandWordmark> createState() => _BrandWordmarkState();
}

class _BrandWordmarkState extends State<_BrandWordmark>
    with SingleTickerProviderStateMixin {
  static const _text = 'FORGEROOM';
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_text.length, (i) {
            final start = i / _text.length * 0.7;
            final raw = ((_c.value - start) / 0.3).clamp(0.0, 1.0);
            final eased = Curves.easeOutCubic.transform(raw);
            return Opacity(
              opacity: eased,
              child: Transform.translate(
                offset: Offset(0, (1 - eased) * 14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    _text[i],
                    style: GoogleFonts.cinzel(
                      color: ForgeColors.forgeCream,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.85),
                          blurRadius: 22,
                          offset: const Offset(0, 2),
                        ),
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.6),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Your AI Interior Design\nAssistant',
          textAlign: TextAlign.center,
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeCream,
            fontSize: 26,
            fontWeight: FontWeight.w600,
            height: 1.2,
            letterSpacing: -0.2,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.75),
                blurRadius: 16,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Transform your living space with architectural precision and creative AI intelligence.',
          textAlign: TextAlign.center,
          style: GoogleFonts.fraunces(
            color: Colors.white.withValues(alpha: 0.92),
            fontSize: 14.5,
            fontStyle: FontStyle.italic,
            height: 1.5,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.7),
                blurRadius: 12,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GetStartedButton extends StatefulWidget {
  const _GetStartedButton({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_GetStartedButton> createState() => _GetStartedButtonState();
}

class _GetStartedButtonState extends State<_GetStartedButton>
    with TickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  @override
  void dispose() {
    _breath.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breath, _shimmer]),
        builder: (_, __) {
          final tBreath = Curves.easeInOut.transform(_breath.value);
          final tShimmer = _shimmer.value;
          final breathScale = 1.0 + tBreath * 0.015;
          final pressScale = _pressed ? 0.97 : 1.0;
          final glowOpacity = 0.28 + tBreath * 0.20;
          final glowBlur = 26.0 + tBreath * 14.0;
          return Transform.scale(
            scale: breathScale * pressScale,
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                boxShadow: [
                  BoxShadow(
                    color: ForgeColors.forgeAmber.withValues(alpha: glowOpacity),
                    blurRadius: glowBlur,
                    spreadRadius: 2,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(40),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFE0A45F),
                            ForgeColors.forgeAmber,
                            ForgeColors.forgeRust,
                          ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [
                            Colors.white.withValues(alpha: 0.18),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment(-1.6 + tShimmer * 3.2, 0),
                      child: FractionallySizedBox(
                        widthFactor: 0.35,
                        heightFactor: 1.6,
                        child: Transform.rotate(
                          angle: -0.42,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withValues(alpha: 0.22),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.5, 1.0],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          color: ForgeColors.forgeCream,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Get Started',
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeCream,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: ForgeColors.forgeCream,
                          size: 22,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TrustBadges extends StatelessWidget {
  const _TrustBadges();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _BadgeItem(icon: Icons.verified_outlined, label: 'Pro Quality'),
        SizedBox(width: 24),
        _BadgeItem(icon: Icons.auto_awesome_outlined, label: 'AI-Powered'),
      ],
    );
  }
}

class _BadgeItem extends StatelessWidget {
  const _BadgeItem({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white.withValues(alpha: 0.85), size: 14),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
