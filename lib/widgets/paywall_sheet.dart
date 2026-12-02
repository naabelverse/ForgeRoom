import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/billing.dart';
import '../utils/theme.dart';
import 'forge_button.dart';

String _d(DateTime? d) => d == null ? '' : DateFormat('d MMM').format(d);

/// Light clay that reads on the dark ticket.
const _ticketAccent = Color(0xFFE8A27F);

/// The line under the Generate button, only when it adds something the
/// [QuotaPill] can't say. Empty = hide it.
String quotaLine(Billing b) {
  if (b.isAdmin || b.remaining == null) return '';
  if (b.isOut) {
    return b.isPro
        ? 'No designs left in this pass. Pro until ${_d(b.proUntil)}'
        : 'No free designs left. Resets ${_d(b.resetsAt)}';
  }
  if (b.remaining == 1) {
    return b.isPro ? 'Uses your last design in this pass' : 'Uses your last free design this month';
  }
  return '';
}

/// Header pill on the Generate screen: dots for the free plan, a count for Pro.
class QuotaPill extends StatelessWidget {
  const QuotaPill(this.b, {super.key});
  final Billing b;

  @override
  Widget build(BuildContext context) {
    if (b.isAdmin || b.remaining == null || b.quota == null) return const SizedBox.shrink();
    final dots = !b.isPro && b.quota! <= 5;
    return Semantics(
      container: true, // its own node, not merged into the page header
      button: true,
      label: '${b.remaining} ${b.isPro ? 'Pro' : 'free'} designs left. See plans',
      excludeSemantics: true, // drops the InkWell's tap action, so give it here
      onTap: () => showPaywall(context, b),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => showPaywall(context, b),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: ForgeColors.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ForgeColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (dots)
              for (var i = 0; i < b.quota!; i++)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < b.remaining! ? ForgeColors.clay : null,
                    border: Border.all(color: ForgeColors.clay, width: 1.5),
                  ),
                )
            else
              Text('PRO · ', style: ForgeType.ui(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: ForgeColors.clay)),
            const SizedBox(width: 3),
            Text('${b.remaining} left', style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
          ]),
        ),
      ),
    );
  }
}

/// Dark "pass" card with a perforated tear line between [top] and [footer].
/// [notchColor] must match whatever is behind the card.
class PassTicket extends StatelessWidget {
  const PassTicket({super.key, required this.top, required this.footer, required this.notchColor});
  final Widget top;
  final String footer;
  final Color notchColor;

  static Widget eyebrow(String text) =>
      Text(text, style: ForgeType.ui(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.6, color: _ticketAccent));

  static TextStyle soft([double size = 14]) =>
      ForgeType.ui(fontSize: size, height: 1.45, color: ForgeColors.forgeCream.withValues(alpha: 0.85));

  static const accent = _ticketAccent;

  @override
  Widget build(BuildContext context) {
    Widget notch() => Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: notchColor, shape: BoxShape.circle),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(ForgeRadius.card),
      child: ColoredBox(
        color: ForgeColors.ink,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 16), child: top),
          SizedBox(
            height: 22,
            child: Row(children: [
              Transform.translate(offset: const Offset(-11, 0), child: notch()),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, c) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(
                      (c.maxWidth / 10).floor(),
                      (_) => Container(width: 5, height: 2, color: ForgeColors.forgeCream.withValues(alpha: 0.25)),
                    ),
                  ),
                ),
              ),
              Transform.translate(offset: const Offset(11, 0), child: notch()),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Text(footer, style: soft()),
          ),
        ]),
      ),
    );
  }
}

Future<void> showPaywall(BuildContext context, Billing billing) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: ForgeColors.paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (ctx) => _Paywall(billing),
  );
}

class _Paywall extends StatelessWidget {
  const _Paywall(this.b);
  final Billing b;

  @override
  Widget build(BuildContext context) {
    final title = !b.isOut
        ? 'ForgeRoom Pro'
        : b.isPro
            ? "You've used all ${b.quota} designs in this pass"
            : 'Out of free designs until ${_d(b.resetsAt)}';
    final footer = b.isPro
        ? 'Starts today. Your ${b.remaining} designs left carry over. One payment with FPX, no auto-renew.'
        : 'One payment with FPX. No auto-renew. Unused designs carry over to your next pass.';
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(color: ForgeColors.forgeBorder, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 18),
            Text(title, style: ForgeType.display(fontSize: 22, fontWeight: FontWeight.w400, letterSpacing: -0.3, color: ForgeColors.forgeBlack)),
            if (!b.isPro && !b.isOut) ...[
              const SizedBox(height: 6),
              Text('Free designs reset ${_d(b.resetsAt)}', style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.inkSoft)),
            ],
            const SizedBox(height: 16),
            PassTicket(
              notchColor: ForgeColors.paper,
              footer: footer,
              top: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    PassTicket.eyebrow('PRO PASS'),
                    const SizedBox(height: 6),
                    Text('RM${b.price}', style: ForgeType.display(fontSize: 34, color: ForgeColors.forgeCream)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('30 days', style: PassTicket.soft()),
                  Text('25 designs', style: PassTicket.soft()),
                ]),
              ]),
            ),
            const SizedBox(height: 18),
            if (!b.canBuy)
              Text(
                b.isPro ? "New passes aren't available right now. Your pass ends on ${_d(b.proUntil)}." : 'Pro is coming soon',
                textAlign: TextAlign.center,
                style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w600, color: ForgeColors.ink),
              ),
            const SizedBox(height: 12),
            ForgeButton(label: 'Maybe later', style: ForgeButtonStyle.ghost, onPressed: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}
