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

  /// Mood → suggested style names. Keys are mood names exactly as they appear
  /// in the Explore Moods catalogue; values are names from [all], strongest
  /// match first (only the first 6 are shown). Any mood without an entry here
  /// falls back to [popular]. To add a mood, copy its name verbatim from the
  /// catalogues.
  static const Map<String, List<String>> moodSuggestions = {
    // By feeling / atmosphere
    'Warm & Cosy': ['Warm Minimalist', 'Japandi', 'Farmhouse', 'Cottagecore', 'French Country', 'Tuscan'],
    'Cool & Calm': ['Scandinavian', 'Minimalist', 'Japandi', 'Coastal / Hamptons', 'Korean Minimal', 'Japanese Zen'],
    'Natural & Earthy': ['Organic Modern', 'Wabi-Sabi', 'Biophilic', 'Rustic', 'Japandi', 'Mediterranean'],
    'Moody & Bold': ['Industrial', 'Dark Academia', 'Art Deco', 'Maximalist', 'Baroque', 'Moroccan'],
    'Light & Airy': ['Scandinavian', 'Coastal / Hamptons', 'Minimalist', 'Shabby Chic', 'French Country', 'Warm Minimalist'],
    'Bright & Cheerful': ['Tropical / Balinese', 'Bohemian (Boho)', 'Mediterranean', 'Eclectic', 'Southwestern', 'Cottagecore'],
    'Dark & Dramatic': ['Dark Academia', 'Baroque', 'Victorian', 'Industrial', 'Art Deco', 'Maximalist'],
    'Soft & Romantic': ['Shabby Chic', 'French Country', 'Cottagecore', 'Victorian', 'Grandmillennial', 'Art Nouveau'],
    'Fresh & Clean': ['Minimalist', 'Scandinavian', 'Korean Minimal', 'Muji-style', 'Contemporary', 'Coastal / Hamptons'],
    'Cosy & Hygge': ['Scandinavian', 'Warm Minimalist', 'Japandi', 'Farmhouse', 'Cottagecore', 'Lodge / Cabin'],

    // By energy level
    'Energising': ['Tropical / Balinese', 'Bohemian (Boho)', 'Retrofuturism', 'Maximalist', 'Southwestern', 'Mid-Century Modern'],
    'Relaxing': ['Japandi', 'Coastal / Hamptons', 'Scandinavian', 'Wabi-Sabi', 'Korean Minimal', 'Warm Minimalist'],
    'Meditative / Zen': ['Japanese Zen', 'Japandi', 'Wabi-Sabi', 'Minimalist', 'Korean Minimal', 'Muji-style'],
    'Playful & Fun': ['Maximalist', 'Eclectic', 'Bohemian (Boho)', 'Retrofuturism', 'Mid-Century Modern', 'Southwestern'],
    'Sophisticated & Serious': ['Quiet Luxury', 'Old Money Aesthetic', 'Art Deco', 'Neoclassical', 'Luxe Modern', 'Transitional'],

    // By colour tone
    'Neutral & Tonal': ['Warm Minimalist', 'Quiet Luxury', 'Japandi', 'Minimalist', 'Organic Modern', 'Muji-style'],
    'Warm Tones': ['Tuscan', 'Mediterranean', 'French Country', 'Farmhouse', 'Southwestern', 'Moroccan'],
    'Cool Tones': ['Scandinavian', 'Coastal / Hamptons', 'Minimalist', 'Korean Minimal', 'Contemporary', 'Japanese Zen'],
    'Monochromatic': ['Minimalist', 'Modern', 'Quiet Luxury', 'Contemporary', 'Urban Modern', 'High-Tech'],
    'Black & White': ['Modern', 'Minimalist', 'Industrial', 'Contemporary', 'Art Deco', 'Urban Modern'],
    'Earthy & Muted': ['Wabi-Sabi', 'Organic Modern', 'Rustic', 'Mediterranean', 'Biophilic', 'Tuscan'],
    'Pastel & Soft': ['Shabby Chic', 'Cottagecore', 'French Country', 'Grandmillennial', 'Scandinavian', 'Art Nouveau'],
    'Rich & Jewel-toned': ['Art Deco', 'Baroque', 'Hollywood Regency', 'Maximalist', 'Moroccan', 'Victorian'],
    'Bold & Colourful': ['Maximalist', 'Bohemian (Boho)', 'Eclectic', 'Southwestern', 'Moroccan', 'Maximalist Boho'],

    // By lifestyle / personality
    'Minimalist Mind': ['Minimalist', 'Muji-style', 'Japandi', 'Korean Minimal', 'Warm Minimalist', 'Scandinavian'],
    'Nature Lover': ['Biophilic', 'Organic Modern', 'Wabi-Sabi', 'Tropical / Balinese', 'Cottagecore', 'Rustic'],
    'City Dweller': ['Urban Modern', 'Industrial Chic', 'High-Tech', 'Modern', 'Contemporary', 'Luxe Modern'],
    'Free Spirit': ['Bohemian (Boho)', 'Maximalist Boho', 'Eclectic', 'Cottagecore Eclectic', 'Moroccan', 'Tropical / Balinese'],
    'Classic & Timeless': ['Traditional', 'Transitional', 'Neoclassical', 'Grandmillennial', 'Preppy / Ivy League', 'French Country'],
    'Adventurer / Worldly': ['Moroccan', 'Indian / Ethnic', 'Eclectic', 'Bohemian (Boho)', 'Southwestern', 'Mediterranean'],
    'Luxe & Polished': ['Luxe Modern', 'Modern Glam', 'Hollywood Regency', 'Old Money Aesthetic', 'Quiet Luxury', 'Art Deco'],
    'Laid-back & Casual': ['Coastal / Hamptons', 'Farmhouse', 'Bohemian (Boho)', 'Scandinavian', 'Modern Farmhouse', 'Rustic'],
    'Creative & Artistic': ['Eclectic', 'Maximalist', 'Art Nouveau', 'Bohemian (Boho)', 'Maximalist Boho', 'Retrofuturism'],
    'Cosy Homebody': ['Cottagecore', 'Farmhouse', 'Warm Minimalist', 'Japandi', 'Shabby Chic', 'Lodge / Cabin'],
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
