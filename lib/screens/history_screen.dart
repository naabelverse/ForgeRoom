import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/design_report.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';
import 'report_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.onStartDesign, this.scrollController});

  /// Jumps to the Design tab. Wired by HomeScreen; powers the empty-state CTA.
  final VoidCallback? onStartDesign;

  /// Scrolls the history feed; owned by HomeScreen so re-tapping the active
  /// History tab returns to the top.
  final ScrollController? scrollController;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _loading = true;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await context.read<DesignFlowProvider>().loadHistory();
    if (mounted) setState(() => _loading = false);
  }

  /// Recent = created today or yesterday; everything else (and undated) is
  /// filed under "Earlier" — mirrors the two-bucket grouping in the design.
  bool _isRecent(DateTime? dt) {
    if (dt == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final thatDay = DateTime(dt.year, dt.month, dt.day);
    return today.difference(thatDay).inDays <= 1;
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<DesignFlowProvider>().history;

    // 'Saved' surfaces favourites; the rest are room-type facets.
    final filterOptions = <String>['All', 'Saved'];
    for (final r in history) {
      if (r.roomType.isNotEmpty && !filterOptions.contains(r.roomType)) {
        filterOptions.add(r.roomType);
      }
    }

    final List<DesignReport> filtered;
    if (_filter == 'All') {
      filtered = history;
    } else if (_filter == 'Saved') {
      filtered = history.where((r) => r.isFavourite).toList();
    } else {
      filtered = history.where((r) => r.roomType == _filter).toList();
    }

    final recent = <DesignReport>[];
    final earlier = <DesignReport>[];
    for (final r in filtered) {
      (_isRecent(r.createdAt) ? recent : earlier).add(r);
    }

    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      body: SafeArea(
        child: RefreshIndicator(
          color: ForgeColors.forgeAmber,
          onRefresh: () async {
            await context.read<DesignFlowProvider>().loadHistory();
          },
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              ForgeAnimations.fadeInUp(
                EditorialPageHeader(
                  eyebrow: history.isEmpty
                      ? 'No designs yet'
                      : history.length == 1
                          ? '1 saved design'
                          : '${history.length} saved designs',
                  title: 'History',
                ),
              ),
              const SizedBox(height: 20),
              if (history.isNotEmpty)
                ForgeAnimations.fadeInUp(
                  delay: const Duration(milliseconds: 80),
                  _FilterChips(
                    options: filterOptions,
                    selected: _filter,
                    onSelect: (v) => setState(() => _filter = v),
                  ),
                ),
              if (history.isNotEmpty) const SizedBox(height: 20),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: ForgeColors.forgeAmber,
                    ),
                  ),
                )
              else if (history.isEmpty)
                ForgeAnimations.fadeInUp(
                  delay: const Duration(milliseconds: 120),
                  _EmptyState(onStartDesign: widget.onStartDesign),
                )
              else if (filtered.isEmpty)
                _filter == 'Saved'
                    ? const _FavouritesEmpty()
                    : _FilterEmpty(filter: _filter)
              else
                ..._buildGroups(recent, earlier),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the Recent + Earlier sections with a continuous stagger index so
  /// cards fade in sequentially across both groups.
  List<Widget> _buildGroups(
    List<DesignReport> recent,
    List<DesignReport> earlier,
  ) {
    final widgets = <Widget>[];
    var index = 0;

    void addGroup(String label, List<DesignReport> items, bool isRecent) {
      if (items.isEmpty) return;
      widgets.add(
        ForgeAnimations.fadeInUp(
          delay: Duration(milliseconds: 120 + index * 50),
          _SectionLabel(label: label),
        ),
      );
      index++;
      for (final r in items) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ForgeAnimations.fadeInUp(
              delay: Duration(milliseconds: 120 + index * 50),
              _HistoryCard(
                report: r,
                isRecent: isRecent,
                isFavorite: r.isFavourite,
                onToggleFavorite: () =>
                    context.read<DesignFlowProvider>().toggleFavourite(r),
                onDelete: () => _confirmDelete(r),
              ),
            ),
          ),
        );
        index++;
      }
    }

    addGroup('Recent', recent, true);
    addGroup('Earlier', earlier, false);
    return widgets;
  }

  Future<void> _confirmDelete(DesignReport report) async {
    final id = report.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          'Delete design?',
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          '"${report.title}" will be removed from your library.',
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeSlate,
            fontStyle: FontStyle.italic,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: ForgeColors.forgeBlack),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: GoogleFonts.inter(
                color: ForgeColors.forgeError,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<DesignFlowProvider>().deleteFromHistory(id);
    }
  }
}

