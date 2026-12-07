import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/design_report.dart';
import '../models/furniture_product.dart';
import '../providers/design_flow_provider.dart';
import '../utils/price_format.dart';
import '../utils/theme.dart';
import 'forge_button.dart';
import 'paywall_sheet.dart';

/// Lets the user swap piece [index] of [report] for one of its alternatives,
/// with or without re-rendering the room picture.
Future<void> showSwapSheet(BuildContext context,
    {required DesignReport report, required int index}) {
  final flow = context.read<DesignFlowProvider>();
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: ForgeColors.paper,
    isScrollControlled: true,
    // Barrier taps go through PopScope and drags through the sheet's own
    // GestureDetector; both are blocked while a swap is running.
    isDismissible: true,
    enableDrag: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (ctx) => _SwapSheet(
        flow: flow, messenger: messenger, report: report, index: index, paywallContext: context),
  );
}

class _SwapSheet extends StatefulWidget {
  const _SwapSheet({
    required this.flow,
    required this.messenger,
    required this.report,
    required this.index,
    required this.paywallContext,
  });
  final DesignFlowProvider flow;
  final ScaffoldMessengerState messenger;
  final DesignReport report;
  final int index;
  final BuildContext paywallContext;

  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  int? _picked;
  bool? _rerendering; // null = idle

  FurnitureProduct get _piece => widget.report.furniture[widget.index];

  String? _diff(FurnitureProduct alt) {
    final a = parsePrice(alt.price), b = parsePrice(_piece.price);
    if (a == null || b == null) return null;
    final d = a - b;
    return '${d < 0 ? '−' : '+'}${formatRm(d.abs())}';
  }

  Future<void> _run(bool rerender) async {
    setState(() => _rerendering = rerender);
    final result = await widget.flow
        .swapPiece(widget.report, widget.index, _picked!, rerender: rerender);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (result == SwapResult.quotaExceeded) {
      final b = widget.flow.billingState;
      if (b != null && widget.paywallContext.mounted) {
        showPaywall(widget.paywallContext, b);
      }
      return;
    }
    widget.messenger.showSnackBar(SnackBar(
        content: Text(switch (result) {
      SwapResult.swapped => 'Swapped.',
      SwapResult.rerendered => 'Swapped and re-rendered.',
      SwapResult.renderNotSaved => 'Swapped, but the new render could not be saved.',
      SwapResult.renderFailed => 'Swapped. The new render failed, so no design was used.',
      _ => 'Could not swap. Try again.',
    })));
  }

  @override
  Widget build(BuildContext context) {
    final busy = _rerendering != null;
    return PopScope(
      canPop: !busy,
      // A drag-to-dismiss pops the route directly, past PopScope: while busy,
      // this inner drag recognizer wins the gesture so the sheet stays put.
      child: GestureDetector(
      onVerticalDragStart: busy ? (_) {} : null,
      onVerticalDragUpdate: busy ? (_) {} : null,
      onVerticalDragEnd: busy ? (_) {} : null,
      child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ForgeSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Swap the ${_piece.name}', style: ForgeType.display(fontSize: 22, color: ForgeColors.ink)),
            const SizedBox(height: ForgeSpace.md),
            if (busy)
              Row(children: [
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: ForgeSpace.sm),
                if (_rerendering!) const Expanded(child: Text('Re-rendering… about 40 seconds')),
              ])
            else ...[
              for (var i = 0; i < _piece.alternatives.length; i++)
                _AltTile(
                  alt: _piece.alternatives[i],
                  diff: _diff(_piece.alternatives[i]),
                  selected: _picked == i,
                  onTap: () => setState(() => _picked = i),
                ),
              if (_picked != null) ...[
                const SizedBox(height: ForgeSpace.sm),
                ForgeButton(label: 'Swap only · free', style: ForgeButtonStyle.outline, onPressed: () => _run(false)),
                const SizedBox(height: ForgeSpace.sm),
                ForgeButton(label: 'Swap and re-render · uses 1 design', onPressed: () => _run(true)),
              ],
            ],
          ],
        ),
      ),
    )));
  }
}

class _AltTile extends StatelessWidget {
  const _AltTile({required this.alt, required this.diff, required this.selected, required this.onTap});
  final FurnitureProduct alt;
  final String? diff;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final img = alt.imageUrl;
    return ListTile(
      selected: selected,
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 56,
          height: 56,
          child: img != null && img.isNotEmpty
              ? CachedNetworkImage(imageUrl: img, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.chair_outlined))
              : const Icon(Icons.chair_outlined),
        ),
      ),
      title: Text(alt.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text([if (alt.price != null) showPrice(alt.price!), if (diff != null) diff!].join(' · ')),
      trailing: selected ? const Icon(Icons.check_circle, color: ForgeColors.green) : null,
    );
  }
}
