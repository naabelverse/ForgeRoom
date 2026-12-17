import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/event_log.dart';
import '../services/hidden_styles.dart';
import '../utils/forge_animations.dart';
import '../utils/style_catalog.dart';
import '../utils/style_guides.dart';
import '../utils/style_images.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';
import '../widgets/surprise_wheel_sheet.dart';

/// Curated style inspiration. Pick a vibe (how the room should feel) and the
/// grid narrows to the styles that fit it; search covers every style.
///
/// [onStartDesign] switches to the design tab with the pick pre-applied: the
/// style, plus the vibe (mood and seeded description) when one is selected.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.onStartDesign,
    this.scrollController,
    this.random,
    this.openSurprise = false,
  });

  /// Home's Surprise card: opens the wheel as soon as Explore shows.
  final bool openSurprise;

  /// False when every Explore style is hidden, so there is nothing to spin.
  static bool get canSurprise => _ExploreScreenState._vibes.any((v) => _ExploreScreenState._vibeShown(v.name));

  final void Function({
    String? style,
    String? roomType,
    String? description,
    String? mood,
  }) onStartDesign;

  /// Scrolls the feed; owned by HomeScreen so re-tapping the active Explore
  /// tab returns to the top.
  final ScrollController? scrollController;

  /// Seeds the Surprise wheel; tests pass a fixed one.
  final Random? random;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  _Vibe? _vibe;
  final _searchController = TextEditingController();
  String _query = '';
  String? _lastSurprise;
  late final Random _random = widget.random ?? Random();

  @override
  void initState() {
    super.initState();
    if (widget.openSurprise && ExploreScreen.canSurprise) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _surprise();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Each name keys StyleCatalog.moodSuggestions — the one vibe → styles map,
  // shared with the Input screen's "Suggested for this mood" picker. The
  // description is sent to the AI as the brief, so it names only light, colour
  // and mood (never materials) and never contradicts any of the vibe's styles.
  static const _vibes = <_Vibe>[
    _Vibe(
      name: 'Calm & Airy',
      icon: Icons.cloud_outlined,
      description: 'Light, bright and uncluttered — pale colours, open space and soft natural daylight.',
    ),
    _Vibe(
      name: 'Warm & Cosy',
      icon: Icons.coffee_outlined,
      description: 'Warm, low lighting, warm tones and soft textures that make the room feel snug and inviting.',
    ),
    _Vibe(
      name: 'Natural & Earthy',
      icon: Icons.eco_outlined,
      description: 'Muted earth tones, natural textures and greenery that bring the outdoors in.',
    ),
    _Vibe(
      name: 'Moody & Bold',
      icon: Icons.dark_mode_outlined,
      description: 'Dark, rich colours and strong contrast for a dramatic room with real presence.',
    ),
    _Vibe(
      name: 'Bright & Playful',
      icon: Icons.wb_sunny_outlined,
      description: 'Bold colour, pattern and cheerful accents for a lively, fun room.',
    ),
    _Vibe(
      name: 'Luxe & Polished',
      icon: Icons.diamond_outlined,
      description: 'A refined, high-end feel — premium finishes and a tailored, elegant look.',
    ),
  ];

  // The 20 Explore styles, grouped in vibe order; each belongs to exactly one
  // vibe (see StyleCatalog.moodSuggestions). Names must match styleImageUrl()
  // keys (style_images.dart) and StyleCatalog.all, and are sent to the AI
  // verbatim; `icon` is only the load-failure placeholder glyph.
  static const _styles = <_StyleEntry>[
    // Calm & Airy
    _StyleEntry(
      name: 'Scandinavian', icon: Icons.spa_rounded,
      description: 'Light woods, soft wool, and bright Nordic simplicity built for long, dark winters.',
    ),
    _StyleEntry(
      name: 'Minimalist', icon: Icons.spa_rounded,
      description: 'Pared back to the essentials — clean lines, calm negative space, and a place for everything.',
    ),
    _StyleEntry(
      name: 'Japandi', icon: Icons.spa_rounded,
      description: 'Scandinavian warmth meets Japanese restraint — natural wood, soft neutrals, and quiet calm.',
    ),
    _StyleEntry(
      name: 'Coastal / Hamptons', icon: Icons.beach_access_rounded,
      description: 'Breezy and bright — whitewashed wood, natural linen, and easy beach-house calm.',
    ),
    // Warm & Cosy
    _StyleEntry(
      name: 'Farmhouse', icon: Icons.cabin_rounded,
      description: 'Country comfort — exposed beams, black iron accents, and easy, gather-round warmth.',
    ),
    _StyleEntry(
      name: 'Rustic', icon: Icons.cabin_rounded,
      description: 'Rugged and warm — rough timber, stone, and the honest patina of the outdoors.',
    ),
    _StyleEntry(
      name: 'Cottagecore', icon: Icons.cabin_rounded,
      description: 'Storybook countryside — florals, vintage finds, and soft homespun nostalgia.',
    ),
    // Natural & Earthy
    _StyleEntry(
      name: 'Organic Modern', icon: Icons.spa_rounded,
      description: 'Modern shapes softened by nature — curved forms, earthy tones, and natural fibres.',
    ),
    _StyleEntry(
      name: 'Wabi-Sabi', icon: Icons.spa_rounded,
      description: 'Beauty in the imperfect — raw clay, aged wood, and a gentle, lived-in honesty.',
    ),
    _StyleEntry(
      name: 'Tropical', icon: Icons.beach_access_rounded,
      description: 'Lush island calm — dark timber, capiz-shell light, jungle views, and resort-cool serenity.',
    ),
    _StyleEntry(
      name: 'Mediterranean', icon: Icons.beach_access_rounded,
      description: 'Whitewashed and warm — rough plaster, arched doorways, terracotta, and timber beams.',
    ),
    // Moody & Bold
    _StyleEntry(
      name: 'Industrial', icon: Icons.architecture_rounded,
      description: 'Raw and honest — exposed brick, black metal, and salvaged-warehouse character.',
    ),
    _StyleEntry(
      name: 'Dark Academia', icon: Icons.auto_awesome_rounded,
      description: 'Scholarly and moody — leather, dark wood, old books, and candle-lit romance.',
    ),
    _StyleEntry(
      name: 'Art Deco', icon: Icons.diamond_rounded,
      description: 'Roaring-twenties drama — bold geometry, sleek curves, rich veneers, and glamorous light.',
    ),
    // Bright & Playful
    _StyleEntry(
      name: 'Bohemian (Boho)', icon: Icons.auto_awesome_rounded,
      description: 'Layered, lived-in, and full of soul — rich textiles, plants, and globally-gathered treasures.',
    ),
    _StyleEntry(
      name: 'Mid-Century Modern', icon: Icons.architecture_rounded,
      description: 'Retro-fifties soul — warm teak, tapered legs, arc lamps, and cheerful mustard, orange and olive accents.',
    ),
    _StyleEntry(
      name: 'Maximalist', icon: Icons.diamond_rounded,
      description: 'More is more — layered colour, pattern, and collected treasures with no apologies.',
    ),
    // Luxe & Polished
    _StyleEntry(
      name: 'Quiet Luxury', icon: Icons.star_rounded,
      description: 'Understated wealth — superb materials, perfect tailoring, and zero shouting.',
    ),
    _StyleEntry(
      name: 'Neoclassical', icon: Icons.account_balance_rounded,
      description: 'Restrained antiquity — classical busts, panelled walls, a marble fireplace, and refined symmetry.',
    ),
    _StyleEntry(
      name: 'Modern Glam', icon: Icons.diamond_rounded,
      description: 'Hollywood polish for now — velvet, mirrored glass, and marble sparkle on clean modern bones.',
    ),
  ];

  /// Throws on a name missing from [_styles], so a vibe mapping that points at
  /// a style Explore doesn't carry fails loudly (and in the vibe test).
  static _StyleEntry _styleByName(String name) =>
      _styles.firstWhere((s) => s.name == name);

  static bool _vibeShown(String name) => StyleCatalog.moodSuggestions[name]!.any(HiddenStyles.instance.isShown);

  /// The picked vibe, or null when none is picked or all its styles are hidden.
  _Vibe? get _shownVibe => _vibe != null && _vibeShown(_vibe!.name) ? _vibe : null;

  /// Opens [style]'s detail page. [replace] swaps the current detail page
  /// instead of stacking, so hopping between related styles keeps Back one
  /// tap from Explore.
  void _openStyle(_StyleEntry style, {bool replace = false, _Vibe? seedVibe}) {
    EventLog.add('explore_style_open', label: style.name);
    final vibe = seedVibe ?? _shownVibe;
    final route = ForgeAnimations.fadeThrough(
      _ExploreDetailScreen(
        title: style.name,
        vibe: style.vibe,
        description: style.description,
        icon: style.icon,
        imageUrl: style.imageUrl,
        related: [
          for (final n in HiddenStyles.instance.visible(StyleCatalog.moodSuggestions[style.vibe]!))
            if (n != style.name) _styleByName(n),
        ],
        onOpenRelated: (s) => _openStyle(s, replace: true),
        seedStyle: style.name,
        seedDescription:
            vibe == null ? null : '${vibe.name} — ${vibe.description}',
        seedMood: vibe?.name,
        onStartDesign: widget.onStartDesign,
      ),
    );
    if (replace) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route);
    }
  }

  Future<void> _surprise() async {
    final fixed = _query.trim().isEmpty ? _shownVibe?.name : null;
    final result = await showSurpriseWheel(
      context,
      vibes: [
        for (final v in _vibes)
          if (_vibeShown(v.name)) SurpriseVibe(name: v.name, icon: v.icon)
      ],
      styles: [
        for (final s in _styles)
          if (HiddenStyles.instance.isShown(s.name))
            SurpriseStyle(
              name: s.name,
              vibe: s.vibe,
              description: s.description,
              imageUrl: s.imageUrl,
            ),
      ],
      fixedVibe: fixed,
      lastPick: _lastSurprise,
      random: _random,
      onPicked: (s) => _lastSurprise = s,
    );
    if (result == null || !mounted) return;
    switch (result.action) {
      case SurpriseAction.startDesign:
        final vibe = _vibes.firstWhere((v) => v.name == result.vibe);
        widget.onStartDesign(
          style: result.style,
          mood: vibe.name,
          description: '${vibe.name} — ${vibe.description}',
        );
      case SurpriseAction.viewDetails:
        _openStyle(
          _styleByName(result.style),
          seedVibe: _vibes.firstWhere((v) => v.name == result.vibe),
        );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: HiddenStyles.instance,
        builder: (context, _) => _buildBody(context),
      );

  Widget _buildBody(BuildContext context) {
    final query = _query.trim();
    final q = query.toLowerCase();
    final vibe = _shownVibe;
    final shown = [
      for (final s in _styles)
        if (HiddenStyles.instance.isShown(s.name)) s
    ];
    final vibes = [
      for (final v in _vibes)
        if (_vibeShown(v.name)) v
    ];

    // Search spans every style; otherwise a picked vibe narrows the grid.
    final List<_StyleEntry> styles;
    final String label;
    if (q.isNotEmpty) {
      styles = shown.where((s) => s.name.toLowerCase().contains(q)).toList();
      label = "${styles.length} ${styles.length == 1 ? 'result' : 'results'} for '$query'";
    } else if (vibe != null) {
      styles = [for (final n in HiddenStyles.instance.visible(StyleCatalog.suggestedFor(vibe.name))) _styleByName(n)];
      label = 'Styles for ${vibe.name}';
    } else {
      styles = shown;
      label = 'All styles';
    }

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        EditorialPageHeader(
          title: 'Explore',
          eyebrow: 'How should your room feel?',
          trailing: vibes.isEmpty ? null : _SurprisePill(onTap: _surprise),
        ),
        const SizedBox(height: 16),
        _SearchBar(
          controller: _searchController,
          onChanged: (v) => setState(() => _query = v),
          onClear: () => setState(() {
            _searchController.clear();
            _query = '';
          }),
        ),
        // Search ignores the vibe, so the grid hides while typing; the picked
        // vibe comes back when the search is cleared.
        if (q.isEmpty) ...[
          const SizedBox(height: 16),
          _VibeGrid(
            vibes: vibes,
            selected: vibe,
            onSelect: (v) => setState(() => _vibe = v == _vibe ? null : v),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: _SectionLabel(label)),
            if (vibe != null && q.isEmpty)
              TextButton(
                onPressed: () => setState(() => _vibe = null),
                child: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        // Plain Modern has no vibe, so it's only in Browse all styles.
        if (q.length >= 3 && 'modern'.startsWith(q)) ...[
          Text(
            "Looking for plain Modern? It's a broad, everyday look, so it isn't "
            'in Explore. Pick it from Browse all styles when you start a design.',
            key: const Key('modern-note'),
            style: ForgeType.ui(fontSize: 13, height: 1.4, color: ForgeColors.forgeSlate),
          ),
          const SizedBox(height: 12),
        ],
        if (styles.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: _EmptyState(query: query, noun: 'styles'),
          )
        else
          _StyleGrid(styles: styles, onTap: _openStyle),
      ],
    );
  }
}