// ───────────────────────────── Shared helpers ────────────────────────────

/// Maps a room type to a representative outline glyph for the thumbnail.
IconData _roomIcon(String roomType) {
  final t = roomType.toLowerCase();
  if (t.contains('living')) return Icons.weekend_outlined;
  if (t.contains('bed')) return Icons.bed_outlined;
  if (t.contains('kitchen')) return Icons.kitchen_outlined;
  if (t.contains('bath')) return Icons.bathtub_outlined;
  if (t.contains('dining')) return Icons.restaurant_outlined;
  if (t.contains('office') || t.contains('study')) return Icons.chair_alt_outlined;
  if (t.contains('studio')) return Icons.local_florist_outlined;
  return Icons.chair_outlined;
}

/// Soft, desaturated thumbnail wash derived from the design's first palette
/// swatch so each card feels tied to its scheme (falls back to warm sand).
Color _thumbBackground(DesignReport report) {
  if (report.colorPalette.isNotEmpty) {
    return Color.alphaBlend(
      report.colorPalette.first.color.withValues(alpha: 0.22),
      const Color(0xFFF1EBDF),
    );
  }
  return const Color(0xFFE9DFCE);
}

Color _thumbIconColor(DesignReport report) {
  if (report.colorPalette.isNotEmpty) {
    return Color.alphaBlend(
      report.colorPalette.first.color.withValues(alpha: 0.55),
      ForgeColors.forgeSlate,
    );
  }
  return ForgeColors.forgeSlate.withValues(alpha: 0.6);
}

String _relativeTime(DateTime dt) {
  final now = DateTime.now();
  final diff = now.difference(dt);
  final today = DateTime(now.year, now.month, now.day);
  final thatDay = DateTime(dt.year, dt.month, dt.day);
  final dayDiff = today.difference(thatDay).inDays;

  if (dayDiff <= 0) {
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return '$m min ago';
    }
    final h = diff.inHours;
    return '$h hour${h == 1 ? '' : 's'} ago';
  }
  if (dayDiff == 1) return 'Yesterday';
  if (dayDiff < 7) return '$dayDiff days ago';
  return DateFormat('d MMM yyyy').format(dt);
}

// ─────────────────────────────── Widgets ─────────────────────────────────

class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.options,
    required this.selected,
    required this.onSelect,
  });
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final opt = options[i];
          final isSelected = selected == opt;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onSelect(opt),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minHeight: 44),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? ForgeColors.forgeBlack : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isSelected
                        ? ForgeColors.forgeBlack
                        : ForgeColors.forgeBorder,
                  ),
                ),
                child: Text(
                  opt,
                  style: GoogleFonts.inter(
                    color: isSelected
                        ? ForgeColors.forgeCream
                        : ForgeColors.forgeBlack,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 2),
      child: Text(
        label.toUpperCase(),
        style: GoogleFonts.inter(
          color: ForgeColors.forgeSlate,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.6,
        ),
      ),
    );
  }
}

class _FilterEmpty extends StatelessWidget {
  const _FilterEmpty({required this.filter});
  final String filter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Text(
          'Nothing under "$filter" yet.',
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeSlate,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }
}

/// Shown when the "Saved" filter is active but no designs are favourited yet.
class _FavouritesEmpty extends StatelessWidget {
  const _FavouritesEmpty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.favorite_border_rounded,
              color: ForgeColors.forgeRust,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No favourites yet — tap the heart on any design to save it here',
            textAlign: TextAlign.center,
            style: GoogleFonts.fraunces(
              color: ForgeColors.forgeSlate,
              fontSize: 13.5,
              fontStyle: FontStyle.italic,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onStartDesign});
  final VoidCallback? onStartDesign;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ForgeColors.forgeBorder),
            boxShadow: [
              BoxShadow(
                color: ForgeColors.forgeAmber.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              // Rounded-square amber chip housing the history glyph — the same
              // warm icon-chip motif used across the app, in its hero size.
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.history_rounded,
                  color: ForgeColors.forgeRust,
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'No designs yet',
                style: GoogleFonts.playfairDisplay(
                  color: ForgeColors.forgeBlack,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your saved room designs will appear here. '
                'Start your first design to get going.',
                textAlign: TextAlign.center,
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeSlate,
                  fontSize: 13.5,
                  fontStyle: FontStyle.italic,
                  height: 1.45,
                ),
              ),
              if (onStartDesign != null) ...[
                const SizedBox(height: 24),
                _StartDesignButton(onTap: onStartDesign!),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _AutoSaveBanner(),
      ],
    );
  }
}

