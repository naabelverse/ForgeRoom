import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/design_rating.dart';
import '../models/design_report.dart';
import '../models/billing.dart';
import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/price_format.dart';
import '../utils/theme.dart';
import '../widgets/color_swatch.dart';
import '../widgets/design_rating_card.dart';
import '../widgets/design_section.dart';
import '../widgets/forge_button.dart';
import '../widgets/product_card.dart';
import '../widgets/share_design_sheet.dart';
import '../widgets/swap_sheet.dart';
import 'shopping_list_screen.dart';

enum _Tab { shop, layout, colours, notes }

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.onLeft});

  /// Called once this screen has closed (any way out). The design form passes
  /// it to send people Home with a cleared form (run 12).
  final VoidCallback? onLeft;
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  bool _saving = false;
  bool _saved = false;
  Future<void>? _saveRun;
  String? _saveError;
  _Tab _tab = _Tab.shop;
  bool _notesOpen = false;
  // The stored room photo of a saved design, fetched once per report id.
  String? _photoFor;
  Uint8List? _storedPhoto;
  // AE (run 24): the picture failed; Try again runs once.
  bool _retrying = false;
  bool _retried = false;

  Future<void> _retryRender() async {
    setState(() => _retrying = true);
    await context.read<DesignFlowProvider>().retryRender();
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _retried = true;
    });
  }

  void _loadStoredPhoto(DesignFlowProvider flow, DesignReport r) {
    if (r.id == null || r.localId != null || _photoFor == r.id) return;
    final id = _photoFor = r.id;
    flow.loadRoomPhoto(r).then((b) {
      if (mounted && _photoFor == id) setState(() => _storedPhoto = b);
    }, onError: (_) {});
  }

  Future<void> _save() => _saveRun ??= _doSave().whenComplete(() => _saveRun = null);

  Future<void> _doSave() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final flow = context.read<DesignFlowProvider>();
    final notifications = context.read<NotificationsProvider>();
    try {
      final saved = await flow.saveCurrentReport();
      // Promote the notification-feed row from "just generated" to "saved" so
      // it can route to History.
      if (saved != null) await notifications.onDesignSaved(saved);
      if (mounted) setState(() => _saved = true);
    } catch (e) {
      if (mounted) setState(() => _saveError = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Runs 8 and 9 (farid): people look for the rating on the fresh result. A
  /// rating needs a saved design, so rating an unsaved one saves it first.
  Future<void> _rate(DesignRating rating) async {
    final flow = context.read<DesignFlowProvider>();
    if (flow.report?.id == null) {
      await _save();
      if (!_saved) throw StateError('design not saved');
    }
    await flow.rateCurrentReport(rating);
  }

  /// Back and X both come here. A fresh design that is not in History yet
  /// would be lost (and it already used a design), so ask first.
  Future<void> _leave() async {
    final flow = context.read<DesignFlowProvider>();
    // Run 11 (farid): X right after Save asked "isn't in History yet" while
    // the save was still running. Wait for it, then decide.
    await _saveRun;
    if (!mounted) return;
    final r = flow.report;
    if (r != null && !_saved && r.id == null) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Leave without saving?'),
          content: Text(flow.renderRefunded
              ? "This design isn't in History yet. If you leave, it's gone."
              : "This design isn't in History yet. If you leave, it's gone, and it still counts as one of your designs."),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: TextButton.styleFrom(foregroundColor: ForgeColors.ink),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: ForgeColors.danger),
              child: const Text('Leave'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    flow.reset();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<DesignFlowProvider>();
    final r = flow.report;
    final text = Theme.of(context).textTheme;
    // The original photo only lives in memory for the design just generated
    // (it carries a localId); saved reports don't store it.
    if (r != null) _loadStoredPhoto(flow, r);
    final Uint8List? before = r == null
        ? null
        : r.localId != null
            ? flow.roomPhoto
            : (_photoFor == r.id ? _storedPhoto : null);
    return PopScope(
      // An unsaved fresh design asks before back takes it away; see _leave.
      canPop: r == null || _saved || r.id != null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          widget.onLeft?.call();
        } else {
          _leave();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: const Text('Your design'),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: _leave,
        ),
      ),
      bottomNavigationBar: r == null ? null : _footer(r, before, widget.onLeft == null ? null : _leftLine(flow.billingState)),
      body: r == null
          ? Center(
              child: Text('No design generated.',
                  style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter,
                  ForgeSpace.sm, ForgeSpace.gutter, ForgeSpace.xxl),
              children: [
                if (r.isDemo) ...[
                  Container(
                    padding: const EdgeInsets.all(ForgeSpace.md),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF6EFD9),
                        borderRadius:
                            BorderRadius.circular(ForgeRadius.control)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            size: 20, color: Color(0xFF6B5310)),
                        const SizedBox(width: ForgeSpace.sm),
                        Expanded(
                          child: Text(
                            'Demo mode: AI is not configured, so this plan is sample data and was not generated from your photo.',
                            style: ForgeType.ui(
                                fontSize: 14,
                                height: 1.4,
                                color: const Color(0xFF4A3A0B)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ForgeSpace.lg),
                ],
                if (r.generatedImageUrl?.isNotEmpty ?? false) ...[
                  ForgeAnimations.fadeInUp(
                    _BeforeAfter(
                      afterUrl: r.generatedImageUrl!,
                      before: before,
                      placeholder:
                          r.colorPalette.take(5).map((c) => c.color).toList(),
                    ),
                  ),
                  const SizedBox(height: ForgeSpace.lg),
                ],
                if (!(r.generatedImageUrl?.isNotEmpty ?? false) &&
                    (flow.canRetryRender || _retrying || _retried)) ...[
                  _RenderFailedCard(
                    retried: _retried,
                    refunded: flow.renderRefunded,
                    busy: _retrying,
                    onRetry: flow.canRetryRender ? _retryRender : null,
                  ),
                  const SizedBox(height: ForgeSpace.lg),
                ],
                if (r.id != null || r.localId != null) ...[
                  DesignRatingCard(
                    // localId survives the save, so the card keeps its state.
                    key: ValueKey(r.localId ?? r.id),
                    rating: r.rating,
                    // Run 29 (farid): the note swaps text instead of vanishing, so
                    // Love it doesn't shrink the card ~20 px.
                    note: r.localId == null ? null : r.id != null ? 'Saved in History.' : 'Rating saves it to History.',
                    onSubmit: _rate,
                  ),
                  const SizedBox(height: ForgeSpace.xl),
                ] else if (r.generatedImageUrl?.isNotEmpty ?? false)
                  const SizedBox(height: ForgeSpace.sm),
                Text(r.title, style: text.headlineLarge),
                const SizedBox(height: ForgeSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [r.style, r.roomType]
                            .where((s) => s.isNotEmpty)
                            .join('  ·  '),
                        style: ForgeType.ui(
                            fontSize: 14.5, color: ForgeColors.inkSoft),
                      ),
                    ),
                    if (r.colorPalette.isNotEmpty)
                      _PaletteDots(
                          total: r.colorPalette.length,
                          // Run 26: every colour gets a dot, as the label counts them all.
                          colors: r.colorPalette
                              .map((c) => c.color)
                              .toList()),
                  ],
                ),
                const SizedBox(height: ForgeSpace.lg),
                _stats(r),
                _budgetNote(r),
                const SizedBox(height: ForgeSpace.xl),
                _TabBar(
                    selected: _tab, onSelect: (t) => setState(() => _tab = t)),
                ..._tabContent(r, before),
                // Out of the pinned footer so it doesn't push the rating
                // card under it on small phones with large text.
                const SizedBox(height: ForgeSpace.xl),
                Text('AI can make mistakes. Check the details before you buy.',
                    textAlign: TextAlign.center,
                    style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft)),
              ],
            ),
    ));
  }

  Widget _budgetNote(DesignReport r) {
    if (r.budgetRm == null) return const SizedBox.shrink();
    final check = checkBudget(r.budgetRm, r.furniture.map((p) => p.price));
    // No priced piece (all search links): still show the budget, as the PDF does.
    final text = check?.text ?? 'Budget ${formatRm(r.budgetRm!)}';
    final color = check == null
        ? ForgeColors.inkSoft
        : check.over
            ? ForgeColors.clay
            : ForgeColors.olive;
    final icon = check == null
        ? Icons.savings_outlined
        : check.over
            ? Icons.error_outline
            : Icons.check_circle_outline;
    return Padding(
      key: const Key('budget-note'),
      padding: const EdgeInsets.only(top: ForgeSpace.sm),
      child: Row(children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: ForgeSpace.sm),
        Expanded(
            child: Text(text,
                style: ForgeType.ui(fontSize: 13.5, color: color))),
      ]),
    );
  }

  Widget _stats(DesignReport r) {
    final total = formatEstimatedTotal(r.furniture.map((p) => p.price));
    final allPriced = r.furniture.every((p) => p.price != null);
    final d = r.dimensions;
    // Equal-height tiles even when FittedBox shrinks one value.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
              child: _Stat(label: 'Pieces', value: '${r.furniture.length}')),
          if (total != null) ...[
            const SizedBox(width: ForgeSpace.sm),
            // "+" when some pieces are search links without a price.
            Expanded(
                child: _Stat(
                    label: 'Est. total', value: allPriced ? total : '$total+')),
          ],
          const SizedBox(width: ForgeSpace.sm),
          Expanded(
              child: _Stat(
                  label: 'Room',
                  value:
                      '${d.lengthM.toStringAsFixed(1)} × ${d.widthM.toStringAsFixed(1)} m')),
        ],
      ),
    );
  }

  List<Widget> _tabContent(DesignReport r, Uint8List? before) {
    final text = Theme.of(context).textTheme;
    Widget empty(String s) =>
        Text(s, style: text.bodyMedium?.copyWith(color: ForgeColors.inkSoft));
    switch (_tab) {
      case _Tab.shop:
        return [
          _Title('Shopping list',
              trailing:
                  r.furniture.isEmpty ? null : '${r.furniture.length} pieces'),
          if (r.furniture.isEmpty)
            empty('No products matched the design keywords.')
          else
            for (var i = 0; i < r.furniture.length; i++)
              Padding(
                  padding: const EdgeInsets.only(bottom: ForgeSpace.sm),
                  child: ProductCard(
                    product: r.furniture[i],
                    onSwap: r.id != null && r.furniture[i].alternatives.isNotEmpty
                        ? () => showSwapSheet(context, report: r, index: i)
                        : null,
                  )),
          if (r.id != null && r.furniture.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: ForgeButton(
                label: 'See all my shopping →',
                style: ForgeButtonStyle.ghost,
                expand: false,
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute<void>(builder: (_) => const ShoppingListScreen())),
              ),
            ),
        ];
      case _Tab.layout:
        return [
          const _Title('Layout'),
          if (r.layoutRecommendations.isEmpty)
            empty('No layout steps for this design.')
          else
            DesignSection(
                title: 'Layout',
                items: r.layoutRecommendations,
                numbered: true),
        ];
      case _Tab.colours:
        return [
          const _Title('Palette'),
          if (r.colorPalette.isEmpty)
            empty('No palette for this design.')
          else
            ColorPaletteStrip(palette: r.colorPalette),
        ];
      case _Tab.notes:
        return [
          if (r.decorationIdeas.isNotEmpty) ...[
            const _Title('Decoration ideas'),
            DesignSection(title: 'Decoration ideas', items: r.decorationIdeas),
          ],
          if (r.vlmAnalysis.isNotEmpty) ...[
            const _Title('What ForgeRoom saw'),
            // Runs 9 (farid): one long block beside a thumbnail read as a raw
            // dump with an empty left strip. Photo on its own row, the text
            // grouped by its "Label:" prefixes, the rest behind Show all.
            if (before != null) ...[
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(ForgeRadius.control),
                  child: Image.memory(before,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      semanticLabel: 'Your original room photo'),
                ),
                const SizedBox(width: 12),
                Text('From your photo',
                    style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
              ]),
              const SizedBox(height: ForgeSpace.md),
            ],
            ...() {
              final groups = groupAnalysis(r.vlmAnalysis);
              final shown = _notesOpen ? groups : groups.take(2);
              return [
                for (final (label, lines) in shown) ...[
                  if (label.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Text(label,
                          style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                  for (final l in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('•  ', style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft)),
                        Expanded(
                            child: Text(l,
                                style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft))),
                      ]),
                    ),
                ],
                if (groups.length > 2)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _notesOpen = !_notesOpen),
                      child: Text(_notesOpen ? 'Show less' : 'Show all (${groups.length} sections)'),
                    ),
                  ),
              ];
            }(),
          ],
          if (r.decorationIdeas.isEmpty && r.vlmAnalysis.isEmpty) ...[
            const SizedBox(height: ForgeSpace.xl),
            empty('No notes for this design.'),
          ],
        ];
    }
  }

  // AT (run 25): on a fresh result a free user sees how many designs are left.
  static String? _leftLine(Billing? b) {
    final n = b?.remaining;
    if (b == null || n == null || b.isPro || b.isAdmin) return null;
    return switch (n) {
      0 => 'No free designs left this month',
      1 => '1 free design left this month',
      _ => '$n free designs left this month',
    };
  }

  Widget _footer(DesignReport r, Uint8List? before, String? left) {
    // A report with a backend id is already in History.
    final saved = _saved || r.id != null;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(
            ForgeSpace.gutter, ForgeSpace.md, ForgeSpace.gutter, ForgeSpace.md),
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: ForgeColors.line))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_saveError != null) ...[
              Text(_saveError!,
                  style:
                      ForgeType.ui(fontSize: 13.5, color: ForgeColors.danger)),
              const SizedBox(height: ForgeSpace.sm),
            ],
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Share design',
                  onPressed: () => showShareDesignSheet(context,
                      report: r, before: before),
                  icon: const Icon(Icons.ios_share, size: 20),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(54, 54),
                    side: const BorderSide(color: ForgeColors.ink, width: 1.5),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ForgeButton(
                    label: saved ? 'Saved to history' : 'Save to history',
                    icon: saved
                        ? Icons.check_circle_outline
                        : Icons.bookmark_add_outlined,
                    loading: _saving,
                    onPressed: saved ? null : _save,
                  ),
                ),
              ],
            ),
            if (left != null) ...[
              const SizedBox(height: ForgeSpace.sm),
              Text(left, textAlign: TextAlign.center, style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Run 24 (AE): the picture failed. Says so, and whether the design counts;
/// offers one retry.
class _RenderFailedCard extends StatelessWidget {
  const _RenderFailedCard(
      {required this.retried, required this.refunded, required this.busy, this.onRetry});
  final bool retried;
  final bool refunded;
  final bool busy;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final body = !retried
        ? 'No design used yet. It counts once the picture works.'
        : refunded
            ? "This design won't count. Your plan and furniture are below."
            : 'Your plan and furniture are below.';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(ForgeSpace.lg),
      decoration: BoxDecoration(
        color: ForgeColors.forgeCream,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(children: [
        const Icon(Icons.hide_image_outlined, size: 30, color: ForgeColors.clay),
        const SizedBox(height: ForgeSpace.sm),
        Text(retried ? "The picture still didn't load" : "The room picture didn't load",
            textAlign: TextAlign.center,
            style: ForgeType.ui(fontSize: 18, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
        const SizedBox(height: 4),
        Text(body,
            textAlign: TextAlign.center,
            style: ForgeType.ui(fontSize: 15, height: 1.4, color: ForgeColors.inkSoft)),
        if (onRetry != null || busy) ...[
          const SizedBox(height: ForgeSpace.md),
          OutlinedButton.icon(
            onPressed: busy ? null : onRetry,
            icon: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh),
            label: Text(busy ? 'Drawing your room…' : 'Try again'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
        ],
      ]),
    );
  }
}

/// The render, whole; when there is an original photo, a Before/After switch
/// shows one or the other. Run 15 (farid 20 vs 30): a 50 % slider hid the
/// render's left half, so the user picked this over a slider.
class _BeforeAfter extends StatefulWidget {
  const _BeforeAfter(
      {required this.afterUrl,
      required this.before,
      required this.placeholder});
  final String afterUrl;
  final Uint8List? before;
  final List<Color> placeholder;

  @override
  State<_BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends State<_BeforeAfter> {
  bool _showBefore = false;
  // The render matches the photo's aspect, so frame both at it and the whole room shows.
  double _aspect = 350 / 320;

  @override
  void initState() {
    super.initState();
    final b = widget.before;
    if (b != null) {
      decodeImageFromList(b).then((img) {
        if (mounted) setState(() => _aspect = img.width / img.height);
        img.dispose();
      }, onError: (_) {});
    }
  }

  Widget _segment(String label, bool selected, bool before) => Semantics(
        button: true,
        selected: selected,
        excludeSemantics: true,
        label: label,
        onTap: () => setState(() => _showBefore = before),
        child: GestureDetector(
          onTap: () => setState(() => _showBefore = before),
          child: AnimatedContainer(
            duration: ForgeMotion.fast,
            height: 48, // run 16 (aminah): 36 dp was under the tap target
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: selected ? ForgeColors.forgeCream : Colors.transparent,
                borderRadius: BorderRadius.circular(999)),
            child: Text(label,
                style: ForgeType.ui(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? ForgeColors.ink : ForgeColors.forgeCream)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final after = CachedNetworkImage(
      imageUrl: widget.afterUrl,
      fit: BoxFit.cover,
      fadeInDuration: ForgeMotion.base,
      // X (run 17): bare stripes read as the finished render; dim them and say it's loading.
      placeholder: (_, __) => Stack(fit: StackFit.expand, children: [
        Opacity(
          opacity: 0.55,
          child: ChipStrip(
              colors: widget.placeholder,
              height: double.infinity,
              gap: 0,
              radius: 0),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
                color: ForgeColors.ink.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(999)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              // ponytail: static icon, not a spinner: an endless spinner never settles
              // the 23 widget tests that pumpAndSettle with an image that never loads.
              Icon(Icons.hourglass_top_rounded,
                  size: 16, color: ForgeColors.forgeCream),
              SizedBox(width: 8),
              Text('Loading picture…',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ForgeColors.forgeCream)),
            ]),
          ),
        ),
      ]),
      errorWidget: (_, __, ___) => const SizedBox.shrink(),
    );
    final before = widget.before;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: AspectRatio(
        aspectRatio: _aspect,
        child: before == null
            ? after
            : Stack(
                fit: StackFit.expand,
                children: [
                  _showBefore ? Image.memory(before, fit: BoxFit.cover) : after,
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                          color: ForgeColors.ink.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        _segment('Before', _showBefore, true),
                        _segment('After', !_showBefore, false),
                      ]),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Overlapping palette dots, as on Home. Shows at most 5; [total] is the whole
/// palette, so the label matches the Colours tab and the PDF (run 23).
/// A thin outline round each palette dot, so pale colours still show.
final _dotRing = [BoxShadow(color: ForgeColors.ink.withValues(alpha: 0.22), spreadRadius: 1)];

class _PaletteDots extends StatelessWidget {
  const _PaletteDots({required this.colors, required this.total});
  final List<Color> colors;
  final int total;

  @override
  Widget build(BuildContext context) {
    const size = 24.0, step = 17.0;
    return Semantics(
      label: 'Palette: $total colour${total == 1 ? '' : 's'}',
      child: SizedBox(
        width: size + (colors.length - 1) * step,
        height: size,
        child: Stack(
          children: [
            for (final (i, c) in colors.indexed)
              Positioned(
                left: i * step,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(color: ForgeColors.chalk, width: 2),
                      // Run 24: a light colour (#F1E8D8) vanished into the linen ground.
                      boxShadow: _dotRing),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ForgeSpace.md),
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        border: Border.all(color: ForgeColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: ForgeType.ui(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: ForgeColors.ink,
                    fontFeatures: ForgeType.tabular)),
          ),
        ],
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.selected, required this.onSelect});
  final _Tab selected;
  final ValueChanged<_Tab> onSelect;

  static const _labels = {
    _Tab.shop: 'Shop',
    _Tab.layout: 'Layout',
    _Tab.colours: 'Colours',
    _Tab.notes: 'Notes'
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        border: Border.all(color: ForgeColors.line),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final t in _Tab.values)
            Expanded(
              child: Semantics(
                selected: t == selected,
                button: true,
                child: Material(
                  color: t == selected ? ForgeColors.ink : Colors.transparent,
                  shape: const StadiumBorder(),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => onSelect(t),
                    child: SizedBox(
                      height: 48,
                      child: Center(
                        child: Text(
                          _labels[t]!,
                          style: ForgeType.ui(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t == selected
                                ? ForgeColors.forgeCream
                                : ForgeColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Splits the photo analysis into (label, lines) groups, in order. Lines like
/// "Fixed features: White skirting boards…" share the group "Fixed features";
/// a line with no label joins the group before it (or a group with no label).
@visibleForTesting
List<(String, List<String>)> groupAnalysis(String text) {
  final label = RegExp(r'^([A-Z][A-Za-z ,&/()-]{1,40}):\s*(.*)$');
  final groups = <(String, List<String>)>[];
  for (final raw in text.split('\n')) {
    final line = raw.trim().replaceFirst(RegExp(r'^[-*•]\s*'), '');
    if (line.isEmpty) continue;
    final m = label.firstMatch(line);
    final name = m?.group(1)?.trim();
    final body = m == null ? line : m.group(2)!.trim();
    if (name != null && (groups.isEmpty || groups.last.$1 != name)) {
      groups.add((name, []));
    } else if (groups.isEmpty) {
      groups.add(('', []));
    }
    if (body.isNotEmpty) groups.last.$2.add(body);
  }
  return groups.where((g) => g.$2.isNotEmpty).toList();
}

class _Title extends StatelessWidget {
  const _Title(this.title, {this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: ForgeSpace.xl, bottom: ForgeSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
              child: Text(title,
                  style: Theme.of(context).textTheme.headlineSmall)),
          if (trailing != null)
            Text(trailing!,
                style: ForgeType.ui(
                    fontSize: 14,
                    color: ForgeColors.inkSoft,
                    fontFeatures: ForgeType.tabular)),
        ],
      ),
    );
  }
}
