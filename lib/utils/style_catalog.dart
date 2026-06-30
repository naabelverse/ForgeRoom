import 'constants.dart';

/// Single source of truth for the Input screen's style picker — the featured
/// "Popular" set, the full browsable catalogue, and the mood → suggested-styles
/// mapping. Kept separate from the rich Explore catalogue (which couples each
/// style to a photo/icon/description); here we only need the names.
class StyleCatalog {
  StyleCatalog._();

  /// The full selectable set, shown in the "Browse all styles" modal. Names
  /// MIRROR the Explore Styles catalogue (explore_screen.dart `_categories`).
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

  /// TODO(naabel): fill in the mood → suggested style names mapping.
  /// Keys are mood names exactly as they appear in the Explore Moods catalogue
  /// (e.g. 'Moody & Bold', 'Cool & Calm', 'Warm Tones'). Values must be names
  /// from [all]; list the strongest matches first (only the first 6 are shown).
  /// Any mood without an entry here falls back to [popular].
  ///
  /// Example:
  ///   'Moody & Bold': [
  ///     'Industrial', 'Dark Academia', 'Maximalist', 'Art Deco', 'Baroque',
  ///     'Maximalist Boho',
  ///   ],
  static const Map<String, List<String>> moodSuggestions = {};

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
