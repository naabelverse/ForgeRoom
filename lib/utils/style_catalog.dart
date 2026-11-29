import 'constants.dart';

/// Single source of truth for the Input screen's style picker — the featured
/// "Popular" set, the full browsable catalogue, and the mood → suggested-styles
/// mapping. Kept separate from the rich Explore catalogue (which couples each
/// style to a photo/icon/description); here we only need the names.
class StyleCatalog {
  StyleCatalog._();

  /// The full selectable set, shown in the "Browse all styles" modal. Names
  /// are a superset of the Explore styles (explore_screen.dart `_styles`).
  /// The six presets come first so a Default-style pick is always present, then
  /// the rest of the catalogue (the five overlapping names are not repeated).
  static const List<String> all = [
    // Presets (also [popular]) — keep first.
    'Minimalist', 'Scandinavian', 'Industrial', 'Tropical', 'Modern', 'Japandi',
    // Rest of the Explore catalogue, in catalogue order.
    'Warm Minimalist', 'Wabi-Sabi', 'Organic Modern', 'Contemporary',
    'Mid-Century Modern', 'Urban Modern', 'Luxe Modern', 'High-Tech',
    'Retrofuturism', 'Industrial Chic', 'Modern Glam', 'Transitional Glam',
    'Art Deco', 'Hollywood Regency', 'Maximalist', 'Traditional',
    'Transitional', 'Victorian', 'Art Nouveau', 'Arts & Crafts', 'Baroque',
    'Neoclassical', 'French Country', 'Grandmillennial', 'Preppy / Ivy League',
    'Rustic', 'Farmhouse', 'Modern Farmhouse', 'Cottagecore', 'Shabby Chic',
    'Tuscan', 'Lodge / Cabin', 'Southwestern', 'Coastal / Hamptons',
    'Mediterranean', 'Tropical / Balinese', 'Bohemian (Boho)', 'Eclectic',
    'Maximalist Boho', 'Dark Academia', 'Cottagecore Eclectic', 'Japanese Zen',
    'Moroccan', 'Peranakan / Nyonya', 'Balinese', 'Korean Minimal',
    'Indian / Ethnic', 'Muji-style', 'Quiet Luxury', 'Old Money Aesthetic',
    'Biophilic',
  ];

  /// The featured set shown when no mood is chosen ("Popular styles"). Reuses
  /// the existing six presets so it stays in sync with the Default-style
  /// preference. Edit freely — values must exist in [all].
  static const List<String> popular = AppConstants.designStyles;

  /// Explore vibe → its styles. Drives both the Explore vibe filter and the
  /// Input screen's "Suggested for this mood". Keys are the Explore vibe names
  /// verbatim; values are exactly the Explore styles (explore_screen.dart
  /// `_styles`), and each style belongs to ONE vibe only so the AI never gets
  /// a style whose look pulls against the chosen vibe. Any mood without an
  /// entry here falls back to [popular].
  static const Map<String, List<String>> moodSuggestions = {
    'Calm & Airy': ['Scandinavian', 'Minimalist', 'Japandi', 'Coastal / Hamptons'],
    'Warm & Cosy': ['Farmhouse', 'Rustic', 'Cottagecore'],
    'Natural & Earthy': ['Organic Modern', 'Wabi-Sabi', 'Tropical', 'Mediterranean'],
    'Moody & Bold': ['Industrial', 'Dark Academia', 'Art Deco'],
    'Bright & Playful': ['Bohemian (Boho)', 'Mid-Century Modern', 'Maximalist'],
    'Luxe & Polished': ['Quiet Luxury', 'Neoclassical', 'Modern Glam'],
  };

  /// The featured styles to show for [mood]: its mapped suggestions (up to 6),
  /// or [popular] when no (non-empty) mapping exists yet.
  static List<String> suggestedFor(String mood) {
    final mapped = moodSuggestions[mood];
    if (mapped == null || mapped.isEmpty) return popular;
    return mapped.take(6).toList();
  }

  /// Whether [mood] has a real suggestion mapping (drives the section label:
  /// "Suggested for this mood" vs "Popular styles").
  static bool hasSuggestions(String mood) {
    final mapped = moodSuggestions[mood];
    return mapped != null && mapped.isNotEmpty;
  }
}