/// Tan reassurance banner shown beneath the empty card: explains that designs
/// are auto-saved, with the key phrase emphasised in rust.
class _AutoSaveBanner extends StatelessWidget {
  const _AutoSaveBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: ForgeColors.forgeAmber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ForgeColors.forgeAmber.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.auto_awesome,
            color: ForgeColors.forgeRust,
            size: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeSlate,
                  fontSize: 13,
                  height: 1.45,
                ),
                children: [
                  const TextSpan(text: 'Designs you create are '),
                  TextSpan(
                    text: 'auto-saved',
                    style: GoogleFonts.fraunces(
                      color: ForgeColors.forgeRust,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const TextSpan(
                    text: ' here so you can revisit, edit, or share '
                        'them anytime.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Understated outlined CTA matching the empty-state reference — sparkle +
/// label inside a soft rounded pill.
class _StartDesignButton extends StatelessWidget {
  const _StartDesignButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: ForgeColors.forgeSurface,
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.auto_awesome,
                color: ForgeColors.forgeRust,
                size: 15,
              ),
              const SizedBox(width: 8),
              Text(
                'Start a design',
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeBlack,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.report,
    required this.isRecent,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onDelete,
  });

  final DesignReport report;
  final bool isRecent;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;

  void _open(BuildContext context) {
    context.read<DesignFlowProvider>().viewReport(report);
    Navigator.push(
      context,
      ForgeAnimations.fadeThrough(const ReportScreen()),
    );
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(
                  Icons.open_in_new_rounded,
                  color: ForgeColors.forgeBlack,
                ),
                title: Text(
                  'Open design',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeBlack,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _open(context);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: ForgeColors.forgeError,
                ),
                title: Text(
                  'Delete design',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeError,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  onDelete();
                },
              ),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _open(context),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Thumbnail(report: report),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.playfairDisplay(
                              color: ForgeColors.forgeBlack,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                isRecent
                                    ? Icons.access_time_rounded
                                    : Icons.calendar_today_rounded,
                                color: ForgeColors.forgeSlate,
                                size: 13,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  report.createdAt != null
                                      ? _relativeTime(report.createdAt!)
                                      : 'Saved',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: ForgeColors.forgeSlate,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ActionButton(
                      icon: isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFavorite
                          ? ForgeColors.forgeRust
                          : ForgeColors.forgeSlate,
                      onTap: onToggleFavorite,
                      tooltip: isFavorite
                          ? 'Remove from favourites'
                          : 'Add to favourites',
                    ),
                    const SizedBox(width: 8),
                    _ActionButton(
                      icon: Icons.more_horiz_rounded,
                      color: ForgeColors.forgeSlate,
                      onTap: () => _showMenu(context),
                      tooltip: 'More options',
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

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.report});
  final DesignReport report;

  @override
  Widget build(BuildContext context) {
    final url = report.generatedImageUrl;
    final hasImage = url != null && url.isNotEmpty;

    return SizedBox(
      height: 110,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                // Subtle loading state: muted palette wash instead of a flash of white.
                placeholder: (_, __) => Container(color: _thumbBackground(report)),
                // Falls back to the coloured placeholder + room glyph on failure.
                errorWidget: (_, __, ___) => _placeholder(),
              )
            else
              _placeholder(),
            if (report.style.isNotEmpty)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    report.style,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeBlack,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: _thumbBackground(report),
      alignment: Alignment.center,
      child: Icon(
        _roomIcon(report.roomType),
        size: 40,
        color: _thumbIconColor(report),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: ForgeColors.forgeSurface,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: button) : button;
  }
}
