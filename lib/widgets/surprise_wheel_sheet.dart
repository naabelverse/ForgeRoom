import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/theme.dart';

/// Index (0-5) of the wheel slice under the top pointer when rotated [degrees] clockwise.
int sliceAtPointer(double degrees) => (((-degrees % 360) + 360) % 360 ~/ 60) % 6;

/// Final rotation that lands [slice] under the pointer, at least 4 full turns past [current].
double wheelTarget({required double current, required int slice, required double jitter}) {
  final base = -(slice * 60 + 30 + jitter);
  return base + 360 * ((current + 1440 - base) / 360).ceil();
}

/// Random entry from [pool], avoiding [last] whenever the pool has more than one entry.
String pickSurprise(List<String> pool, {String? last, required Random random}) {
  final candidates = pool.length > 1 ? pool.where((e) => e != last).toList() : pool;
  return candidates[random.nextInt(candidates.length)];
}

class SurpriseVibe {
  const SurpriseVibe({required this.name, required this.icon});
  final String name;
  final IconData icon;
}

class SurpriseStyle {
  const SurpriseStyle({
    required this.name,
    required this.vibe,
    required this.description,
    required this.imageUrl,
  });
  final String name;
  final String vibe;
  final String description;
  final String imageUrl;
}

/// Wheel timings, exposed so tests can step through them.
const kSurpriseSpin = Duration(milliseconds: 3600);
const kSurprisePause = Duration(milliseconds: 400);
const _kCardHeight = 250.0;

enum SurpriseAction { startDesign, viewDetails }

typedef SurpriseResult = ({String style, String vibe, SurpriseAction action});

/// Bottom sheet: spin a 6-vibe wheel (or shuffle [fixedVibe]'s styles), then
/// flip a card to a random style. [onPicked] fires when a reveal completes
/// (the flip has finished), so the caller's no-repeat memory survives the sheet
/// being dismissed afterwards; dismissing mid-reveal records nothing.
Future<SurpriseResult?> showSurpriseWheel(
  BuildContext context, {
  required List<SurpriseVibe> vibes,
  required List<SurpriseStyle> styles,
  String? fixedVibe,
  String? lastPick,
  required Random random,
  required ValueChanged<String> onPicked,
}) {
  return showModalBottomSheet<SurpriseResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ForgeColors.paper,
    showDragHandle: true,
    builder: (_) => _SurpriseSheet(
      vibes: vibes,
      styles: styles,
      fixedVibe: fixedVibe,
      lastPick: lastPick,
      random: random,
      onPicked: onPicked,
    ),
  );
}

const _sliceFills = <Color>[
  Color(0xFFDCDDD2), // Calm
  Color(0xFFE8C7A2), // Warm
  Color(0xFFA9AE84), // Natural
  ForgeColors.forgeCharcoal, // Moody
  Color(0xFFE2A852), // Bright
  ForgeColors.clayDeep, // Luxe
];

class _SurpriseSheet extends StatefulWidget {
  const _SurpriseSheet({
    required this.vibes,
    required this.styles,
    required this.fixedVibe,
    required this.lastPick,
    required this.random,
    required this.onPicked,
  });
  final List<SurpriseVibe> vibes;
  final List<SurpriseStyle> styles;
  final String? fixedVibe;
  final String? lastPick;
  final Random random;
  final ValueChanged<String> onPicked;

  @override
  State<_SurpriseSheet> createState() => _SurpriseSheetState();
}

