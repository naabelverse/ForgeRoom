/// Single source of truth for the Input screen's style picker — the featured
/// "Popular" set, the full browsable catalogue, and the mood → suggested-styles
/// mapping. Kept separate from the rich Explore catalogue (which couples each
/// style to a photo/icon/description); here we only need the names.
class StyleCatalog {
  StyleCatalog._();

  /// The full selectable set, shown in the "Browse all styles" modal: exactly
  /// the Explore styles (every [moodSuggestions] value) plus 'Modern', the one
  /// preset with no vibe. The six presets come first so a Default-style pick
  /// is always present, then the rest in Explore's vibe order.
  static const List<String> all = [
    // Presets (also [popular]) — keep first.
    'Minimalist', 'Scandinavian', 'Industrial', 'Tropical', 'Modern', 'Japandi',
    // The rest of the Explore styles, in vibe order.
    'Coastal / Hamptons', 'Farmhouse', 'Rustic', 'Cottagecore',
    'Organic Modern', 'Wabi-Sabi', 'Mediterranean', 'Dark Academia',
    'Art Deco', 'Bohemian (Boho)', 'Mid-Century Modern', 'Maximalist',
    'Quiet Luxury', 'Neoclassical', 'Modern Glam',
  ];

  /// The top five shown when no mood is chosen. Edit freely — values must
  /// exist in [all]. A selected style outside this set is still shown (the
  /// Input screen prepends it), e.g. a Default-style of 'Tropical'.
  static const List<String> popular = [
    'Minimalist', 'Scandinavian', 'Japandi', 'Modern', 'Industrial',
  ];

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
