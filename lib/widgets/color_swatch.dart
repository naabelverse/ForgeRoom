import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/design_report.dart';
import '../utils/theme.dart';

/// A row of flat paint chips: the app's recurring colour motif.
class ChipStrip extends StatelessWidget {
  const ChipStrip({super.key, required this.colors, this.height = 10, this.gap = 2, this.radius = 2});
  final List<Color> colors;
  final double height;
  final double gap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (colors.isEmpty) return SizedBox(height: height);
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in colors.indexed) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(child: DecoratedBox(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(radius)))),
          ],
        ],
      ),
    );
  }
}

/// The picture for a saved design: its render when there is one, otherwise
/// its palette laid out as tall chips (never an empty grey box).
class DesignThumb extends StatelessWidget {
  const DesignThumb({super.key, required this.report, this.borderRadius = BorderRadius.zero});
  final DesignReport report;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final url = report.generatedImageUrl;
    final colors = report.colorPalette.take(5).map((c) => c.color).toList();
    final fallback = colors.isEmpty
        ? const ColoredBox(color: ForgeColors.greenTint, child: Center(child: Icon(Icons.chair_outlined, color: ForgeColors.green)))
        : ChipStrip(colors: colors, height: double.infinity, gap: 0, radius: 0);
    return ClipRRect(
      borderRadius: borderRadius,
      child: (url == null || url.isEmpty)
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              fadeInDuration: ForgeMotion.base,
              placeholder: (_, __) => fallback,
              errorWidget: (_, __, ___) => fallback,
            ),
    );
  }
}

/// The report's palette: tall chips up to five to a row, each with name and hex.
/// Fewer to a row when a hex code would not fit on one line (run 24, text ×1.3).
class ColorPaletteStrip extends StatelessWidget {
  const ColorPaletteStrip({super.key, required this.palette});
  final List<ColorSwatchEntry> palette;

  static final _hexStyle = ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft, fontFeatures: ForgeType.tabular);

  @override
  Widget build(BuildContext context) {
    final hex = TextPainter(
      text: TextSpan(text: '#DDDDDD', style: _hexStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final minChip = hex.width + 2;
    hex.dispose();
    return LayoutBuilder(builder: (context, box) {
      final perRow = ((box.maxWidth + 10) / (minChip + 10)).floor().clamp(1, 5);
      return _rows(perRow);
    });
  }

  Widget _rows(int perRow) {
    return Column(
      children: [
        for (var start = 0; start < palette.length; start += perRow)
          Padding(
            padding: EdgeInsets.only(top: start == 0 ? 0 : ForgeSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = start; i < start + perRow; i++) ...[
                  if (i > start) const SizedBox(width: 10),
                  Expanded(child: i < palette.length ? _chip(palette[i]) : const SizedBox.shrink()),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _chip(ColorSwatchEntry c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 80,
            decoration: BoxDecoration(
              color: c.color,
              borderRadius: BorderRadius.circular(ForgeRadius.control),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
          ),
          const SizedBox(height: 6),
          Text(c.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ForgeType.ui(fontSize: 13, fontWeight: FontWeight.w600, height: 1.25, color: ForgeColors.ink)),
          SelectableText(c.hex.toUpperCase(), style: _hexStyle),
        ],
      );
}
