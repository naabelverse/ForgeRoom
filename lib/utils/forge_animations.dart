import 'package:flutter/material.dart';

import 'theme.dart';

class ForgeAnimations {
  ForgeAnimations._();

  /// Forward navigation: fade + a small rise, ease-out. Exit is faster than
  /// enter so going back feels immediate.
  static Route<T> fadeThrough<T>(Widget page) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: ForgeMotion.page,
      reverseTransitionDuration: ForgeMotion.fast,
      transitionsBuilder: (context, animation, __, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        final curved = CurvedAnimation(parent: animation, curve: ForgeMotion.easeOut);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.015), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// A short settle-in for content that arrives after a load. Delays are
  /// capped so nothing waits on choreography; Reduce Motion shows it at once.
  static Widget fadeInUp(Widget child, {Duration delay = Duration.zero}) {
    return _FadeInUp(delay: delay, child: child);
  }
}

/// Press feedback: scales to 0.97 the instant a finger lands, springs back on
/// release. Uses raw pointer events, so it can also wrap a Material button
/// without fighting its gesture. Pass [onTap] to make the child tappable;
/// pass [enabled] false to keep it still (e.g. a disabled button).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
    this.enabled = true,
    this.duration = ForgeMotion.press,
  });
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool enabled;
  final Duration duration;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (widget.enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    Widget child = AnimatedScale(
      scale: _down ? widget.scale : 1,
      duration: widget.duration,
      curve: ForgeMotion.easeOut,
      child: widget.child,
    );
    if (widget.onTap != null) {
      child = GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: child);
    }
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: child,
    );
  }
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
      AnimationController(vsync: this, duration: ForgeMotion.base);
  late final Animation<double> _curve =
      CurvedAnimation(parent: _c, curve: ForgeMotion.easeOut);

  @override
  void initState() {
    super.initState();
    final ms = widget.delay.inMilliseconds.clamp(0, 160);
    Future.delayed(Duration(milliseconds: ms), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
