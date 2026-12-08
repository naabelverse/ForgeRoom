import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../utils/theme.dart';

/// A thin line of recent values (no axes), for the KPI strip.
class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, required this.color, this.height = 28});
  final List<num> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _SparkPainter(values, color)),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);
  final List<num> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final top = values.reduce(math.max).toDouble();
    final line = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 1 - (top == 0 ? 0 : values[i] / top * (size.height - 3));
      i == 0 ? line.moveTo(x, y) : line.lineTo(x, y);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.08));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}

/// Designs per day: rendered (clay) under text-only (clay tint).
class StackedBarChart extends StatelessWidget {
  const StackedBarChart(this.days, {super.key, this.labels, this.tooltips, this.height = 160});

  /// (rendered, textOnly) per day, oldest first.
  final List<(int rendered, int textOnly)> days;

  /// Optional tooltip label per day (e.g. the date).
  final List<String>? labels;

  /// Full tooltip text per day; replaces the rendered / text-only message.
  final List<String>? tooltips;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = days.fold<int>(0, (m, d) => math.max(m, d.$1 + d.$2));
    final gap = days.length > 40 ? 1.0 : 2.0;
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Tooltip(
                message: tooltips?[i] ??
                    '${labels != null ? '${labels![i]}: ' : ''}${days[i].$1} rendered, ${days[i].$2} text-only',
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gap),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _bar(days[i].$2, top, ForgeColors.clayTint, roundTop: true),
                      _bar(days[i].$1, top, ForgeColors.clay, roundTop: days[i].$2 == 0),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(int value, int max, Color color, {required bool roundTop}) {
    if (value == 0 || max == 0) return const SizedBox.shrink();
    return Container(
      height: value / max * (height - 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: roundTop ? const BorderRadius.vertical(top: Radius.circular(3)) : null,
      ),
    );
  }
}

/// Horizontal bars with a label and value, e.g. top styles or star ratings.
class BarList extends StatelessWidget {
  const BarList(this.items, {super.key, this.color = ForgeColors.clay, this.labelWidth = 110});
  final List<(String label, num value)> items;
  final Color color;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final top = items.fold<num>(0, (m, i) => math.max(m, i.$2));
    return Column(
      children: [
        for (final (label, value) in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: labelWidth,
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink)),
                ),
                Expanded(
                  child: Container(
                    height: 8,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(color: ForgeColors.chalk, borderRadius: BorderRadius.circular(4)),
                    child: FractionallySizedBox(
                      widthFactor: top == 0 ? 0 : value / top,
                      child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
                    ),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Text('$value',
                      textAlign: TextAlign.right,
                      style: ForgeType.ui(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ForgeColors.ink,
                          fontFeatures: ForgeType.tabular)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