class _SurprisePill extends StatelessWidget {
  const _SurprisePill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Material(
      key: const Key('surprise-me'),
      color: ForgeColors.clay,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.shuffle_rounded, size: 18, color: ForgeColors.forgeCream),
              const SizedBox(width: 6),
              Text('Surprise me',
                  style: ForgeType.ui(
                      fontSize: 13, fontWeight: FontWeight.w600, color: ForgeColors.forgeCream)),
            ],
          ),
        ),
      ),
    );
    // Visible pill stays compact; the tap target is a full 48 dp tall.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(height: 48, child: Center(child: pill)),
    );
  }
}

/// How a room should feel. Selecting one narrows Explore to its styles and
/// seeds the design flow's mood.
class _Vibe {
  const _Vibe({required this.name, required this.icon, required this.description});
  final String name;
  final IconData icon;
  final String description;
}

class _StyleEntry {
  const _StyleEntry({
    required this.name,
    required this.icon,
    required this.description,
  });
  final String name;
  final IconData icon;
  final String description;

  /// The shared catalogue photo for [name] (empty when none, which
  /// [_ExploreImage] degrades to the [icon] placeholder).
  String get imageUrl => styleImageUrl(name) ?? '';

  /// The one vibe this style belongs to (StyleCatalog.moodSuggestions); the
  /// vibe test guarantees every Explore style has exactly one.
  String get vibe => StyleCatalog.moodSuggestions.entries
      .firstWhere((e) => e.value.contains(name))
      .key;
}

