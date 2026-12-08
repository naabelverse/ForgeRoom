import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/design_flow_provider.dart';
import '../services/event_log.dart';
import '../utils/shopping_list.dart';
import '../utils/price_format.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';
import '../widgets/forge_card.dart';

/// Every unbought and bought piece across all saved designs, grouped by design.
class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key, this.onStartDesign});

  /// Jumps to the Design tab after returning to the home screen.
  final VoidCallback? onStartDesign;

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  late bool _loading = context.read<DesignFlowProvider>().history.isEmpty;
  bool _showBought = false;

  @override
  void initState() {
    super.initState();
    EventLog.add('shopping_list_open');
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await context.read<DesignFlowProvider>().loadHistory();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggle(ShoppingPiece piece) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await context
        .read<DesignFlowProvider>()
        .setBought(piece.design, piece.index, !piece.product.bought);
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't save. Try again.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = buildShoppingList(context.watch<DesignFlowProvider>().history);
    final groups = _showBought ? list.bought : list.toBuy;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Shopping')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: ForgeColors.forgeAmber))
          : ListView(
              padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.sm, ForgeSpace.gutter, ForgeSpace.xxl),
              children: [
                Text('All my shopping', style: text.headlineLarge),
                const SizedBox(height: ForgeSpace.lg),
                Row(children: [
                  Expanded(child: _Tab('To buy · ${list.toBuyCount}', !_showBought, () => setState(() => _showBought = false))),
                  const SizedBox(width: ForgeSpace.sm),
                  Expanded(child: _Tab('Bought · ${list.boughtCount}', _showBought, () => setState(() => _showBought = true))),
                ]),
                const SizedBox(height: ForgeSpace.lg),
                if (groups.isEmpty)
                  _Empty(bought: _showBought, onStartDesign: widget.onStartDesign)
                else
                  for (final g in groups)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ForgeSpace.md),
                      child: _GroupCard(group: g, showToGo: !_showBought, onToggle: _toggle),
                    ),
                if (!_showBought && list.leftToSpend != null) ...[
                  const SizedBox(height: ForgeSpace.sm),
                  Row(children: [
                    Expanded(child: Text('Left to spend', style: text.titleMedium)),
                    Text(list.leftToSpend!, style: ForgeType.ui(fontSize: 20, fontWeight: FontWeight.w700, color: ForgeColors.green, fontFeatures: ForgeType.tabular)),
                  ]),
                ],
              ],
            ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(minimumSize: WidgetStateProperty.all(const Size(0, 44)));
    final child = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return MergeSemantics(child: Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: selected
          ? FilledButton(onPressed: onTap, style: style, child: child)
          : OutlinedButton(onPressed: onTap, style: style, child: child),
    ));
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.bought, this.onStartDesign});
  final bool bought;
  final VoidCallback? onStartDesign;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ForgeSpace.xl),
      child: Column(children: [
        Text(bought ? 'Nothing bought yet' : 'Nothing left to buy', style: Theme.of(context).textTheme.titleMedium),
        if (!bought) ...[
          const SizedBox(height: ForgeSpace.lg),
          ForgeButton(
            label: 'Start a design',
            expand: false,
            onPressed: () {
              Navigator.popUntil(context, (r) => r.isFirst);
              onStartDesign?.call();
            },
          ),
        ],
      ]),
    );
  }
}

class _Image extends StatelessWidget {
  const _Image(this.url, this.size);
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    const tile = ColoredBox(color: ForgeColors.chalk);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: url == null || url!.isEmpty
            ? tile
            : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: (_, __) => tile,
                errorWidget: (_, __, ___) => tile,
              ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group, required this.showToGo, required this.onToggle});
  final ShoppingGroup group;
  final bool showToGo;
  final void Function(ShoppingPiece) onToggle;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final subtitle = g.boughtCount == g.total
        ? 'All bought'
        : '${g.boughtCount} of ${g.total} bought${showToGo && g.toGo != null ? ' · ${g.toGo} to go' : ''}';
    final small = ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft);
    return ForgeCard(
      padding: const EdgeInsets.all(ForgeSpace.md),
      child: Column(children: [
        Row(children: [
          _Image(g.design.generatedImageUrl, 44),
          const SizedBox(width: ForgeSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.design.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ForgeType.ui(fontSize: 16, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
            ]),
          ),
        ]),
        for (final p in g.pieces)
          Padding(
            padding: const EdgeInsets.only(top: ForgeSpace.md),
            child: Row(children: [
              _Image(p.product.imageUrl, 40),
              const SizedBox(width: ForgeSpace.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.product.name, style: ForgeType.ui(fontSize: 14.5, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                  Text(p.product.price != null ? showPrice(p.product.price!) : 'Search on IKEA', style: small),
                ]),
              ),
              const SizedBox(width: ForgeSpace.sm),
              OutlinedButton(
                style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size(72, 44))),
                onPressed: () => onToggle(p),
                child: Text(
                  p.product.bought ? 'Undo' : 'Bought',
                  semanticsLabel: p.product.bought ? 'Undo bought, ${p.product.name}' : 'Mark ${p.product.name} bought',
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}
