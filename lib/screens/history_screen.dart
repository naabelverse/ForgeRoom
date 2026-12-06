import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/design_report.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/color_swatch.dart';
import '../widgets/editorial_header.dart';
import '../widgets/forge_button.dart';
import '../utils/shopping_list.dart';
import 'report_screen.dart';
import 'shopping_list_screen.dart';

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

    final toBuy = buildShoppingList(history).toBuyCount;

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
                  title: 'History',
                  trailing: ForgeButton(
                    label: toBuy > 0 ? 'Shopping · $toBuy' : 'Shopping',
                    icon: Icons.shopping_bag_outlined,
                    style: ForgeButtonStyle.outline,
                    expand: false,
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute<void>(
                            builder: (_) => ShoppingListScreen(onStartDesign: widget.onStartDesign))),
                  ),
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
          borderRadius: BorderRadius.circular(ForgeRadius.card),
        ),
        title: Text(
          'Delete design?',
          style: ForgeType.display(
            color: ForgeColors.forgeBlack,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          '"${report.title}" will be removed from your library.',
          style: ForgeType.display(
            color: ForgeColors.forgeSlate,

          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: ForgeType.ui(color: ForgeColors.forgeBlack),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: ForgeType.ui(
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
      height: 48,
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
              borderRadius: BorderRadius.circular(ForgeRadius.control),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minHeight: 48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? ForgeColors.forgeBlack : Colors.white,
                  borderRadius: BorderRadius.circular(ForgeRadius.control),
                  border: Border.all(
                    color: isSelected
                        ? ForgeColors.forgeBlack
                        : ForgeColors.forgeBorder,
                  ),
                ),
                child: Text(
                  opt,
                  style: ForgeType.ui(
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
        label,
        style: ForgeType.ui(
          color: ForgeColors.ink,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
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
          style: ForgeType.display(
            color: ForgeColors.forgeSlate,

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
              borderRadius: BorderRadius.circular(ForgeRadius.card),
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
            style: ForgeType.display(
              color: ForgeColors.forgeSlate,
              fontSize: 13.5,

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
    return Padding(
      padding: const EdgeInsets.only(top: ForgeSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Three blank sample cards: what this page fills up with.
          SizedBox(
            height: 120,
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: ForgeSpace.sm),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: ForgeColors.paper,
                        borderRadius: BorderRadius.circular(ForgeRadius.control),
                        border: Border.all(color: ForgeColors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: DecoratedBox(decoration: BoxDecoration(color: ForgeColors.chalk, borderRadius: BorderRadius.circular(6)))),
                          const SizedBox(height: 5),
                          ChipStrip(colors: [for (var j = 0; j < 4; j++) ForgeColors.line.withValues(alpha: 1 - j * 0.2)], height: 8),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: ForgeSpace.xl),
          Text('No saved designs yet', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: ForgeSpace.sm),
          Text(
            'When a design is ready, tap Save to history on its results page. It will appear here with its render, palette and shopping list.',
            style: ForgeType.ui(fontSize: 15, height: 1.5, color: ForgeColors.inkSoft),
          ),
          if (onStartDesign != null) ...[
            const SizedBox(height: ForgeSpace.xl),
            ForgeButton(label: 'Start a design', icon: Icons.add, expand: false, onPressed: onStartDesign),
          ],
        ],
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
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
                  style: ForgeType.ui(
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
                  style: ForgeType.ui(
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
      borderRadius: BorderRadius.circular(ForgeRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        onTap: () => _open(context),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ForgeRadius.card),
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
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ForgeType.display(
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
                                  style: ForgeType.ui(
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
    return SizedBox(
      height: 132,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DesignThumb(report: report, borderRadius: const BorderRadius.vertical(top: Radius.circular(ForgeRadius.card))),
          if (report.style.isNotEmpty)
            Positioned(
              top: ForgeSpace.sm,
              left: ForgeSpace.sm,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: ForgeColors.paper, borderRadius: BorderRadius.circular(ForgeRadius.chip)),
                child: Text(report.style, style: ForgeType.ui(fontSize: 12, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
              ),
            ),
        ],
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
          width: 48,
          height: 48,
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