/// Two-column grid of vibe tiles. Tapping the selected tile again clears it.
class _VibeGrid extends StatelessWidget {
  const _VibeGrid({
    required this.vibes,
    required this.selected,
    required this.onSelect,
  });
  final List<_Vibe> vibes;
  final _Vibe? selected;
  final ValueChanged<_Vibe> onSelect;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: vibes.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 52,
      ),
      itemBuilder: (_, i) => _VibeTile(
        vibe: vibes[i],
        selected: vibes[i] == selected,
        onTap: () => onSelect(vibes[i]),
      ),
    );
  }
}

/// A vibe as a paper tile: clay line icon on a clay-tint badge, then the name.
/// Selected flips to espresso with a warm badge.
class _VibeTile extends StatelessWidget {
  const _VibeTile({required this.vibe, required this.selected, required this.onTap});
  final _Vibe vibe;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? ForgeColors.ink : ForgeColors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? ForgeColors.ink : ForgeColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? ForgeColors.forgeCharcoal : ForgeColors.clayTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    vibe.icon,
                    size: 20,
                    color: selected ? ForgeColors.clayTint : ForgeColors.clay,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    vibe.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ForgeType.ui(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? ForgeColors.forgeCream : ForgeColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
        color: ForgeColors.greenTint,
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
    const border = ForgeColors.line;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: ForgeType.ui(fontSize: 14, color: ForgeColors.forgeBlack),
          decoration: InputDecoration(
            hintText: 'Search styles...',
            hintStyle:
                ForgeType.ui(color: ForgeColors.forgeSlate, fontSize: 14),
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

/// Shown when a search matches no style; reports the failed [query].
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
          style: ForgeType.display(
            color: ForgeColors.forgeBlack,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "No $noun found for '$query'",
          textAlign: TextAlign.center,
          style: ForgeType.ui(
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
      text,
      style: ForgeType.ui(
        color: ForgeColors.ink,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
      ),
    );
  }
}

/// The detail page's "how to get the look": palette, materials, signature
/// pieces and a tip, from [styleGuides].
class _StyleGuideSections extends StatelessWidget {
  const _StyleGuideSections(this.guide);
  final StyleGuide guide;

  @override
  Widget build(BuildContext context) {
    final body = ForgeType.ui(color: ForgeColors.ink, fontSize: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        const _SectionLabel('Colour palette'),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, s) in guide.palette.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: Color(s.hex),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ForgeColors.line),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(s.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: ForgeType.ui(fontSize: 11, color: ForgeColors.inkSoft)),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 26),
        const _SectionLabel('Key materials'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in guide.materials)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: ForgeColors.line),
                ),
                child: Text(m, style: body.copyWith(fontSize: 13)),
              ),
          ],
        ),
        const SizedBox(height: 26),
        const _SectionLabel('Signature pieces'),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.line),
          ),
          child: Column(
            children: [
              for (final (i, p) in guide.pieces.indexed) ...[
                if (i > 0) const Divider(height: 1, color: ForgeColors.line),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                            color: ForgeColors.clay, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(p, style: body)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: ForgeColors.clayTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_outline, size: 20, color: ForgeColors.clayDeep),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(
                        text: 'Tip: ',
                        style: TextStyle(fontWeight: FontWeight.w600, color: ForgeColors.clayDeep)),
                    TextSpan(text: guide.tip),
                  ]),
                  style: body.copyWith(fontSize: 13.5, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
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
      borderRadius: BorderRadius.circular(ForgeRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(ForgeRadius.card),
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
                style: ForgeType.display(
                  color: ForgeColors.forgeBlack,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                entry.vibe,
                style: ForgeType.ui(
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
    required this.vibe,
    required this.description,
    required this.icon,
    required this.imageUrl,
    required this.related,
    required this.onOpenRelated,
    required this.seedStyle,
    this.seedDescription,
    this.seedMood,
    required this.onStartDesign,
  });

  final String title;
  final String vibe;
  final String description;
  final IconData icon;
  final String imageUrl;
  // The vibe's other styles, shown as a "More in <vibe>" rail.
  final List<_StyleEntry> related;
  final ValueChanged<_StyleEntry> onOpenRelated;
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
      // No title: the big heading below already names the style.
      appBar: AppBar(),
      // Pinned so the main action stays in thumb reach on any screen height.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SizedBox(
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
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          _ExploreImage(
            imageUrl: imageUrl, icon: icon, height: 280, radius: 20),
          const SizedBox(height: 18),
          Text(
            title,
            style: ForgeType.display(
              color: ForgeColors.forgeBlack,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            vibe,
            style: ForgeType.display(
              color: ForgeColors.forgeSlate,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            description,
            style: ForgeType.ui(
              color: ForgeColors.forgeBlack,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          if (styleGuides[title] case final guide?) _StyleGuideSections(guide),
          if (related.isNotEmpty) ...[
            const SizedBox(height: 28),
            _SectionLabel('More in $vibe'),
            const SizedBox(height: 12),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: related.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => SizedBox(
                  width: 160,
                  child: _StyleCard(
                    entry: related[i],
                    onTap: () => onOpenRelated(related[i]),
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
