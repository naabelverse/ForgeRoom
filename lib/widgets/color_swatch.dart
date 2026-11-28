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

/// The report's palette as a paint card: tall chips with name and hex.
class ColorPaletteStrip extends StatelessWidget {
  const ColorPaletteStrip({super.key, required this.palette});
  final List<ColorSwatchEntry> palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, c) in palette.indexed) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(ForgeSpace.sm, ForgeSpace.sm, ForgeSpace.lg, ForgeSpace.sm),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.color,
                      borderRadius: BorderRadius.circular(ForgeRadius.chip),
                      border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
                    ),
                  ),
                  const SizedBox(width: ForgeSpace.md),
                  Expanded(
                    child: Text(c.name, style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                  ),
                  SelectableText(
                    c.hex.toUpperCase(),
                    style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.inkSoft, fontFeatures: ForgeType.tabular),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
