import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/forge_animations.dart';
import '../utils/style_images.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';

/// Curated, team-managed style inspiration feed. Reads like a design magazine:
/// a featured style, a browse-by-style grid, and a browse-by-mood rail.
///
/// [onStartDesign] switches to the design tab, optionally pre-selecting a
/// style / room type, or seeding the room description (used by moods), so
/// "Start a design" lands the user in the flow with their pick already applied.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.onStartDesign,
    this.scrollController,
  });

  final void Function({
    String? style,
    String? roomType,
    String? description,
    String? mood,
  }) onStartDesign;

  /// Scrolls the single outer feed (shared by the Styles and Moods tabs); owned
  /// by HomeScreen so re-tapping the active Explore tab returns to the top.
  final ScrollController? scrollController;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  // Styles tab chips map to a style category via [_categoryFor] ('All' = no
  // narrowing). Moods tab chips map to a mood group via [_moodGroupFor].
  static const _styleFilters = [
    'All', 'Minimalist', 'Modern', 'Luxe', 'Traditional',
    'Rustic', 'Coastal', 'Eclectic', 'Cultural',
  ];
  static const _moodFilters = [
    'All', 'Atmosphere', 'Energy', 'Colour tone', 'Lifestyle',
  ];

  int _tab = 0; // 0 = Styles, 1 = Moods
  int _styleFilter = 0;
  int _moodFilter = 0;

  // Advanced-filter state, shared across tabs and set via the tune-icon sheet.
  _SortOrder _sort = _SortOrder.featured;

  // True when the advanced sheet holds a non-default sort for the active tab —
  // drives the badge on the tune button. On Moods only A–Z actually reorders, so
  // a leftover 'most room ideas' pick from the Styles tab must not light the
  // badge.
  bool get _advancedActive {
    return _tab == 0
        ? _sort != _SortOrder.featured
        : _sort == _SortOrder.alphabetical;
  }

  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Maps a category filter chip to its style-category name. Returns null for
  /// 'All' and 'By mood', which are handled specially. ('Specialty & Modern
  /// Aesthetic' has no dedicated chip; those styles surface under 'All' and via
  /// search.)
  String? _categoryFor(String chip) {
    switch (chip) {
      case 'Minimalist':
        return 'Minimalist & Scandinavian';
      case 'Modern':
        return 'Modern & Contemporary';
      case 'Luxe':
        return 'Glamorous & Luxe';
      case 'Traditional':
        return 'Traditional & Classic';
      case 'Rustic':
        return 'Rustic & Country';
      case 'Coastal':
        return 'Coastal & Tropical';
      case 'Eclectic':
        return 'Eclectic & Bohemian';
      case 'Cultural':
        return 'Cultural & Regional';
      default:
        return null;
    }
  }

  /// Maps a mood filter chip to its full group name. Null for 'All'.
  String? _moodGroupFor(String chip) {
    switch (chip) {
      case 'Atmosphere':
        return 'By feeling / atmosphere';
      case 'Energy':
        return 'By energy level';
      case 'Colour tone':
        return 'By colour tone';
      case 'Lifestyle':
        return 'By lifestyle / personality';
      default:
        return null;
    }
  }

  /// Short label shown above each mood group in the Moods tab.
  String _moodShortLabel(String groupName) {
    switch (groupName) {
      case 'By feeling / atmosphere':
        return 'Atmosphere';
      case 'By energy level':
        return 'Energy';
      case 'By colour tone':
        return 'Colour tone';
      case 'By lifestyle / personality':
        return 'Lifestyle';
      default:
        return groupName;
    }
  }

  // The featured carousel set, shown as swipeable hero cards atop the Styles
  // landing view. Hardcoded and easy to edit: tweak `name`, `description`,
  // `badge` (nullable), and `roomIdeas` freely. Each `name` MUST match a
  // styleImageUrl() key exactly (see style_images.dart) so the card reuses the
  // same catalogue photo as the grid and picker. `icon` is only the
  // load-failure placeholder glyph (set to the style's category icon).
  static const _featuredStyles = <_StyleEntry>[
    _StyleEntry(
      name: 'Japandi',
      description:
          'Where Scandinavian warmth meets Japanese restraint — natural wood, soft neutrals, and uncluttered calm.',
      badge: 'Trending',
      roomIdeas: 14,
      icon: Icons.spa_rounded,
    ),
    _StyleEntry(
      name: 'Mid-Century Modern',
      description:
          'Clean lines, warm woods, and bold retro silhouettes — timeless 1950s confidence, reimagined.',
      badge: 'Popular',
      roomIdeas: 18,
      icon: Icons.architecture_rounded,
    ),
    _StyleEntry(
      name: 'Scandinavian',
      description:
          'Light, airy, and effortless — pale woods, cosy textures, and a calm that never feels cold.',
      badge: null,
      roomIdeas: 16,
      icon: Icons.spa_rounded,
    ),
    _StyleEntry(
      name: 'Bohemian (Boho)',
      description:
          'Layered, lived-in, and full of soul — rich textiles, plants, and globally-gathered treasures.',
      badge: 'Trending',
      roomIdeas: 12,
      icon: Icons.auto_awesome_rounded,
    ),
    _StyleEntry(
      name: 'Coastal / Hamptons',
      description:
          'Breezy and bright — soft blues, natural linen, and that just-back-from-the-beach calm.',
      badge: null,
      roomIdeas: 10,
      icon: Icons.beach_access_rounded,
    ),
    _StyleEntry(
      name: 'Industrial',
      description:
          'Raw and honest — exposed brick, blackened steel, and the beauty of unfinished edges.',
      badge: null,
      roomIdeas: 11,
      icon: Icons.architecture_rounded,
    ),
  ];

  // The full catalogue of 56 styles, grouped by category. Each style carries
  // its category icon for its placeholder tile; tapping "Start a design" seeds
  // the design flow with the style's own name.
  static const _categories = <_StyleCategory>[
    _StyleCategory(
      name: 'Minimalist & Scandinavian',
      styles: [
        _StyleEntry(
          name: 'Minimalist', roomIdeas: 20,
          icon: Icons.spa_rounded,
          description:
              'Pared back to the essentials — clean lines, calm negative space, and a place for everything.',
        ),
        _StyleEntry(
          name: 'Scandinavian', roomIdeas: 18,
          icon: Icons.spa_rounded,
          description:
              'Light woods, soft wool, and bright Nordic simplicity built for long, dark winters.',
        ),
        _StyleEntry(
          name: 'Japandi', roomIdeas: 14,
          icon: Icons.spa_rounded,
          description:
              'Scandinavian warmth meets Japanese restraint — natural wood, soft neutrals, and quiet calm.',
        ),
        _StyleEntry(
          name: 'Warm Minimalist', roomIdeas: 12,
          icon: Icons.spa_rounded,
          description:
              'Minimalism with the chill taken off — warm whites, pale oak, and soft, inviting texture.',
        ),
        _StyleEntry(
          name: 'Wabi-Sabi', roomIdeas: 9,
          icon: Icons.spa_rounded,
          description:
              'Beauty in the imperfect — raw clay, aged wood, and a gentle, lived-in honesty.',
        ),
        _StyleEntry(
          name: 'Organic Modern', roomIdeas: 11,
          icon: Icons.spa_rounded,
          description:
              'Modern shapes softened by nature — curved forms, earthy tones, and natural fibres.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Modern & Contemporary',
      styles: [
        _StyleEntry(
          name: 'Modern', roomIdeas: 22,
          icon: Icons.architecture_rounded,
          description:
              'Crisp and uncluttered — clean geometry, a neutral palette, and statement simplicity.',
        ),
        _StyleEntry(
          name: 'Contemporary', roomIdeas: 17,
          icon: Icons.architecture_rounded,
          description:
              'Of-the-moment and ever-evolving — soft curves, light tones, and easy sophistication.',
        ),
        _StyleEntry(
          name: 'Mid-Century Modern', roomIdeas: 19,
          icon: Icons.architecture_rounded,
          description:
              'Retro-fifties soul — warm walnut, tapered legs, and bold organic shapes.',
        ),
        _StyleEntry(
          name: 'Urban Modern', roomIdeas: 13,
          icon: Icons.architecture_rounded,
          description:
              'City-loft polish — concrete, metal, and warm wood balanced for downtown living.',
        ),
        _StyleEntry(
          name: 'Luxe Modern', roomIdeas: 10,
          icon: Icons.architecture_rounded,
          description:
              'Modern lines turned upscale — rich materials, deep tones, and quiet glamour.',
        ),
        _StyleEntry(
          name: 'High-Tech', roomIdeas: 8,
          icon: Icons.architecture_rounded,
          description:
              'Industrial-futurist edge — exposed structure, steel, glass, and gadget-ready precision.',
        ),
        _StyleEntry(
          name: 'Retrofuturism', roomIdeas: 7,
          icon: Icons.architecture_rounded,
          description:
              'Tomorrow as the past imagined it — bold curves, chrome, and playful space-age colour.',
        ),
        _StyleEntry(
          name: 'Industrial', roomIdeas: 15,
          icon: Icons.architecture_rounded,
          description:
              'Raw and honest — exposed brick, black metal, and salvaged-warehouse character.',
        ),
        _StyleEntry(
          name: 'Industrial Chic', roomIdeas: 11,
          icon: Icons.architecture_rounded,
          description:
              'Industrial grit dressed up — concrete and steel softened with leather and warm light.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Glamorous & Luxe',
      styles: [
        _StyleEntry(
          name: 'Modern Glam', roomIdeas: 12,
          icon: Icons.diamond_rounded,
          description:
              'Hollywood polish for now — velvet, brass, and mirrored sparkle on clean modern bones.',
        ),
        _StyleEntry(
          name: 'Transitional Glam', roomIdeas: 9,
          icon: Icons.diamond_rounded,
          description:
              'Classic and current in balance — soft glamour, neutral tones, and tailored comfort.',
        ),
        _StyleEntry(
          name: 'Art Deco', roomIdeas: 14,
          icon: Icons.diamond_rounded,
          description:
              'Roaring-twenties drama — bold geometry, gold, lacquer, and high-shine luxury.',
        ),
        _StyleEntry(
          name: 'Hollywood Regency', roomIdeas: 8,
          icon: Icons.diamond_rounded,
          description:
              'Old-screen glamour — high-gloss colour, mirrored surfaces, and theatrical flair.',
        ),
        _StyleEntry(
          name: 'Maximalist', roomIdeas: 10,
          icon: Icons.diamond_rounded,
          description:
              'More is more — layered colour, pattern, and collected treasures with no apologies.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Traditional & Classic',
      styles: [
        _StyleEntry(
          name: 'Traditional', roomIdeas: 16,
          icon: Icons.account_balance_rounded,
          description:
              'Timeless and gracious — rich woods, easy symmetry, and heirloom comfort.',
        ),
        _StyleEntry(
          name: 'Transitional', roomIdeas: 13,
          icon: Icons.account_balance_rounded,
          description:
              'Where traditional meets modern — classic forms in a calm, updated palette.',
        ),
        _StyleEntry(
          name: 'Victorian', roomIdeas: 9,
          icon: Icons.account_balance_rounded,
          description:
              'Ornate nineteenth-century romance — deep colours, carved detail, and layered pattern.',
        ),
        _StyleEntry(
          name: 'Art Nouveau', roomIdeas: 7,
          icon: Icons.account_balance_rounded,
          description:
              'Nature in flowing line — botanical curves, stained glass, and sinuous craft.',
        ),
        _StyleEntry(
          name: 'Arts & Crafts', roomIdeas: 8,
          icon: Icons.account_balance_rounded,
          description:
              'Honest handcraft — quarter-sawn oak, warm earth tones, and visible joinery.',
        ),
        _StyleEntry(
          name: 'Baroque', roomIdeas: 6,
          icon: Icons.account_balance_rounded,
          description:
              'Opulent and theatrical — gilded curves, rich fabric, and dramatic grandeur.',
        ),
        _StyleEntry(
          name: 'Neoclassical', roomIdeas: 8,
          icon: Icons.account_balance_rounded,
          description:
              'Restrained antiquity — columns, symmetry, and refined classical proportion.',
        ),
        _StyleEntry(
          name: 'French Country', roomIdeas: 12,
          icon: Icons.account_balance_rounded,
          description:
              'Provençal warmth — soft linens, weathered wood, and sun-washed rustic charm.',
        ),
        _StyleEntry(
          name: 'Grandmillennial', roomIdeas: 7,
          icon: Icons.account_balance_rounded,
          description:
              'Granny-chic revived — chintz, ruffles, and heirloom prints with a fresh wink.',
        ),
        _StyleEntry(
          name: 'Preppy / Ivy League', roomIdeas: 6,
          icon: Icons.account_balance_rounded,
          description:
              'Tailored and collegiate — crisp stripes, navy, brass, and club-room polish.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Rustic & Country',
      styles: [
        _StyleEntry(
          name: 'Rustic', roomIdeas: 13,
          icon: Icons.cabin_rounded,
          description:
              'Rugged and warm — rough timber, stone, and the honest patina of the outdoors.',
        ),
        _StyleEntry(
          name: 'Farmhouse', roomIdeas: 15,
          icon: Icons.cabin_rounded,
          description:
              'Country comfort — shiplap, apron sinks, and easy, gather-round warmth.',
        ),
        _StyleEntry(
          name: 'Modern Farmhouse', roomIdeas: 17,
          icon: Icons.cabin_rounded,
          description:
              'Farmhouse charm, cleaned up — black-and-white contrast with cosy rustic texture.',
        ),
        _StyleEntry(
          name: 'Cottagecore', roomIdeas: 11,
          icon: Icons.cabin_rounded,
          description:
              'Storybook countryside — florals, vintage finds, and soft homespun nostalgia.',
        ),
        _StyleEntry(
          name: 'Shabby Chic', roomIdeas: 8,
          icon: Icons.cabin_rounded,
          description:
              'Faded romance — distressed white wood, pastels, and pretty vintage softness.',
        ),
        _StyleEntry(
          name: 'Tuscan', roomIdeas: 7,
          icon: Icons.cabin_rounded,
          description:
              'Sun-baked Mediterranean — terracotta, plaster walls, and rich olive-grove warmth.',
        ),
        _StyleEntry(
          name: 'Lodge / Cabin', roomIdeas: 9,
          icon: Icons.cabin_rounded,
          description:
              'Mountain retreat — heavy timber, plaid, and a fireside, woodsmoke calm.',
        ),
        _StyleEntry(
          name: 'Southwestern', roomIdeas: 6,
          icon: Icons.cabin_rounded,
          description:
              'Desert spirit — adobe tones, woven textiles, and sun-warmed earthy colour.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Coastal & Tropical',
      styles: [
        _StyleEntry(
          name: 'Coastal / Hamptons', roomIdeas: 12,
          icon: Icons.beach_access_rounded,
          description:
              'Breezy seaside ease — crisp whites, weathered blue, and sun-bleached natural texture.',
        ),
        _StyleEntry(
          name: 'Mediterranean', roomIdeas: 10,
          icon: Icons.beach_access_rounded,
          description:
              'Whitewashed and warm — terracotta, arches, and blue-sea coastal light.',
        ),
        _StyleEntry(
          name: 'Tropical / Balinese', roomIdeas: 11,
          icon: Icons.beach_access_rounded,
          description:
              'Lush island calm — teak, rattan, leafy greens, and resort-cool serenity.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Eclectic & Bohemian',
      styles: [
        _StyleEntry(
          name: 'Bohemian (Boho)', roomIdeas: 14,
          icon: Icons.auto_awesome_rounded,
          description:
              'Free-spirited and layered — global textiles, trailing plants, and warm collected colour.',
        ),
        _StyleEntry(
          name: 'Eclectic', roomIdeas: 10,
          icon: Icons.auto_awesome_rounded,
          description:
              'Curated mix-and-match — eras and styles balanced by one confident eye.',
        ),
        _StyleEntry(
          name: 'Maximalist Boho', roomIdeas: 8,
          icon: Icons.auto_awesome_rounded,
          description:
              'Boho turned up loud — bold pattern, deep colour, and treasures stacked high.',
        ),
        _StyleEntry(
          name: 'Dark Academia', roomIdeas: 9,
          icon: Icons.auto_awesome_rounded,
          description:
              'Scholarly and moody — leather, dark wood, old books, and candle-lit romance.',
        ),
        _StyleEntry(
          name: 'Cottagecore Eclectic', roomIdeas: 7,
          icon: Icons.auto_awesome_rounded,
          description:
              'Whimsical countryside mix — florals, vintage china, and gathered handmade charm.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Cultural & Regional',
      styles: [
        _StyleEntry(
          name: 'Japanese Zen', roomIdeas: 12,
          icon: Icons.public_rounded,
          description:
              'Serene and ordered — tatami calm, shoji light, and nature-honouring simplicity.',
        ),
        _StyleEntry(
          name: 'Moroccan', roomIdeas: 9,
          icon: Icons.public_rounded,
          description:
              'Souk-rich and vibrant — carved wood, mosaic tile, lanterns, and jewel colour.',
        ),
        _StyleEntry(
          name: 'Peranakan / Nyonya', roomIdeas: 7,
          icon: Icons.public_rounded,
          description:
              'Straits-heritage colour — ornate tile, florals, and richly patterned craft.',
        ),
        _StyleEntry(
          name: 'Balinese', roomIdeas: 8,
          icon: Icons.public_rounded,
          description:
              'Tropical temple calm — teak, stone, carved detail, and open-air serenity.',
        ),
        _StyleEntry(
          name: 'Korean Minimal', roomIdeas: 10,
          icon: Icons.public_rounded,
          description:
              'Hanok-quiet restraint — low furniture, warm paper light, and soft minimal calm.',
        ),
        _StyleEntry(
          name: 'Indian / Ethnic', roomIdeas: 8,
          icon: Icons.public_rounded,
          description:
              'Festive and layered — saturated colour, carved wood, and rich handwoven textiles.',
        ),
      ],
    ),
    _StyleCategory(
      name: 'Specialty & Modern Aesthetic',
      styles: [
        _StyleEntry(
          name: 'Muji-style', roomIdeas: 11,
          icon: Icons.star_rounded,
          description:
              'Quiet Japanese function — natural materials, no logos, and calm everyday order.',
        ),
        _StyleEntry(
          name: 'Quiet Luxury', roomIdeas: 9,
          icon: Icons.star_rounded,
          description:
              'Understated wealth — superb materials, perfect tailoring, and zero shouting.',
        ),
        _StyleEntry(
          name: 'Old Money Aesthetic', roomIdeas: 8,
          icon: Icons.star_rounded,
          description:
              'Inherited elegance — antiques, rich wood, and effortless heritage polish.',
        ),
        _StyleEntry(
          name: 'Biophilic', roomIdeas: 10,
          icon: Icons.star_rounded,
          description:
              'Nature brought indoors — abundant plants, daylight, and organic, living texture.',
        ),
      ],
    ),
  ];

  // 34 moods across 4 dimensions, each dimension rendered as its own rail.
  static final _moodGroups = <_MoodGroup>[
    _MoodGroup(
      name: 'By feeling / atmosphere',
      moods: [
        _MoodEntry(
          name: 'Warm & Cosy', subtitle: 'Amber & soft light',
          icon: Icons.local_fire_department_rounded,
          description:
              'Glowing amber light and soft layers that wrap a room in comfort.',
          imageUrl: forgeImageUrl('1522771739844-6a9f6d5f14af'),
        ),
        _MoodEntry(
          name: 'Cool & Calm', subtitle: 'Soft blues',
          icon: Icons.water_drop_rounded,
          description:
              'Soft blues and quiet tones that slow the pulse and settle the mind.',
          imageUrl: forgeImageUrl('1761472871871-7407aceff989'),
        ),
        _MoodEntry(
          name: 'Natural & Earthy', subtitle: 'Wood & green',
          icon: Icons.eco_rounded,
          description:
              'Grounded wood, stone, and green that bring the outdoors to rest indoors.',
          imageUrl: forgeImageUrl('1761591671882-b1c7b84bd0d6'),
        ),
        _MoodEntry(
          name: 'Moody & Bold', subtitle: 'Deep & dramatic',
          icon: Icons.dark_mode_rounded,
          description:
              'Deep, saturated colour and rich contrast for a room with real presence.',
          imageUrl: forgeImageUrl('1648657459277-2655e01810b2'),
        ),
        _MoodEntry(
          name: 'Light & Airy', subtitle: 'Open & breezy',
          icon: Icons.air_rounded,
          description:
              'Pale, open, and breezy — sunlit space that feels effortless to breathe in.',
          imageUrl: forgeImageUrl('1502005229762-cf1b2da7c5d6'),
        ),
        _MoodEntry(
          name: 'Bright & Cheerful', subtitle: 'Sunny & vivid',
          icon: Icons.wb_sunny_rounded,
          description:
              'Sunny colour and happy accents that lift the room the moment you walk in.',
          imageUrl: forgeImageUrl('1659640219304-b5656eee3465'),
        ),
        _MoodEntry(
          name: 'Dark & Dramatic', subtitle: 'Bold shadows',
          icon: Icons.nightlight_rounded,
          description:
              'Inky walls and bold shadow for a cocooning, cinematic mood.',
          imageUrl: forgeImageUrl('1648415198825-7c805bfa043e'),
        ),
        _MoodEntry(
          name: 'Soft & Romantic', subtitle: 'Gentle & dreamy',
          icon: Icons.favorite_rounded,
          description:
              'Gentle blush tones, soft curves, and dreamy, candle-lit tenderness.',
          imageUrl: forgeImageUrl('1774578342072-c69d386df1e0'),
        ),
        _MoodEntry(
          name: 'Fresh & Clean', subtitle: 'Crisp & pure',
          icon: Icons.spa_rounded,
          description:
              'Crisp whites and clear light for a pure, just-tidied calm.',
          imageUrl: forgeImageUrl('1762811003338-aef30274513b'),
        ),
        _MoodEntry(
          name: 'Cosy & Hygge', subtitle: 'Snug & warm',
          icon: Icons.cottage_rounded,
          description:
              'Snug Danish warmth — wool, candles, and slow, contented evenings.',
          imageUrl: forgeImageUrl('1671966550483-bed07f4c93b4'),
        ),
      ],
    ),
    _MoodGroup(
      name: 'By energy level',
      moods: [
        _MoodEntry(
          name: 'Energising', subtitle: 'Vibrant lift',
          icon: Icons.bolt_rounded,
          description:
              'Vibrant colour and lively contrast to spark energy and motion.',
          imageUrl: forgeImageUrl('1618221381711-42ca8ab6e908'),
        ),
        _MoodEntry(
          name: 'Relaxing', subtitle: 'Unwind',
          icon: Icons.self_improvement_rounded,
          description:
              'Soft, low-key comfort built for switching off and unwinding.',
          imageUrl: forgeImageUrl('1540574163026-643ea20ade25'),
        ),
        _MoodEntry(
          name: 'Meditative / Zen', subtitle: 'Still & centred',
          icon: Icons.spa_rounded,
          description:
              'Still, uncluttered, and centred — a space that quiets the noise.',
          imageUrl: forgeImageUrl('1758800601695-6516d7430b1c'),
        ),
        _MoodEntry(
          name: 'Playful & Fun', subtitle: 'Lively & bright',
          icon: Icons.celebration_rounded,
          description:
              'Cheeky colour, bold shapes, and a room that never takes itself too seriously.',
          imageUrl: forgeImageUrl('1775494117665-5e728dd2c818'),
        ),
        _MoodEntry(
          name: 'Sophisticated & Serious', subtitle: 'Refined',
          icon: Icons.diamond_rounded,
          description:
              'Refined and composed — deep tones and tailored restraint with grown-up polish.',
          imageUrl: forgeImageUrl('1765767056681-9583b29007cf'),
        ),
      ],
    ),
    _MoodGroup(
      name: 'By colour tone',
      moods: [
        _MoodEntry(
          name: 'Neutral & Tonal', subtitle: 'Soft neutrals',
          icon: Icons.gradient_rounded,
          description:
              'A quiet wash of soft neutrals layered tone on tone.',
          imageUrl: forgeImageUrl('1776313756948-144f2535744a'),
        ),
        _MoodEntry(
          name: 'Warm Tones', subtitle: 'Terracotta, amber, rust',
          icon: Icons.local_fire_department_rounded,
          description:
              'Terracotta, amber, and rust for a sun-warmed, welcoming glow.',
          imageUrl: forgeImageUrl('1505693314120-0d443867891c'),
        ),
        _MoodEntry(
          name: 'Cool Tones', subtitle: 'Slate, sage, dusty blue',
          icon: Icons.ac_unit_rounded,
          description:
              'Slate, sage, and dusty blue for a calm, collected coolness.',
          imageUrl: forgeImageUrl('1782275455679-8926ea0b88fc'),
        ),
        _MoodEntry(
          name: 'Monochromatic', subtitle: 'Single hue',
          icon: Icons.contrast_rounded,
          description:
              'One hue explored top to bottom — shade, tint, and texture in harmony.',
          imageUrl: forgeImageUrl('1768904228330-62196a0171d6'),
        ),
        _MoodEntry(
          name: 'Black & White', subtitle: 'Timeless contrast',
          icon: Icons.filter_b_and_w_rounded,
          description:
              'Timeless high contrast — graphic, crisp, and endlessly versatile.',
          imageUrl: forgeImageUrl('1669387448840-610c588f003d'),
        ),
        _MoodEntry(
          name: 'Earthy & Muted', subtitle: 'Soft & grounded',
          icon: Icons.terrain_rounded,
          description:
              'Soft, grounded earth tones dialled down for understated calm.',
          imageUrl: forgeImageUrl('1757416654883-c73c67b3382b'),
        ),
        _MoodEntry(
          name: 'Pastel & Soft', subtitle: 'Gentle pastels',
          icon: Icons.palette_rounded,
          description:
              'Gentle pastels and powdery tints for a light, sweet softness.',
          imageUrl: forgeImageUrl('1632999101501-47bd016f7e46'),
        ),
        _MoodEntry(
          name: 'Rich & Jewel-toned', subtitle: 'Deep jewels',
          icon: Icons.diamond_rounded,
          description:
              'Deep emerald, sapphire, and ruby for sumptuous, saturated luxury.',
          imageUrl: forgeImageUrl('1777351395948-700d2f659016'),
        ),
        _MoodEntry(
          name: 'Bold & Colourful', subtitle: 'Vivid colour',
          icon: Icons.color_lens_rounded,
          description:
              'Fearless, vivid colour combinations that celebrate joyful, maximal energy.',
          imageUrl: forgeImageUrl('1749305920572-24f364b6bcbe'),
        ),
      ],
    ),
    _MoodGroup(
      name: 'By lifestyle / personality',
      moods: [
        _MoodEntry(
          name: 'Minimalist Mind', subtitle: 'Less is more',
          icon: Icons.crop_square_rounded,
          description:
              'For the declutterer — clean surfaces, calm space, and only what matters.',
          imageUrl: forgeImageUrl('1759722667581-16853f1ddcd0'),
        ),
        _MoodEntry(
          name: 'Nature Lover', subtitle: 'Bring the outdoors in',
          icon: Icons.forest_rounded,
          description:
              'Plants, daylight, and natural materials for a room that breathes.',
          imageUrl: forgeImageUrl('1488353816557-87cd574cea04'),
        ),
        _MoodEntry(
          name: 'City Dweller', subtitle: 'Urban edge',
          icon: Icons.location_city_rounded,
          description:
              'Compact, smart, and edgy — urban polish for life on the move.',
          imageUrl: forgeImageUrl('1613575831056-0acd5da8f085'),
        ),
        _MoodEntry(
          name: 'Free Spirit', subtitle: 'Boho & free',
          icon: Icons.air_rounded,
          description:
              'Eclectic, well-travelled, and unbound by rules — colour and curios everywhere.',
          imageUrl: forgeImageUrl('1615528650248-8630bcd26814'),
        ),
        _MoodEntry(
          name: 'Classic & Timeless', subtitle: 'Enduring style',
          icon: Icons.account_balance_rounded,
          description:
              'Enduring style that never dates — quality pieces and gentle symmetry.',
          imageUrl: forgeImageUrl('1759774310455-80dba1348cbd'),
        ),
        _MoodEntry(
          name: 'Adventurer / Worldly', subtitle: 'Global finds',
          icon: Icons.public_rounded,
          description:
              'Souvenirs and global finds that tell the story of every journey.',
          imageUrl: forgeImageUrl('1765421618496-eff8dca7f3c6'),
        ),
        _MoodEntry(
          name: 'Luxe & Polished', subtitle: 'Elevated finish',
          icon: Icons.diamond_rounded,
          description:
              'Elevated and impeccably finished — rich materials and flawless detail.',
          imageUrl: forgeImageUrl('1600607687920-4e2a09cf159d'),
        ),
        _MoodEntry(
          name: 'Laid-back & Casual', subtitle: 'Easy & relaxed',
          icon: Icons.weekend_rounded,
          description:
              'Easy, relaxed, and unfussy — comfort first, shoes-off living.',
          imageUrl: forgeImageUrl('1560184897-67f4a3f9a7fa'),
        ),
        _MoodEntry(
          name: 'Creative & Artistic', subtitle: 'Expressive',
          icon: Icons.brush_rounded,
          description:
              'Expressive and personal — art, colour, and the freedom to experiment.',
          imageUrl: forgeImageUrl('1777824492843-7cbe48f4f83f'),
        ),
        _MoodEntry(
          name: 'Cosy Homebody', subtitle: 'Snug retreat',
          icon: Icons.cottage_rounded,
          description:
              'A snug, nest-like retreat made for staying in and staying put.',
          imageUrl: forgeImageUrl('1499916078039-922301b0eb9b'),
        ),
      ],
    ),
  ];

  /// Finds a mood by its exact name across [_moodGroups]; throws if missing so a
  /// mistyped featured-mood name fails loudly instead of silently dropping.
  static _MoodEntry _moodByName(String name) =>
      _moodGroups.expand((g) => g.moods).firstWhere((m) => m.name == name);

  // The featured moods carousel set, shown atop the Moods landing view. Edit
  // freely: the moods (in order) and each one's badge. Each name MUST match a
  // _MoodEntry in _moodGroups exactly; its image / subtitle / description are
  // reused from that entry — only the badge is set here.
  static const _featuredMoodPicks = <(String, String?)>[
    ('Moody & Bold', 'Trending'),
    ('Cosy & Hygge', 'Popular'),
    ('Meditative / Zen', null),
    ('Rich & Jewel-toned', 'Trending'),
    ('Natural & Earthy', null),
    ('Luxe & Polished', null),
  ];

  static final List<_MoodEntry> _featuredMoods = [
    for (final (name, badge) in _featuredMoodPicks) _moodByName(name).withBadge(badge),
  ];

  void _openStyle(_StyleEntry style) {
    Navigator.push(
      context,
      ForgeAnimations.fadeThrough(
        _ExploreDetailScreen(
          title: style.name,
          subtitle: '${style.roomIdeas} room ideas',
          description: style.description,
          icon: style.icon,
          imageUrl: style.imageUrl,
          seedStyle: style.name,
          onStartDesign: widget.onStartDesign,
        ),
      ),
    );
  }

  void _openMood(_MoodEntry mood) {
    Navigator.push(
      context,
      ForgeAnimations.fadeThrough(
        _ExploreDetailScreen(
          title: mood.name,
          subtitle: mood.subtitle,
          description: mood.description,
          icon: mood.icon,
          imageUrl: mood.imageUrl,
          // Moods seed the room description (a vibe), and clear any style so the
          // Preferred-style box stays styles-only; passing '' clears it.
          seedStyle: '',
          seedDescription: '${mood.name} — ${mood.description}',
          seedMood: mood.name,
          onStartDesign: widget.onStartDesign,
        ),
      ),
    );
  }

  /// Opens the advanced-filter sheet for the active tab. Edits are staged in
  /// the sheet; Apply commits them, Reset clears everything (incl. the category
  /// chip) via [_resetAllFilters].
  Future<void> _openAdvancedFilters() async {
    final isStyles = _tab == 0;
    // The Moods sheet has no 'most room ideas' row, so coerce that leftover
    // Styles pick to Featured — otherwise the sheet opens with no row selected.
    final initialSort = (!isStyles && _sort == _SortOrder.mostRoomIdeas)
        ? _SortOrder.featured
        : _sort;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AdvancedFilterSheet(
        isStyles: isStyles,
        sort: initialSort,
        onApply: (sort) {
          setState(() => _sort = sort);
        },
        onReset: _resetAllFilters,
      ),
    );
  }

  /// Returns sort and the active category chip to their defaults for the current
  /// tab. Leaves any search query untouched.
  void _resetAllFilters() {
    setState(() {
      _sort = _SortOrder.featured;
      if (_tab == 0) {
        _styleFilter = 0;
      } else {
        _moodFilter = 0;
      }
    });
  }

  /// Orders a style list in place per the active sort. Featured keeps the
  /// curated declaration order.
  void _sortStyles(List<_StyleEntry> styles) {
    switch (_sort) {
      case _SortOrder.featured:
        break;
      case _SortOrder.mostRoomIdeas:
        styles.sort((a, b) => b.roomIdeas.compareTo(a.roomIdeas));
      case _SortOrder.alphabetical:
        styles.sort((a, b) => a.name.compareTo(b.name));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        const EditorialPageHeader(title: 'Explore'),
        const SizedBox(height: 16),
        _SearchBar(
          controller: _searchController,
          onChanged: (v) => setState(() => _query = v),
          onClear: () => setState(() {
            _searchController.clear();
            _query = '';
          }),
        ),
        const SizedBox(height: 12),
        _TabSwitcher(
          tabs: const ['Styles', 'Moods'],
          selected: _tab,
          onSelect: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 14),
        if (_tab == 0) ..._buildStylesTab() else ..._buildMoodsTab(),
      ],
    );
  }

  // Chip active colour is darker than the tab bar so the two never read alike.
  static const _chipActive = Color(0xFF2D2218);

  List<Widget> _buildStylesTab() {
    final q = _query.trim().toLowerCase();
    final filter = _styleFilters[_styleFilter];
    final catName = _categoryFor(filter);

    final cats = <_StyleCategory>[];
    for (final cat in _categories) {
      if (catName != null && cat.name != catName) continue;
      final matches = cat.styles
          .where((s) => q.isEmpty || s.name.toLowerCase().contains(q))
          .toList();
      _sortStyles(matches);
      if (matches.isNotEmpty) {
        cats.add(_StyleCategory(name: cat.name, styles: matches));
      }
    }
    final total = cats.fold<int>(0, (a, c) => a + c.styles.length);
    final searching = q.isNotEmpty;

    final out = <Widget>[
      _FilterBar(
        filters: _styleFilters,
        selected: _styleFilter,
        activeColor: _chipActive,
        filtersActive: _advancedActive,
        onSelect: (i) => setState(() => _styleFilter = i),
        onAdvanced: _openAdvancedFilters,
      ),
    ];

    if (searching) {
      out
        ..add(const SizedBox(height: 16))
        ..add(_resultCount(total, _query.trim()));
    }

    if (total == 0) {
      out.add(const SizedBox(height: 48));
      // Search misses keep the search message; an empty result with no query
      // means the advanced filters hid everything, so offer a reset.
      out.add(searching
          ? _EmptyState(query: _query.trim(), noun: 'styles')
          : _EmptyState(noun: 'styles', onReset: _resetAllFilters));
      return out;
    }

    // Featured only on the unfiltered, unsearched landing view.
    if (filter == 'All' && !searching) {
      out
        ..add(const SizedBox(height: 22))
        ..add(const _SectionLabel('Featured styles'))
        ..add(const SizedBox(height: 10))
        ..add(_FeaturedCarousel(
          itemCount: _featuredStyles.length,
          itemBuilder: (_, i) => _FeaturedCard(
            entry: _featuredStyles[i],
            onTry: () => widget.onStartDesign(style: _featuredStyles[i].name),
            onTap: () => _openStyle(_featuredStyles[i]),
          ),
        ));
    }

    for (final cat in cats) {
      out
        ..add(const SizedBox(height: 24))
        ..add(_SectionLabel(cat.name))
        ..add(const SizedBox(height: 12))
        ..add(_StyleGrid(styles: cat.styles, onTap: _openStyle));
    }
    return out;
  }

  List<Widget> _buildMoodsTab() {
    final q = _query.trim().toLowerCase();
    final filter = _moodFilters[_moodFilter];
    final groupName = _moodGroupFor(filter);

    final groups = <_MoodGroup>[];
    for (final g in _moodGroups) {
      if (groupName != null && g.name != groupName) continue;
      final matches = g.moods
          .where((m) => q.isEmpty || m.name.toLowerCase().contains(q))
          .toList();
      // Moods carry no room-ideas count, so only A–Z reorders them; Featured
      // and Most-room-ideas both keep the curated order.
      if (_sort == _SortOrder.alphabetical) {
        matches.sort((a, b) => a.name.compareTo(b.name));
      }
      if (matches.isNotEmpty) {
        groups.add(_MoodGroup(name: g.name, moods: matches));
      }
    }
    final total = groups.fold<int>(0, (a, g) => a + g.moods.length);
    final searching = q.isNotEmpty;

    final out = <Widget>[
      _FilterBar(
        filters: _moodFilters,
        selected: _moodFilter,
        activeColor: _chipActive,
        filtersActive: _advancedActive,
        onSelect: (i) => setState(() => _moodFilter = i),
        onAdvanced: _openAdvancedFilters,
      ),
    ];

    if (searching) {
      out
        ..add(const SizedBox(height: 16))
        ..add(_resultCount(total, _query.trim()));
    }

    if (total == 0) {
      out
        ..add(const SizedBox(height: 48))
        ..add(_EmptyState(query: _query.trim(), noun: 'moods'));
      return out;
    }

    // Featured only on the unfiltered, unsearched landing view (mirrors Styles).
    if (filter == 'All' && !searching) {
      out
        ..add(const SizedBox(height: 22))
        ..add(const _SectionLabel('Featured moods'))
        ..add(const SizedBox(height: 10))
        ..add(_FeaturedCarousel(
          itemCount: _featuredMoods.length,
          itemBuilder: (_, i) => _FeaturedMoodCard(
            entry: _featuredMoods[i],
            onTry: () => widget.onStartDesign(
              style: '',
              description:
                  '${_featuredMoods[i].name} — ${_featuredMoods[i].description}',
              mood: _featuredMoods[i].name,
            ),
            onTap: () => _openMood(_featuredMoods[i]),
          ),
        ));
    }

    for (final g in groups) {
      out
        ..add(const SizedBox(height: 20))
        ..add(_GroupLabel(_moodShortLabel(g.name)))
        ..add(const SizedBox(height: 10))
        ..add(_MoodGrid(moods: g.moods, onTap: _openMood));
    }
    return out;
  }

  Widget _resultCount(int total, String query) {
    return Text(
      "$total ${total == 1 ? 'result' : 'results'} for '$query'",
      style: GoogleFonts.inter(
        color: ForgeColors.forgeSlate,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

/// Result ordering offered by the advanced-filter sheet. `mostRoomIdeas` is
/// Styles-only; Moods fall back to curated order for it.
enum _SortOrder { featured, mostRoomIdeas, alphabetical }

class _StyleEntry {
  const _StyleEntry({
    required this.name,
    required this.roomIdeas,
    required this.icon,
    required this.description,
    this.badge,
  });
  final String name;
  final int roomIdeas;
  final IconData icon;
  final String description;

  /// Optional badge label shown top-left on the featured carousel card (e.g.
  /// 'Trending' / 'Popular'). Null hides the pill. Only the featured set sets
  /// this; catalogue/grid entries leave it null.
  final String? badge;

  /// Curated photo for this style: the shared catalogue photo for [name] (empty
  /// when the style has none, which [_ExploreImage] degrades to the [icon]
  /// placeholder).
  String get imageUrl => styleImageUrl(name) ?? '';
}

class _MoodEntry {
  const _MoodEntry({
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.description,
    required this.imageUrl,
    this.badge,
  });
  final String name;
  final String subtitle;
  final IconData icon;
  final String description;

  /// Curated Unsplash photo; rendered via [_ExploreImage] with [icon] as the
  /// offline / load-failure fallback.
  final String imageUrl;

  /// Optional badge label shown top-left on the featured carousel card (e.g.
  /// 'Trending' / 'Popular'). Null hides the pill. Only the featured set sets
  /// this; grid entries leave it null.
  final String? badge;

  /// This mood with its featured [badge] set — lets the featured list reuse an
  /// existing grid entry (image/subtitle/description) and only attach a badge.
  _MoodEntry withBadge(String? badge) => _MoodEntry(
        name: name,
        subtitle: subtitle,
        icon: icon,
        description: description,
        imageUrl: imageUrl,
        badge: badge,
      );
}

class _StyleCategory {
  const _StyleCategory({required this.name, required this.styles});
  final String name;
  final List<_StyleEntry> styles;
}

class _MoodGroup {
  const _MoodGroup({required this.name, required this.moods});
  final String name;
  final List<_MoodEntry> moods;
}

/// Flat tinted placeholder standing in for curated photography. A subtle icon
/// hints at the content until real imagery ships.
class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.icon, this.height, this.radius = 14});
  final IconData icon;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEFE7D6), Color(0xFFE0CFB8)],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 30,
        color: ForgeColors.forgeRust.withValues(alpha: 0.45),
      ),
    );
  }
}

/// Curated photo for a style/mood. Loads from the network (cached) and falls
/// back to [_ImagePlaceholder] while loading or if the URL fails, so an offline
/// device or a dead link degrades to the tinted tile instead of an error box.
class _ExploreImage extends StatelessWidget {
  const _ExploreImage({
    required this.imageUrl,
    required this.icon,
    this.height,
    this.radius = 14,
  });
  final String imageUrl;
  final IconData icon;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback =
        _ImagePlaceholder(icon: icon, height: height, radius: radius);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        placeholder: (_, __) => fallback,
        errorWidget: (_, __, ___) => fallback,
      ),
    );
  }
}

/// Full-width search field. White, 12px radius, hairline border; shows a clear
/// (X) button only while there is text.
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    const border = Color(0xFFE8DDD4);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: GoogleFonts.inter(fontSize: 14, color: ForgeColors.forgeBlack),
          decoration: InputDecoration(
            hintText: 'Search styles or moods...',
            hintStyle:
                GoogleFonts.inter(color: ForgeColors.forgeSlate, fontSize: 14),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: ForgeColors.forgeSlate,
              size: 20,
            ),
            suffixIcon: hasText
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: ForgeColors.forgeSlate,
                      size: 18,
                    ),
                    splashRadius: 18,
                    tooltip: 'Clear search',
                    onPressed: onClear,
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: border, width: 0.5),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: border, width: 0.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeAmber, width: 1.5),
            ),
          ),
        );
      },
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selected,
    required this.onSelect,
    required this.onAdvanced,
    required this.activeColor,
    required this.filtersActive,
  });
  final List<String> filters;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdvanced;
  final Color activeColor;

  /// Whether the advanced sheet holds non-default options — badges the tune
  /// button so the active state is visible at the bar.
  final bool filtersActive;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => _FilterChip(
                label: filters[i],
                active: i == selected,
                activeColor: activeColor,
                onTap: () => onSelect(i),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _FilterIconButton(onTap: onAdvanced, active: filtersActive),
      ],
    );
  }
}

