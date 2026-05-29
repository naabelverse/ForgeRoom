import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';

/// Curated, team-managed style inspiration feed. Reads like a design magazine:
/// a featured style, a browse-by-style grid, and a browse-by-mood rail.
///
/// [onStartDesign] switches to the design tab, optionally pre-selecting a
/// canonical style / room type so "Try this style" lands the user in the flow
/// with their pick already chosen.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.onStartDesign,
    this.scrollController,
  });

  final void Function({String? style, String? roomType}) onStartDesign;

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

  static const _featured = _StyleEntry(
    name: 'Japandi',
    description:
        'Where Scandinavian warmth meets Japanese restraint — natural wood, soft neutrals, and uncluttered calm.',
    roomIdeas: 14,
    canonicalStyle: 'Japandi',
    icon: Icons.spa_rounded,
  );

  // The full catalogue of 56 styles, grouped by category. `canonicalStyle`
  // maps to a real design-flow style where one exists, so the detail CTA can
  // pre-select it; otherwise the flow opens unset. Each style carries its
  // category icon for its placeholder tile.
  static const _categories = <_StyleCategory>[
    _StyleCategory(
      name: 'Minimalist & Scandinavian',
      styles: [
        _StyleEntry(name: 'Minimalist', roomIdeas: 20, canonicalStyle: 'Minimalist', icon: Icons.spa_rounded),
        _StyleEntry(name: 'Scandinavian', roomIdeas: 18, canonicalStyle: 'Scandinavian', icon: Icons.spa_rounded),
        _StyleEntry(name: 'Japandi', roomIdeas: 14, canonicalStyle: 'Japandi', icon: Icons.spa_rounded),
        _StyleEntry(name: 'Warm Minimalist', roomIdeas: 12, canonicalStyle: 'Minimalist', icon: Icons.spa_rounded),
        _StyleEntry(name: 'Wabi-Sabi', roomIdeas: 9, canonicalStyle: null, icon: Icons.spa_rounded),
        _StyleEntry(name: 'Organic Modern', roomIdeas: 11, canonicalStyle: null, icon: Icons.spa_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Modern & Contemporary',
      styles: [
        _StyleEntry(name: 'Modern', roomIdeas: 22, canonicalStyle: 'Modern', icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Contemporary', roomIdeas: 17, canonicalStyle: 'Modern', icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Mid-Century Modern', roomIdeas: 19, canonicalStyle: 'Modern', icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Urban Modern', roomIdeas: 13, canonicalStyle: 'Modern', icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Luxe Modern', roomIdeas: 10, canonicalStyle: 'Modern', icon: Icons.architecture_rounded),
        _StyleEntry(name: 'High-Tech', roomIdeas: 8, canonicalStyle: null, icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Retrofuturism', roomIdeas: 7, canonicalStyle: null, icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Industrial', roomIdeas: 15, canonicalStyle: 'Industrial', icon: Icons.architecture_rounded),
        _StyleEntry(name: 'Industrial Chic', roomIdeas: 11, canonicalStyle: 'Industrial', icon: Icons.architecture_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Glamorous & Luxe',
      styles: [
        _StyleEntry(name: 'Modern Glam', roomIdeas: 12, canonicalStyle: null, icon: Icons.diamond_rounded),
        _StyleEntry(name: 'Transitional Glam', roomIdeas: 9, canonicalStyle: null, icon: Icons.diamond_rounded),
        _StyleEntry(name: 'Art Deco', roomIdeas: 14, canonicalStyle: null, icon: Icons.diamond_rounded),
        _StyleEntry(name: 'Hollywood Regency', roomIdeas: 8, canonicalStyle: null, icon: Icons.diamond_rounded),
        _StyleEntry(name: 'Maximalist', roomIdeas: 10, canonicalStyle: null, icon: Icons.diamond_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Traditional & Classic',
      styles: [
        _StyleEntry(name: 'Traditional', roomIdeas: 16, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Transitional', roomIdeas: 13, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Victorian', roomIdeas: 9, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Art Nouveau', roomIdeas: 7, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Arts & Crafts', roomIdeas: 8, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Baroque', roomIdeas: 6, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Neoclassical', roomIdeas: 8, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'French Country', roomIdeas: 12, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Grandmillennial', roomIdeas: 7, canonicalStyle: null, icon: Icons.account_balance_rounded),
        _StyleEntry(name: 'Preppy / Ivy League', roomIdeas: 6, canonicalStyle: null, icon: Icons.account_balance_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Rustic & Country',
      styles: [
        _StyleEntry(name: 'Rustic', roomIdeas: 13, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Farmhouse', roomIdeas: 15, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Modern Farmhouse', roomIdeas: 17, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Cottagecore', roomIdeas: 11, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Shabby Chic', roomIdeas: 8, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Tuscan', roomIdeas: 7, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Lodge / Cabin', roomIdeas: 9, canonicalStyle: null, icon: Icons.cabin_rounded),
        _StyleEntry(name: 'Southwestern', roomIdeas: 6, canonicalStyle: null, icon: Icons.cabin_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Coastal & Tropical',
      styles: [
        _StyleEntry(name: 'Coastal / Hamptons', roomIdeas: 12, canonicalStyle: null, icon: Icons.beach_access_rounded),
        _StyleEntry(name: 'Mediterranean', roomIdeas: 10, canonicalStyle: null, icon: Icons.beach_access_rounded),
        _StyleEntry(name: 'Tropical / Balinese', roomIdeas: 11, canonicalStyle: 'Tropical', icon: Icons.beach_access_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Eclectic & Bohemian',
      styles: [
        _StyleEntry(name: 'Bohemian (Boho)', roomIdeas: 14, canonicalStyle: null, icon: Icons.auto_awesome_rounded),
        _StyleEntry(name: 'Eclectic', roomIdeas: 10, canonicalStyle: null, icon: Icons.auto_awesome_rounded),
        _StyleEntry(name: 'Maximalist Boho', roomIdeas: 8, canonicalStyle: null, icon: Icons.auto_awesome_rounded),
        _StyleEntry(name: 'Dark Academia', roomIdeas: 9, canonicalStyle: null, icon: Icons.auto_awesome_rounded),
        _StyleEntry(name: 'Cottagecore Eclectic', roomIdeas: 7, canonicalStyle: null, icon: Icons.auto_awesome_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Cultural & Regional',
      styles: [
        _StyleEntry(name: 'Japanese Zen', roomIdeas: 12, canonicalStyle: 'Japandi', icon: Icons.public_rounded),
        _StyleEntry(name: 'Moroccan', roomIdeas: 9, canonicalStyle: null, icon: Icons.public_rounded),
        _StyleEntry(name: 'Peranakan / Nyonya', roomIdeas: 7, canonicalStyle: null, icon: Icons.public_rounded),
        _StyleEntry(name: 'Balinese', roomIdeas: 8, canonicalStyle: 'Tropical', icon: Icons.public_rounded),
        _StyleEntry(name: 'Korean Minimal', roomIdeas: 10, canonicalStyle: 'Minimalist', icon: Icons.public_rounded),
        _StyleEntry(name: 'Indian / Ethnic', roomIdeas: 8, canonicalStyle: null, icon: Icons.public_rounded),
      ],
    ),
    _StyleCategory(
      name: 'Specialty & Modern Aesthetic',
      styles: [
        _StyleEntry(name: 'Muji-style', roomIdeas: 11, canonicalStyle: 'Minimalist', icon: Icons.star_rounded),
        _StyleEntry(name: 'Quiet Luxury', roomIdeas: 9, canonicalStyle: null, icon: Icons.star_rounded),
        _StyleEntry(name: 'Old Money Aesthetic', roomIdeas: 8, canonicalStyle: null, icon: Icons.star_rounded),
        _StyleEntry(name: 'Biophilic', roomIdeas: 10, canonicalStyle: null, icon: Icons.star_rounded),
      ],
    ),
  ];

  // 34 moods across 4 dimensions, each dimension rendered as its own rail.
  static const _moodGroups = <_MoodGroup>[
    _MoodGroup(
      name: 'By feeling / atmosphere',
      moods: [
        _MoodEntry(name: 'Warm & Cosy', subtitle: 'Amber & soft light', icon: Icons.local_fire_department_rounded),
        _MoodEntry(name: 'Cool & Calm', subtitle: 'Soft blues', icon: Icons.water_drop_rounded),
        _MoodEntry(name: 'Natural & Earthy', subtitle: 'Wood & green', icon: Icons.eco_rounded),
        _MoodEntry(name: 'Moody & Bold', subtitle: 'Deep & dramatic', icon: Icons.dark_mode_rounded),
        _MoodEntry(name: 'Light & Airy', subtitle: 'Open & breezy', icon: Icons.air_rounded),
        _MoodEntry(name: 'Bright & Cheerful', subtitle: 'Sunny & vivid', icon: Icons.wb_sunny_rounded),
        _MoodEntry(name: 'Dark & Dramatic', subtitle: 'Bold shadows', icon: Icons.nightlight_rounded),
        _MoodEntry(name: 'Soft & Romantic', subtitle: 'Gentle & dreamy', icon: Icons.favorite_rounded),
        _MoodEntry(name: 'Fresh & Clean', subtitle: 'Crisp & pure', icon: Icons.spa_rounded),
        _MoodEntry(name: 'Cosy & Hygge', subtitle: 'Snug & warm', icon: Icons.cottage_rounded),
      ],
    ),
    _MoodGroup(
      name: 'By energy level',
      moods: [
        _MoodEntry(name: 'Energising', subtitle: 'Vibrant lift', icon: Icons.bolt_rounded),
        _MoodEntry(name: 'Relaxing', subtitle: 'Unwind', icon: Icons.self_improvement_rounded),
        _MoodEntry(name: 'Meditative / Zen', subtitle: 'Still & centred', icon: Icons.spa_rounded),
        _MoodEntry(name: 'Playful & Fun', subtitle: 'Lively & bright', icon: Icons.celebration_rounded),
        _MoodEntry(name: 'Sophisticated & Serious', subtitle: 'Refined', icon: Icons.diamond_rounded),
      ],
    ),
    _MoodGroup(
      name: 'By colour tone',
      moods: [
        _MoodEntry(name: 'Neutral & Tonal', subtitle: 'Soft neutrals', icon: Icons.gradient_rounded),
        _MoodEntry(name: 'Warm Tones', subtitle: 'Terracotta, amber, rust', icon: Icons.local_fire_department_rounded),
        _MoodEntry(name: 'Cool Tones', subtitle: 'Slate, sage, dusty blue', icon: Icons.ac_unit_rounded),
        _MoodEntry(name: 'Monochromatic', subtitle: 'Single hue', icon: Icons.contrast_rounded),
        _MoodEntry(name: 'Black & White', subtitle: 'Timeless contrast', icon: Icons.filter_b_and_w_rounded),
        _MoodEntry(name: 'Earthy & Muted', subtitle: 'Soft & grounded', icon: Icons.terrain_rounded),
        _MoodEntry(name: 'Pastel & Soft', subtitle: 'Gentle pastels', icon: Icons.palette_rounded),
        _MoodEntry(name: 'Rich & Jewel-toned', subtitle: 'Deep jewels', icon: Icons.diamond_rounded),
        _MoodEntry(name: 'Bold & Colourful', subtitle: 'Vivid colour', icon: Icons.color_lens_rounded),
      ],
    ),
    _MoodGroup(
      name: 'By lifestyle / personality',
      moods: [
        _MoodEntry(name: 'Minimalist Mind', subtitle: 'Less is more', icon: Icons.crop_square_rounded),
        _MoodEntry(name: 'Nature Lover', subtitle: 'Bring the outdoors in', icon: Icons.forest_rounded),
        _MoodEntry(name: 'City Dweller', subtitle: 'Urban edge', icon: Icons.location_city_rounded),
        _MoodEntry(name: 'Free Spirit', subtitle: 'Boho & free', icon: Icons.air_rounded),
        _MoodEntry(name: 'Classic & Timeless', subtitle: 'Enduring style', icon: Icons.account_balance_rounded),
        _MoodEntry(name: 'Adventurer / Worldly', subtitle: 'Global finds', icon: Icons.public_rounded),
        _MoodEntry(name: 'Luxe & Polished', subtitle: 'Elevated finish', icon: Icons.diamond_rounded),
        _MoodEntry(name: 'Laid-back & Casual', subtitle: 'Easy & relaxed', icon: Icons.weekend_rounded),
        _MoodEntry(name: 'Creative & Artistic', subtitle: 'Expressive', icon: Icons.brush_rounded),
        _MoodEntry(name: 'Cosy Homebody', subtitle: 'Snug retreat', icon: Icons.cottage_rounded),
      ],
    ),
  ];

  void _openStyle(_StyleEntry style) {
    Navigator.push(
      context,
      ForgeAnimations.fadeThrough(
        _ExploreDetailScreen(
          title: style.name,
          subtitle: '${style.roomIdeas} room ideas',
          description: style.description ??
              '${style.name} spaces curated by the ForgeRoom team — a starting point for your own room.',
          icon: style.icon,
          canonicalStyle: style.canonicalStyle,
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
          description:
              '${mood.name} rooms — a curated mood board to set the tone before you design.',
          icon: mood.icon,
          canonicalStyle: null,
          onStartDesign: widget.onStartDesign,
        ),
      ),
    );
  }

  void _comingSoon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ForgeColors.forgeBlack,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          '$label — coming soon',
          style: GoogleFonts.inter(color: ForgeColors.forgeCream, fontSize: 13),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        const EditorialPageHeader(eyebrow: 'Inspiration', title: 'Explore'),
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
        onSelect: (i) => setState(() => _styleFilter = i),
        onAdvanced: () => _comingSoon('Advanced filters'),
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
        ..add(_EmptyState(query: _query.trim(), noun: 'styles'));
      return out;
    }

    // Featured only on the unfiltered, unsearched landing view.
    if (filter == 'All' && !searching) {
      out
        ..add(const SizedBox(height: 22))
        ..add(const _SectionLabel('Featured style'))
        ..add(const SizedBox(height: 10))
        ..add(_FeaturedCard(
          entry: _featured,
          onTry: () => widget.onStartDesign(style: _featured.canonicalStyle),
          onTap: () => _openStyle(_featured),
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
        onSelect: (i) => setState(() => _moodFilter = i),
        onAdvanced: () => _comingSoon('Advanced filters'),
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

class _StyleEntry {
  const _StyleEntry({
    required this.name,
    required this.roomIdeas,
    required this.canonicalStyle,
    required this.icon,
    this.description,
  });
  final String name;
  final int roomIdeas;
  final String? canonicalStyle;
  final IconData icon;
  final String? description;
}

class _MoodEntry {
  const _MoodEntry({
    required this.name,
    required this.subtitle,
    required this.icon,
  });
  final String name;
  final String subtitle;
  final IconData icon;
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
  });
  final List<String> filters;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdvanced;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    const inactiveText = Color(0xFFA08C7A);
    const border = Color(0xFFE8DDD4);
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final active = i == selected;
                return GestureDetector(
                  onTap: () => onSelect(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? activeColor : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active ? activeColor : border,
                        width: 0.5,
                      ),
                    ),
                    child: Text(
                      filters[i],
                      style: GoogleFonts.inter(
                        color: active ? Colors.white : inactiveText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        _FilterIconButton(onTap: onAdvanced),
      ],
    );
  }
}

/// White pill switcher with two segments. Active segment fills terracotta.
class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const active = Color(0xFFC17A5A);
    const inactiveText = Color(0xFFA08C7A);
    const border = Color(0xFFE8DDD4);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 0.5),
      ),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? active : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    tabs[i],
                    style: GoogleFonts.inter(
                      color: i == selected ? Colors.white : inactiveText,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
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

/// Non-scrolling square button on the far right of the filter bar — a
/// placeholder entry point for future advanced filters.
class _FilterIconButton extends StatelessWidget {
  const _FilterIconButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Advanced filters',
      button: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ForgeColors.forgeBorder),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.tune_rounded,
              color: ForgeColors.forgeBlack,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when a search yields nothing.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.query, required this.noun});
  final String query;
  final String noun;

  @override
  Widget build(BuildContext context) {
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
          child: const Icon(
            Icons.search_off_rounded,
            color: ForgeColors.forgeRust,
            size: 28,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'No results found',
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "No $noun found for '$query'",
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ],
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
                  const _ImagePlaceholder(
                    icon: Icons.spa_rounded,
                    height: 160,
                    radius: 20,
                  ),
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
                          const Icon(
                            Icons.trending_up_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Trending',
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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: GoogleFonts.playfairDisplay(
                        color: ForgeColors.forgeBlack,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      entry.description ?? '',
                      style: GoogleFonts.inter(
                        color: ForgeColors.forgeSlate,
                        fontSize: 13,
                        height: 1.4,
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
                        Text(
                          '${entry.roomIdeas} room ideas',
                          style: GoogleFonts.fraunces(
                            color: ForgeColors.forgeSlate,
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const Spacer(),
                        _TryButton(onTap: onTry),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TryButton extends StatelessWidget {
  const _TryButton({required this.onTap});
  final VoidCallback onTap;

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
                'Try this style',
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
              _ImagePlaceholder(icon: entry.icon, height: 90, radius: 12),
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
              _ImagePlaceholder(icon: entry.icon, height: 76, radius: 12),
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

/// Lightweight stub detail screen for a style or mood. Real curated galleries
/// land here later; for now it confirms the pick and offers a jump into the
/// design flow.
class _ExploreDetailScreen extends StatelessWidget {
  const _ExploreDetailScreen({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.canonicalStyle,
    required this.onStartDesign,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final String? canonicalStyle;
  final void Function({String? style, String? roomType}) onStartDesign;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _ImagePlaceholder(icon: icon, height: 200, radius: 20),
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
                  onStartDesign(style: canonicalStyle);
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
