import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/forge_button.dart';
import '../widgets/paywall_sheet.dart';
import 'report_screen.dart';

/// Shows the pipeline's real stages one at a time, so the wait explains
/// itself: photo → plan → furniture → render. A four-part bar shows overall
/// progress, the current step gets a small looping illustration.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, this.onResultLeft, this.onWaitAtHome});

  /// Handed to the result screen as its onLeft.
  final VoidCallback? onResultLeft;

  /// Run 6/17/21 (AO): leaves this screen while the design keeps going; the
  /// caller shows its progress and opens the result when it is ready.
  final VoidCallback? onWaitAtHome;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  // One-shot guard for the `done` transition. A rebuild while we're still on
  // this screen (e.g. another notifyListeners before navigation completes)
  // must not fire the notification or push the report a second time.
  bool _handledDone = false;
  bool _handledQuota = false;

  static const _stages = [
    (DesignFlowStage.analyzingImage, 'Reading your room photo', 'Looking at the walls, floor and light.'),
    (DesignFlowStage.generatingDesign, 'Writing the design plan', 'Picking a layout and colours for your style.'),
    (DesignFlowStage.fetchingProducts, 'Finding IKEA pieces that fit', 'Matching pieces to the size of your room.'),
    (DesignFlowStage.renderingImage, 'Rendering the new room', 'The slowest step. Almost there.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Consumer<DesignFlowProvider>(
          builder: (context, flow, _) {
            if (flow.stage == DesignFlowStage.done && !_handledDone) {
              _handledDone = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                // Raise the "design ready" notification (OS + in-app) before
                // routing on to the report.
                context.read<NotificationsProvider>().onDesignComplete(flow.report);
                Navigator.pushReplacement(context, ForgeAnimations.fadeThrough(ReportScreen(onLeft: widget.onResultLeft)));
              });
            }

            if (flow.stage == DesignFlowStage.quotaExceeded && !_handledQuota && flow.billingState != null) {
              _handledQuota = true;
              final billing = flow.billingState!;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                // Back to the form, then the paywall over it.
                final nav = Navigator.of(context);
                nav.pop();
                showPaywall(nav.context, billing);
              });
            }

            if (flow.stage == DesignFlowStage.error) {
              return Padding(
                padding: const EdgeInsets.all(ForgeSpace.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Text('The design did not finish', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: ForgeSpace.lg),
                    ErrorNote(flow.error ?? 'Something went wrong. Please try again.'),
                    const Spacer(),
                    ForgeButton(label: 'Back to the form', onPressed: () => Navigator.pop(context)),
                  ],
                ),
              );
            }

            // Index into _stages; idle shows step 1, done holds on step 4.
            final step = _stages.indexWhere((s) => s.$1 == flow.stage);
            final i = step < 0 ? (flow.stage == DesignFlowStage.done ? 3 : 0) : step;
            final still = MediaQuery.disableAnimationsOf(context);
            final swap = still ? Duration.zero : const Duration(milliseconds: 450);
            return Padding(
              padding: const EdgeInsets.all(ForgeSpace.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  _Segments(step: i, still: still),
                  const SizedBox(height: ForgeSpace.xxl),
                  Center(
                    child: ExcludeSemantics(
                      child: SizedBox(
                        width: 220,
                        height: 176,
                        child: AnimatedSwitcher(
                          duration: swap,
                          switchInCurve: ForgeMotion.easeOut,
                          switchOutCurve: ForgeMotion.easeOut,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
                          ),
                          child: _StageArt(step: i, still: still, key: ValueKey(i)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: ForgeSpace.xl),
                  Semantics(
                    liveRegion: true,
                    label: 'Designing your room. Step ${i + 1} of 4, ${_stages[i].$2}. ${_stages[i].$3}',
                    excludeSemantics: true,
                    // A floor, not a fixed height: large text (font scale 1.3+) needs more room.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 140, minWidth: double.infinity),
                      child: AnimatedSwitcher(
                        duration: swap,
                        switchInCurve: ForgeMotion.easeOut,
                        switchOutCurve: ForgeMotion.easeOut,
                        layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topLeft, children: [...prev, if (cur != null) cur]),
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a),
                            child: child,
                          ),
                        ),
                        child: Column(
                          key: ValueKey(i),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Step ${i + 1} of 4', style: ForgeType.ui(fontSize: 13, fontWeight: FontWeight.w700, color: ForgeColors.inkSoft)),
                            const SizedBox(height: ForgeSpace.xs),
                            Text(_stages[i].$2, style: ForgeType.display(fontSize: 26, height: 1.15, color: ForgeColors.ink)),
                            const SizedBox(height: ForgeSpace.sm),
                            Text(_stages[i].$3, style: ForgeType.ui(fontSize: 15, height: 1.4, color: ForgeColors.inkSoft)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                  if (widget.onWaitAtHome != null) ...[
                    ForgeButton(
                      label: 'Wait at Home',
                      style: ForgeButtonStyle.outline,
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onWaitAtHome!();
                      },
                    ),
                    const SizedBox(height: ForgeSpace.sm),
                    Center(
                      child: Text("We'll tell you when it's ready.",
                          textAlign: TextAlign.center,
                          style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

const _mustard = Color(0xFFC9A04A);
const _sand = Color(0xFFD9C3A5);

/// Four bars in brand-chip colours. Done bars are full; the running bar
/// creeps toward 90% over a rough estimate so it never claims to be finished.
class _Segments extends StatelessWidget {
  const _Segments({required this.step, required this.still});
  final int step;
  final bool still;

  static const _colors = [ForgeColors.clay, _mustard, ForgeColors.olive, ForgeColors.ink];
  // ponytail: fixed guesses per stage; feed real timings if the API ever reports progress.
  static const _estimate = [Duration(seconds: 8), Duration(seconds: 12), Duration(seconds: 8), Duration(seconds: 30)];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var j = 0; j < 4; j++) ...[
          if (j > 0) const SizedBox(width: ForgeSpace.xs),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: ColoredBox(
                  color: ForgeColors.line,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: j < step ? 1 : (j == step ? 0.9 : 0)),
                    duration: still ? Duration.zero : (j == step ? _estimate[j] : ForgeMotion.page),
                    curve: j == step ? Curves.easeOutCubic : ForgeMotion.easeOut,
                    builder: (_, v, __) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: v,
                      child: ColoredBox(color: _colors[j]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The looping illustration for one step. Keyed by step, so each step gets
/// a fresh controller with its own loop length.
class _StageArt extends StatefulWidget {
  const _StageArt({super.key, required this.step, required this.still});
  final int step;
  final bool still;

  @override
  State<_StageArt> createState() => _StageArtState();
}

class _StageArtState extends State<_StageArt> with SingleTickerProviderStateMixin {
  static const _loop = [1100, 2400, 2600, 3200];
  // Frame shown when animations are off: scan mid-way, lines written,
  // cards fanned, room revealed.
  static const _rest = [0.5, 0.8, 0.7, 0.8];

  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: _loop[widget.step]));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_StageArt old) {
    super.didUpdateWidget(old);
    if (old.still != widget.still) _sync();
  }

  void _sync() {
    if (widget.still) {
      _c.stop();
      _c.value = _rest[widget.step];
    } else {
      _c.repeat(reverse: widget.step == 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  // A childless CustomPaint sizes to zero under the switcher's loose Stack
  // constraints, so it must be told to fill its box.
  Widget build(BuildContext context) => SizedBox.expand(child: CustomPaint(painter: _ArtPainter(widget.step, _c)));
}

/// Draws on a 200×160 grid, scaled to fit.
class _ArtPainter extends CustomPainter {
  _ArtPainter(this.step, this.t) : super(repaint: t);
  final int step;
  final Animation<double> t;

  static Paint _fill(Color c) => Paint()..color = c;
  static final _stroke = Paint()
    ..color = ForgeColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static RRect _rr(double l, double t, double w, double h, double r) => RRect.fromLTRBR(l, t, l + w, t + h, Radius.circular(r));

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / 200, size.height / 160);
    canvas.translate((size.width - 200 * s) / 2, (size.height - 160 * s) / 2);
    canvas.scale(s);
    switch (step) {
      case 0:
        _photo(canvas, t.value);
      case 1:
        _plan(canvas, t.value);
      case 2:
        _cards(canvas, t.value);
      default:
        _render(canvas, t.value);
    }
  }

  // Step 1: a photo with a clay scan line sweeping down it.
  void _photo(Canvas c, double v) {
    final frame = _rr(45, 30, 110, 96, 8);
    c.drawRRect(frame, _fill(ForgeColors.paper));
    c.drawPath(Path()..moveTo(55, 110)..relativeLineTo(28, -32)..relativeLineTo(20, 22)..relativeLineTo(14, -14)..relativeLineTo(28, 24)..close(), _fill(_sand));
    c.drawCircle(const Offset(128, 54), 9, _fill(_mustard));
    c.drawRRect(frame, _stroke);
    c.drawRect(Rect.fromLTWH(45, 36 + 74 * Curves.easeInOut.transform(v), 110, 3), _fill(ForgeColors.clay));
  }

  // Step 2: a page whose lines write themselves, staggered.
  void _plan(Canvas c, double v) {
    final page = _rr(60, 18, 80, 120, 6);
    c.drawRRect(page, _fill(ForgeColors.paper));
    c.drawRRect(page, _stroke);
    const lines = [(40.0, 52.0, 6.0), (58.0, 42.0, 5.0), (74.0, 48.0, 5.0), (90.0, 34.0, 5.0)];
    for (var i = 0; i < lines.length; i++) {
      final (y, w, h) = lines[i];
      final local = (v - i * 0.104) % 1;
      final k = Curves.easeInOut.transform(math.min(local / 0.5, 1));
      c.drawRRect(_rr(74, y, w * k, h, 2), _fill(i == 0 ? ForgeColors.clay : ForgeColors.inkSoft));
    }
  }

  // Step 3: three catalogue cards rise, then fan out from a shared pivot.
  void _cards(Canvas c, double v) {
    final rise = Curves.easeOutBack.transform(((v - 0.1) / 0.2).clamp(0.0, 1.0));
    final fan = Curves.easeOutBack.transform(((v - 0.3) / 0.25).clamp(0.0, 1.0));
    final fade = v > 0.85 ? 1 - (v - 0.85) / 0.15 : 1.0;
    final op = (((v - 0.1) / 0.2).clamp(0.0, 1.0) * fade).clamp(0.0, 1.0);
    if (op <= 0) return;
    c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, op));
    // Middle card last so it sits on top.
    for (final (dx, deg, art) in [(-34.0, -16.0, _sofaArt), (34.0, 16.0, _plantArt), (0.0, 0.0, _lampArt)]) {
      c.save();
      c.translate(100 + dx * fan, 104 + 20 * (1 - rise));
      c.rotate(deg * fan * math.pi / 180);
      c.translate(-100, -104);
      final card = _rr(72, 26, 56, 78, 6);
      c.drawRRect(card, _fill(ForgeColors.paper));
      c.drawRRect(card, _stroke);
      art(c);
      c.drawRRect(_rr(80, 88, 26, 4, 2), _fill(ForgeColors.inkSoft));
      c.drawRRect(_rr(80, 95, 16, 4, 2), _fill(_mustard));
      c.restore();
    }
    c.restore();
  }

  static void _sofaArt(Canvas c) {
    c.drawRRect(_rr(82, 58, 36, 16, 4), _fill(ForgeColors.clay));
    c.drawRRect(_rr(86, 50, 28, 10, 3), _fill(ForgeColors.clayDeep));
  }

  static void _plantArt(Canvas c) {
    c.drawOval(Rect.fromCenter(center: const Offset(100, 58), width: 14, height: 32), _fill(ForgeColors.olive));
    c.drawPath(Path()..moveTo(92, 68)..lineTo(108, 68)..lineTo(106, 80)..lineTo(94, 80)..close(), _fill(ForgeColors.inkSoft));
  }

  static void _lampArt(Canvas c) {
    c.drawRect(const Rect.fromLTWH(99, 46, 2, 34), _fill(ForgeColors.ink));
    c.drawPath(Path()..moveTo(90, 46)..lineTo(110, 46)..lineTo(106, 34)..lineTo(94, 34)..close(), _fill(_mustard));
  }

  // Step 4: a band of light sweeps across a dashed sketch and leaves the
  // coloured room behind it.
  void _render(Canvas c, double v) {
    final frame = _rr(20, 20, 160, 120, 8);
    c.drawRRect(frame, _fill(ForgeColors.paper));
    final dash = Paint()
      ..color = ForgeColors.inkSoft
      ..strokeWidth = 1.5;
    _dashRect(c, const Rect.fromLTWH(118, 34, 44, 40), dash);
    _dashRect(c, const Rect.fromLTWH(32, 76, 96, 30), dash);
    _dashLine(c, const Offset(20, 104), const Offset(180, 104), dash);

    final p = Curves.easeInOut.transform(math.min(v / 0.7, 1));
    final fade = v > 0.9 ? 1 - (v - 0.9) / 0.1 : 1.0;
    c.save();
    c.clipRRect(frame);
    c.clipRect(Rect.fromLTWH(20, 20, 160 * p, 120));
    c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, fade));
    c.drawRect(const Rect.fromLTWH(20, 20, 160, 120), _fill(ForgeColors.clayTint));
    c.drawRect(const Rect.fromLTWH(20, 104, 160, 36), _fill(_sand));
    const win = Rect.fromLTWH(118, 34, 44, 40);
    c.drawRect(win, _fill(ForgeColors.paper));
    c.drawRect(win, Paint()..color = ForgeColors.clayDeep..style = PaintingStyle.stroke..strokeWidth = 2);
    c.drawRRect(_rr(38, 82, 80, 30, 7), _fill(ForgeColors.clay));
    for (final r in [_rr(46, 66, 64, 22, 6), _rr(32, 76, 16, 36, 6), _rr(108, 76, 16, 36, 6)]) {
      c.drawRRect(r, _fill(ForgeColors.clayDeep));
    }
    c.drawRect(const Rect.fromLTWH(42, 112, 4, 7), _fill(ForgeColors.ink));
    c.drawRect(const Rect.fromLTWH(110, 112, 4, 7), _fill(ForgeColors.ink));
    c.drawPath(Path()..moveTo(150, 104)..lineTo(172, 104)..lineTo(169, 126)..lineTo(153, 126)..close(), _fill(ForgeColors.inkSoft));
    c.drawOval(Rect.fromCenter(center: const Offset(161, 94), width: 14, height: 28), _fill(ForgeColors.olive));
    c.restore();
    c.restore();
    c.drawRRect(frame, _stroke);

    final beam = v < 0.7 ? 0.9 : 0.9 * (1 - ((v - 0.7) / 0.05).clamp(0.0, 1.0));
    if (beam > 0) c.drawRRect(_rr(16 + 150 * p, 16, 8, 128, 4), _fill(Color.fromRGBO(255, 248, 240, beam)));
  }

  static void _dashLine(Canvas c, Offset a, Offset b, Paint p) {
    final d = b - a;
    final len = d.distance;
    final u = d / len;
    for (double s = 0; s < len; s += 8) {
      c.drawLine(a + u * s, a + u * math.min(s + 4, len), p);
    }
  }

  static void _dashRect(Canvas c, Rect r, Paint p) {
    _dashLine(c, r.topLeft, r.topRight, p);
    _dashLine(c, r.topRight, r.bottomRight, p);
    _dashLine(c, r.bottomRight, r.bottomLeft, p);
    _dashLine(c, r.bottomLeft, r.topLeft, p);
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.step != step || old.t != t;
}