/// A single category/mood pill. Animates its fill on selection, lifts the
/// active pill on a soft shadow, and answers a tap with haptic + press-scale.
class _FilterChip extends StatefulWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    const inactiveText = Color(0xFFA08C7A);
    const border = Color(0xFFE8DDD4);
    final active = widget.active;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        if (!active) HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? widget.activeColor : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? widget.activeColor : border,
              width: 0.5,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: widget.activeColor.withValues(alpha: 0.26),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            widget.label,
            style: GoogleFonts.inter(
              color: active ? Colors.white : inactiveText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// White pill switcher. The active segment is a terracotta thumb that *slides*
/// between tabs on an interruptible curve, lifts on a soft brand-tinted shadow,
/// and answers a tap with haptic + press-scale feedback — so switching feels
/// physical rather than a flat colour swap. Outer radius (12) minus the 3px
/// track padding gives the thumb's concentric 9px radius.
class _TabSwitcher extends StatefulWidget {
  const _TabSwitcher({
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<_TabSwitcher> createState() => _TabSwitcherState();
}

class _TabSwitcherState extends State<_TabSwitcher> {
  int? _pressed;

  @override
  Widget build(BuildContext context) {
    const active = Color(0xFFC17A5A);
    const inactiveText = Color(0xFFA08C7A);
    const border = Color(0xFFE8DDD4);
    final n = widget.tabs.length;
    // Selected index → fractional alignment (-1 = far left, 1 = far right) so a
    // single thumb can slide to any tab's slot.
    final indicatorX = n <= 1 ? 0.0 : -1.0 + 2.0 * widget.selected / (n - 1);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 0.5),
      ),
      // 38 + 2×3 padding ≈ a 44px hit target for the whole control.
      child: SizedBox(
        height: 38,
        child: Stack(
          children: [
            // Sliding terracotta thumb, painted beneath the labels.
            AnimatedAlign(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment(indicatorX, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: active,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [
                      BoxShadow(
                        color: active.withValues(alpha: 0.32),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < n; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _pressed = i),
                      onTapUp: (_) => setState(() => _pressed = null),
                      onTapCancel: () => setState(() => _pressed = null),
                      onTap: () {
                        if (i != widget.selected) {
                          HapticFeedback.selectionClick();
                        }
                        widget.onSelect(i);
                      },
                      child: AnimatedScale(
                        scale: _pressed == i ? 0.94 : 1.0,
                        duration: const Duration(milliseconds: 130),
                        curve: Curves.easeOut,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            style: GoogleFonts.inter(
                              color: i == widget.selected
                                  ? Colors.white
                                  : inactiveText,
                              fontSize: 13,
                              fontWeight: i == widget.selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                            child: Text(widget.tabs[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small muted label above each mood group in the Moods tab.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: ForgeColors.forgeSlate,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
      ),
    );
  }
}

/// Square button on the far right of the filter bar that opens the advanced
/// sheet. Fills and shows a badge dot while any advanced filter is active, and
/// answers a tap with haptic + press-scale.
class _FilterIconButton extends StatefulWidget {
  const _FilterIconButton({required this.onTap, required this.active});
  final VoidCallback onTap;
  final bool active;

  @override
  State<_FilterIconButton> createState() => _FilterIconButtonState();
}

class _FilterIconButtonState extends State<_FilterIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC17A5A);
    final active = widget.active;
    return Semantics(
      label: active ? 'Advanced filters, active' : 'Advanced filters',
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: active ? accent.withValues(alpha: 0.12) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? accent : ForgeColors.forgeBorder,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.tune_rounded,
                  color: active ? accent : ForgeColors.forgeBlack,
                  size: 18,
                ),
              ),
              if (active)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ForgeColors.forgeSurface,
                        width: 2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown when a search or an active filter yields nothing. With [onReset] set
/// it reads as a filter miss and offers a one-tap way back to the full list;
/// otherwise it reports the failed search [query].
class _EmptyState extends StatelessWidget {
  const _EmptyState({this.query, required this.noun, this.onReset});
  final String? query;
  final String noun;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final isSearch = query != null && query!.isNotEmpty;
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
          ),
          alignment: Alignment.center,
          child: Icon(
            isSearch ? Icons.search_off_rounded : Icons.filter_alt_off_rounded,
            color: ForgeColors.forgeRust,
            size: 28,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          isSearch ? 'No results found' : 'Nothing matches',
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isSearch
              ? "No $noun found for '$query'"
              : 'No $noun match your filters',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        if (onReset != null) ...[
          const SizedBox(height: 18),
          _ResetButton(onTap: onReset!),
        ],
      ],
    );
  }
}

/// Terracotta-outline pill used to clear active filters from the empty state.
class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC17A5A);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: accent),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.refresh_rounded, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(
                'Reset filters',
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.inter(
        color: ForgeColors.forgeSlate,
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }
}

/// Swipeable rail of featured hero cards. Wraps a [PageView] so cards snap one
/// per swipe with a sliver of the next card peeking (the [viewportFraction]),
/// and tracks the page for the [_CarouselDots] indicator below. [PageView]
/// builds pages lazily and pre-warms the neighbour (`allowImplicitScrolling`),
/// so each card's [CachedNetworkImage] only loads as it comes into view.
/// Content-agnostic swipeable hero rail shared by Featured Styles and Featured
/// Moods. Owns the [PageController] (with a peek of the next card), snap paging,
/// page state, and the [_CarouselDots] indicator; callers supply the per-page
/// card via [itemBuilder]. [PageView] builds pages lazily and pre-warms the
/// neighbour, so each card's image only loads as it comes into view.
class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({
    required this.itemCount,
    required this.itemBuilder,
  });
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  // Fixed so the horizontal pager is bounded inside the vertical feed list; sized
  // to fit the 160px image + content with the description capped at 3 lines.
  static const _cardHeight = 352.0;

  final _controller = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: _cardHeight,
          child: PageView.builder(
            controller: _controller,
            allowImplicitScrolling: true,
            onPageChanged: (i) => setState(() => _page = i),
            itemCount: widget.itemCount,
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: widget.itemBuilder(context, i),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _CarouselDots(count: widget.itemCount, active: _page),
      ],
    );
  }
}

