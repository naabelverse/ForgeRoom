import 'package:flutter/material.dart';

/// Maps a design-style name to its glyph. Shared by the Input screen's style
/// picker and the Default-style preference sheet so the two read identically.
IconData styleIcon(String style) {
  switch (style) {
    case 'Minimalist':
      return Icons.crop_square_rounded;
    case 'Scandinavian':
      return Icons.ac_unit_rounded;
    case 'Industrial':
      return Icons.build_rounded;
    case 'Tropical':
      return Icons.local_florist_rounded;
    case 'Modern':
      return Icons.architecture_rounded;
    case 'Japandi':
      return Icons.spa_rounded;
    default:
      return Icons.palette_rounded;
  }
}
