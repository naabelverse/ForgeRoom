import 'package:flutter/material.dart';

class ForgeAnimations {
  ForgeAnimations._();

  static Route<T> fadeThrough<T>(Widget page) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      transitionsBuilder: (_, animation, __, child) {
        final fade = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic);
        final scale = Tween<double>(begin: 1.02, end: 1.0).animate(fade);
        return FadeTransition(
          opacity: fade,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
    );
  }

  static Widget fadeInUp(Widget child, {Duration delay = Duration.zero}) {
    return _FadeInUp(delay: delay, child: child);
  }

  /// Reveals [page] over the current screen with an expanding circular clip,
  /// echoing the splash wordmark's glyph "growing to fill" the frame.
  static Route<T> circleReveal<T>(
    Widget page, {
    Alignment origin = Alignment.center,
  }) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: const Duration(milliseconds: 650),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOutCubic,
        );
        return AnimatedBuilder(
          animation: curved,
          builder: (_, __) => ClipPath(
            clipper: _CircleRevealClipper(
              fraction: curved.value,
              origin: origin,
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _CircleRevealClipper extends CustomClipper<Path> {
  const _CircleRevealClipper({required this.fraction, required this.origin});

  final double fraction;
  final Alignment origin;

  @override
  Path getClip(Size size) {
    final center = origin.alongSize(size);
    // Distance from the origin to the farthest corner, so the circle fully
    // covers the screen at fraction == 1.
    double maxR = 0;
    for (final corner in [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ]) {
      final d = (corner - center).distance;
      if (d > maxR) maxR = d;
    }
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: fraction * maxR));
  }

  @override
  bool shouldReclip(_CircleRevealClipper oldClipper) =>
      oldClipper.fraction != fraction || oldClipper.origin != origin;
}

class _FadeInUp extends StatefulWidget {
  const _FadeInUp({required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;
  @override
  State<_FadeInUp> createState() => _FadeInUpState();
}

class _FadeInUpState extends State<_FadeInUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<double> _opacity =
      CurvedAnimation(parent: _c, curve: Curves.easeOut);
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () { if (mounted) _c.forward(); });
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}