/// Page-indicator dots beneath [_FeaturedCarousel]. The active page is a wider
/// rust pill; the rest are small muted circles. Purely decorative.
class _CarouselDots extends StatelessWidget {
  const _CarouselDots({required this.count, required this.active});
  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == active ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == active
                  ? ForgeColors.forgeRust
                  : ForgeColors.forgeSlate.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.entry,
    required this.onTry,
    required this.onTap,
  });
  final _StyleEntry entry;
  final VoidCallback onTry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  _ExploreImage(
                    imageUrl: entry.imageUrl,
                    icon: entry.icon,
                    height: 160,
                    radius: 20,
                  ),
                  if (entry.badge != null)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: ForgeColors.forgeRust,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _featuredBadgeIcon(entry.badge!),
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              entry.badge!,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              // Expanded fills the card to the carousel's fixed height so every
              // card is the same size; the Flexible description and the flexing
              // room-ideas text keep any copy / narrow card from overflowing.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.playfairDisplay(
                          color: ForgeColors.forgeBlack,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          entry.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeSlate,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(
                            Icons.dashboard_outlined,
                            size: 15,
                            color: ForgeColors.forgeSlate,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${entry.roomIdeas} room ideas',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.fraunces(
                                color: ForgeColors.forgeSlate,
                                fontSize: 12.5,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _TryButton(onTap: onTry),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Featured mood hero card — the same design as [_FeaturedCard], but it shows
/// the mood's icon + subtitle where a style card shows "N room ideas", and its
/// CTA reads "Try this mood". Reuses the mood's existing curated image.
class _FeaturedMoodCard extends StatelessWidget {
  const _FeaturedMoodCard({
    required this.entry,
    required this.onTry,
    required this.onTap,
  });
  final _MoodEntry entry;
  final VoidCallback onTry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  _ExploreImage(
                    imageUrl: entry.imageUrl,
                    icon: entry.icon,
                    height: 160,
                    radius: 20,
                  ),
                  if (entry.badge != null)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: ForgeColors.forgeRust,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _featuredBadgeIcon(entry.badge!),
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              entry.badge!,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              // Expanded fills the card to the carousel's fixed height; the
              // Flexible description and flexing subtitle keep any copy / narrow
              // card from overflowing.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.playfairDisplay(
                          color: ForgeColors.forgeBlack,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          entry.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeSlate,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(
                            entry.icon,
                            size: 15,
                            color: ForgeColors.forgeSlate,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              entry.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.fraunces(
                                color: ForgeColors.forgeSlate,
                                fontSize: 12.5,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _TryButton(onTap: onTry, label: 'Try this mood'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Glyph for a featured badge label so each pill keeps an icon like the
/// original card. Shared by the style and mood featured cards.
IconData _featuredBadgeIcon(String badge) {
  switch (badge) {
    case 'Popular':
      return Icons.local_fire_department_rounded;
    case 'Trending':
      return Icons.trending_up_rounded;
    default:
      return Icons.auto_awesome_rounded;
  }
}

class _TryButton extends StatelessWidget {
  const _TryButton({required this.onTap, this.label = 'Try this style'});
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ForgeColors.forgeBlack,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeCream,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_forward_rounded,
                color: ForgeColors.forgeCream,
                size: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StyleGrid extends StatelessWidget {
  const _StyleGrid({required this.styles, required this.onTap});
  final List<_StyleEntry> styles;
  final ValueChanged<_StyleEntry> onTap;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: styles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 180,
      ),
      itemBuilder: (_, i) => _StyleCard(entry: styles[i], onTap: () => onTap(styles[i])),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.entry, required this.onTap});
  final _StyleEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ExploreImage(
                imageUrl: entry.imageUrl, icon: entry.icon, height: 90,
                radius: 12,
              ),
              const SizedBox(height: 10),
              Text(
                entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeBlack,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${entry.roomIdeas} room ideas',
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeSlate,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodGrid extends StatelessWidget {
  const _MoodGrid({required this.moods, required this.onTap});
  final List<_MoodEntry> moods;
  final ValueChanged<_MoodEntry> onTap;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: moods.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 164,
      ),
      itemBuilder: (_, i) =>
          _MoodCard(entry: moods[i], onTap: () => onTap(moods[i])),
    );
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({required this.entry, required this.onTap});
  final _MoodEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ExploreImage(
                imageUrl: entry.imageUrl, icon: entry.icon, height: 76,
                radius: 12,
              ),
              const SizedBox(height: 8),
              Text(
                entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeBlack,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeSlate,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet opened by the tune button. Stages sort + availability locally
/// so the feed only changes on Apply; Reset clears everything (incl. the active
/// category chip) through the parent. `mostRoomIdeas` and the availability
/// toggle are hidden on the Moods tab, which has no room-ideas data.
class _AdvancedFilterSheet extends StatefulWidget {
  const _AdvancedFilterSheet({
    required this.isStyles,
    required this.sort,
    required this.onApply,
    required this.onReset,
  });

  final bool isStyles;
  final _SortOrder sort;
  final void Function(_SortOrder sort) onApply;
  final VoidCallback onReset;

  @override
  State<_AdvancedFilterSheet> createState() => _AdvancedFilterSheetState();
}

class _AdvancedFilterSheetState extends State<_AdvancedFilterSheet> {
  static const _accent = Color(0xFFC17A5A);

  late _SortOrder _sort = widget.sort;

  String _sortLabel(_SortOrder s) {
    switch (s) {
      case _SortOrder.featured:
        return 'Featured';
      case _SortOrder.mostRoomIdeas:
        return 'Most room ideas';
      case _SortOrder.alphabetical:
        return 'A–Z';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorts = widget.isStyles
        ? const [
            _SortOrder.featured,
            _SortOrder.mostRoomIdeas,
            _SortOrder.alphabetical,
          ]
        : const [_SortOrder.featured, _SortOrder.alphabetical];

    return Container(
      decoration: const BoxDecoration(
        color: ForgeColors.forgeSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        20 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: ForgeColors.forgeBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Refine',
            style: GoogleFonts.playfairDisplay(
              color: ForgeColors.forgeBlack,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          const _SheetLabel('SORT BY'),
          const SizedBox(height: 10),
          for (final s in sorts) _sortRow(s),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _SheetButton(
                  label: 'Reset',
                  filled: false,
                  onTap: () {
                    widget.onReset();
                    Navigator.of(context).pop();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SheetButton(
                  label: 'Apply',
                  filled: true,
                  onTap: () {
                    widget.onApply(_sort);
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sortRow(_SortOrder s) {
    final selected = _sort == s;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _sort = s);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.10) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _accent : ForgeColors.forgeBorder,
            width: selected ? 1.2 : 0.5,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _sortLabel(s),
                style: GoogleFonts.inter(
                  color:
                      selected ? ForgeColors.forgeBlack : ForgeColors.forgeSlate,
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? _accent : ForgeColors.forgeBorder,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

}

/// Small uppercase section label inside the advanced-filter sheet.
class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: ForgeColors.forgeSlate,
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }
}

/// Reset (ghost) / Apply (filled) action button for the sheet footer.
class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC17A5A);
    return Material(
      color: filled ? accent : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: filled ? null : Border.all(color: accent),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: filled ? Colors.white : accent,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Lightweight stub detail screen for a style or mood. Real curated galleries
/// land here later; for now it confirms the pick and offers a jump into the
/// design flow.
class _ExploreDetailScreen extends StatelessWidget {
  const _ExploreDetailScreen({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.imageUrl,
    required this.seedStyle,
    this.seedDescription,
    this.seedMood,
    required this.onStartDesign,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final String imageUrl;
  final String? seedStyle;
  // Pre-fills the "Describe your room" field on Start a design. Used by moods,
  // which seed the description (a vibe) rather than the style picker.
  final String? seedDescription;
  // Pre-selects the Explore mood so the style picker can suggest styles for it.
  final String? seedMood;
  final void Function({
    String? style,
    String? roomType,
    String? description,
    String? mood,
  }) onStartDesign;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _ExploreImage(
              imageUrl: imageUrl, icon: icon, height: 200, radius: 20),
            const SizedBox(height: 18),
            Text(
              title,
              style: GoogleFonts.playfairDisplay(
                color: ForgeColors.forgeBlack,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.fraunces(
                color: ForgeColors.forgeSlate,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              description,
              style: GoogleFonts.inter(
                color: ForgeColors.forgeBlack,
                fontSize: 14.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onStartDesign(
                    style: seedStyle,
                    description: seedDescription,
                    mood: seedMood,
                  );
                },
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Start a design'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
