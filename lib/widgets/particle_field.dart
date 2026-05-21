import 'dart:math' as math;
import 'package:flutter/material.dart';

class ParticleField extends StatefulWidget {
  const ParticleField({
    super.key,
    this.count = 40,
    this.color = const Color(0xFFD18B43),
    this.maxRadius = 2.4,
    this.speed = 1.0,
  });

  final int count;
  final Color color;
  final double maxRadius;
  final double speed;

  @override
  State<ParticleField> createState() => _ParticleFieldState();
}

class _ParticleFieldState extends State<ParticleField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 18))
        ..repeat();
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(7);
    _particles = List.generate(widget.count, (_) => _Particle.random(rng));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          painter: _ParticlePainter(
            particles: _particles,
            t: _c.value,
            color: widget.color,
            maxRadius: widget.maxRadius,
            speed: widget.speed,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Particle {
  _Particle({
    required this.x,
    required this.yOffset,
    required this.radius,
    required this.opacity,
    required this.driftAmp,
    required this.driftFreq,
    required this.speedFactor,
  });

  final double x;
  final double yOffset;
  final double radius;
  final double opacity;
  final double driftAmp;
  final double driftFreq;
  final double speedFactor;

  factory _Particle.random(math.Random r) {
    return _Particle(
      x: r.nextDouble(),
      yOffset: r.nextDouble(),
      radius: 0.4 + r.nextDouble(),
      opacity: 0.18 + r.nextDouble() * 0.55,
      driftAmp: 0.02 + r.nextDouble() * 0.05,
      driftFreq: 0.6 + r.nextDouble() * 1.6,
      speedFactor: 0.55 + r.nextDouble() * 0.9,
    );
  }
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter({
    required this.particles,
    required this.t,
    required this.color,
    required this.maxRadius,
    required this.speed,
  });

  final List<_Particle> particles;
  final double t;
  final Color color;
  final double maxRadius;
  final double speed;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final progress = ((t * speed * p.speedFactor) + p.yOffset) % 1.0;
      final y = (1.0 - progress) * size.height;
      final wobble = math.sin(progress * math.pi * 2 * p.driftFreq) * p.driftAmp;
      final x = (p.x + wobble) * size.width;
      final fade = math.sin(progress * math.pi);
      final paint = Paint()
        ..color = color.withValues(alpha: (p.opacity * fade).clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), p.radius * maxRadius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter old) => old.t != t;
}
