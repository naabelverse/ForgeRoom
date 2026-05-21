import 'package:flutter/material.dart';
import '../models/design_report.dart';
import '../utils/theme.dart';
import 'forge_card.dart';

class ColorPaletteStrip extends StatelessWidget {
  const ColorPaletteStrip({super.key, required this.palette});
  final List<ColorSwatchEntry> palette;

  @override
  Widget build(BuildContext context) {
    return ForgeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Color Palette', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12, runSpacing: 12,
            children: palette.map((c) => _Swatch(entry: c)).toList(),
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.entry});
  final ColorSwatchEntry entry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56, height: 56,
          decoration: BoxDecoration(
            color: entry.color,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
        ),
        const SizedBox(height: 6),
        Text(entry.name, style: const TextStyle(fontSize: 11)),
        Text(entry.hex, style: const TextStyle(fontSize: 10, color: ForgeColors.forgeSlate)),
      ],
    );
  }
}