class _SurpriseSheetState extends State<_SurpriseSheet> with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final AnimationController _shuffle;
  late final AnimationController _flip;

  double _rotation = 0; // degrees, clockwise
  int? _landed; // vibe index once chosen
  int? _wheelWinner; // slice the wheel stopped on; dims the rest at once
  SurpriseStyle? _picked; // shown on the card front from landing
  SurpriseStyle? _result; // set once the flip ends; gates the buttons
  bool _busy = false;
  late String? _last = widget.lastPick;

  List<SurpriseStyle> _photos(String vibe) => widget.styles.where((s) => s.vibe == vibe).toList();

  int get _fixedIndex => widget.vibes.indexWhere((v) => v.name == widget.fixedVibe);

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: kSurpriseSpin);
    _shuffle = AnimationController(vsync: this, duration: const Duration(milliseconds: 945));
    _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    if (widget.fixedVibe != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reveal(_fixedIndex);
      });
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _shuffle.dispose();
    _flip.dispose();
    super.dispose();
  }

  void _again() {
    if (_busy) return;
    setState(() {
      _landed = null;
      _wheelWinner = null;
      _result = null;
      _picked = null;
      _shuffle.reset();
      _flip.reset();
    });
    if (widget.fixedVibe != null) {
      _reveal(_fixedIndex);
    } else {
      _spinWheel();
    }
  }

  Future<void> _spinWheel() async {
    if (_busy) return;
    setState(() => _busy = true);
    final index = widget.random.nextInt(widget.vibes.length);
    final jitter = widget.random.nextDouble() * 40 - 20;
    final from = _rotation;
    final to = wheelTarget(current: from, slice: index, jitter: jitter);
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _rotation = to);
    } else {
      var lastSlice = sliceAtPointer(from);
      void tick() {
        setState(() => _rotation = from + (to - from) * Curves.easeOutQuart.transform(_spin.value));
        final slice = sliceAtPointer(_rotation);
        if (slice != lastSlice) {
          lastSlice = slice;
          HapticFeedback.selectionClick();
        }
      }

      _spin.addListener(tick);
      await _spin.forward(from: 0);
      if (!mounted) return;
      _spin.removeListener(tick);
    }
    setState(() => _wheelWinner = index);
    if (!MediaQuery.disableAnimationsOf(context)) {
      await Future.delayed(kSurprisePause);
      if (!mounted) return;
    }
    await _reveal(index);
  }

  Future<void> _reveal(int index) async {
    _busy = true;
    final vibe = widget.vibes[index].name;
    final pool = _photos(vibe);
    final name = pickSurprise([for (final s in pool) s.name], last: _last, random: widget.random);
    final picked = pool.firstWhere((s) => s.name == name);
    final reduced = MediaQuery.disableAnimationsOf(context);
    // Warm the cache while the shuffle plays; failures just show the placeholder.
    for (final s in pool) {
      if (s.imageUrl.isNotEmpty) {
        precacheImage(CachedNetworkImageProvider(s.imageUrl), context, onError: (_, __) {});
      }
    }
    setState(() {
      _landed = index;
      _picked = picked;
    });
    if (reduced) {
      _flip.value = 1;
    } else {
      await _shuffle.forward(from: 0);
      if (!mounted) return;
      await _flip.forward(from: 0);
      if (!mounted) return;
    }
    _last = name;
    widget.onPicked(name);
    setState(() {
      _result = picked;
      _busy = false;
    });
  }

  void _finish(SurpriseAction action) =>
      Navigator.pop(context, (style: _result!.name, vibe: _result!.vibe, action: action));

  @override
  Widget build(BuildContext context) {
    final landed = _landed;
    final vibe = landed == null ? null : widget.vibes[landed].name;
    final fixed = widget.fixedVibe != null;
    final done = _result != null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The wheel gives way to the face-down card once it has landed.
            if (!fixed && landed == null) ...[
              Text(
                'Spin for a vibe',
                style: ForgeType.display(
                    fontSize: 18, fontWeight: FontWeight.w600, color: ForgeColors.ink),
              ),
              const SizedBox(height: 4),
              Text(
                'Land on a feeling, then we deal you a style from it.',
                textAlign: TextAlign.center,
                style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft),
              ),
              SizedBox(
                width: 220,
                height: 236,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                      top: 16,
                      child: Transform.rotate(
                        angle: _rotation * pi / 180,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(220, 220),
                            painter: _WheelPainter(
                              vibes: widget.vibes,
                              winner: _wheelWinner,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Cream with an ink edge so it reads on every slice,
                    // including the clay-dark Luxe one.
                    const Positioned(
                      top: 4,
                      child: CustomPaint(size: Size(26, 32), painter: _PointerPainter()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (vibe != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  fixed ? 'Shuffling $vibe' : 'You landed on $vibe',
                  style: ForgeType.display(
                      fontSize: 18, fontWeight: FontWeight.w600, color: ForgeColors.ink),
                ),
              ),
              const SizedBox(height: 12),
              _FlipCard(
                flip: _flip,
                shuffle: _shuffle,
                photos: _photos(vibe),
                result: _picked ?? _photos(vibe).first,
                vibe: vibe,
              ),
            ],
            const SizedBox(height: 16),
            if (vibe == null && !fixed)
              _PrimaryButton(
                key: const Key('surprise-spin'),
                label: _busy ? 'Spinning…' : 'Spin the wheel',
                onPressed: _busy ? null : _spinWheel,
              ),
            if (done) ...[
              _PrimaryButton(
                label: 'Start design with this',
                onPressed: () => _finish(SurpriseAction.startDesign),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _finish(SurpriseAction.viewDetails),
                      child: const Text('View details'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _again,
                      child: Text(fixed ? 'Shuffle again' : 'Spin again'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: ElevatedButton(onPressed: onPressed, child: Text(label)),
      );
}

class _FlipCard extends StatelessWidget {
  const _FlipCard({
    required this.flip,
    required this.shuffle,
    required this.photos,
    required this.result,
    required this.vibe,
  });
  final AnimationController flip;
  final AnimationController shuffle;
  final List<SurpriseStyle> photos;
  final SurpriseStyle result;
  final String vibe;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([flip, shuffle]),
      builder: (context, _) {
        final t = Curves.easeInOut.transform(flip.value);
        final photo = photos[(shuffle.value * 9).floor().clamp(0, 8) % photos.length];
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(t * pi),
          child: t >= 0.5
              // Mirror the front back so it reads correctly past the half turn.
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(pi),
                  child: _CardFront(style: result, vibe: vibe),
                )
              : _CardBack(url: photo.imageUrl),
        );
      },
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(ForgeRadius.card),
      child: SizedBox(
        height: _kCardHeight,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: ForgeColors.clay),
            if (url.isNotEmpty)
              Opacity(
                opacity: 0.35,
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const SizedBox.shrink(),
                  errorWidget: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            Center(
              child: Text('?',
                  style: ForgeType.display(fontSize: 72, color: ForgeColors.forgeCream)),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.style, required this.vibe});
  final SurpriseStyle style;
  final String vibe;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('surprise-result'),
      height: _kCardHeight,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 130,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl: style.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const ColoredBox(color: ForgeColors.clayTint),
                  errorWidget: (_, __, ___) => const ColoredBox(color: ForgeColors.clayTint),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: ForgeColors.clayTint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(vibe,
                        style: ForgeType.ui(fontSize: 11.5, color: ForgeColors.clayDeep)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(style.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.display(
                          fontSize: 22, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                  const SizedBox(height: 4),
                  Flexible(
                    child: Text(style.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: ForgeType.ui(fontSize: 13, height: 1.4, color: ForgeColors.inkSoft)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.vibes, required this.winner});
  final List<SurpriseVibe> vibes;
  final int? winner;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < vibes.length; i++) {
      final alpha = winner != null && winner != i ? 0.32 : 1.0;
      final start = (i * 60 - 90) * pi / 180;
      canvas.drawArc(rect, start, pi / 3, true,
          Paint()..color = _sliceFills[i].withValues(alpha: alpha));
      final textColor = (i == 3 || i == 5 ? ForgeColors.forgeCream : ForgeColors.ink)
          .withValues(alpha: alpha);
      // Label sits on the slice's mid-angle, upright along the radius.
      final mid = start + pi / 6;
      canvas.save();
      canvas.translate(c.dx + cos(mid) * r * 0.64, c.dy + sin(mid) * r * 0.64);
      canvas.rotate(mid + pi / 2);
      final icon = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(vibes[i].icon.codePoint),
          style: TextStyle(
            fontSize: 20,
            fontFamily: vibes[i].icon.fontFamily,
            package: vibes[i].icon.fontPackage,
            color: textColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      icon.paint(canvas, Offset(-icon.width / 2, -icon.height - 2));
      icon.dispose();
      final label = TextPainter(
        text: TextSpan(
          text: vibes[i].name.replaceFirst(' & ', ' &\n'),
          style: ForgeType.ui(fontSize: 10, fontWeight: FontWeight.w600, color: textColor),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(-label.width / 2, 0));
      label.dispose();
      canvas.restore();
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = ForgeColors.ink,
    );
    canvas.drawCircle(c, 16, Paint()..color = ForgeColors.paper);
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.winner != winner;
}

/// The downward pin above the wheel: cream fill, ink outline.
class _PointerPainter extends CustomPainter {
  const _PointerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    // Plain offset fill for the shadow: canvas.drawShadow didn't render on a
    // phone browser, which took the whole pointer with it.
    canvas.drawPath(path.shift(const Offset(0, 1.5)),
        Paint()..color = ForgeColors.ink.withValues(alpha: 0.25));
    canvas.drawPath(path, Paint()..color = ForgeColors.forgeCream);
    canvas.drawPath(
      path,
      Paint()
        ..color = ForgeColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter oldDelegate) => false;
}
