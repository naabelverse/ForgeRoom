import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/billing.dart';
import '../providers/design_flow_provider.dart';
import '../services/event_log.dart';
import '../utils/theme.dart';
import 'forge_button.dart';

String _d(DateTime? d) => d == null ? '' : DateFormat('d MMM').format(d);

/// Pro ticket: burgundy with a pale gold accent (design II, "velvet").
const _ticketAccent = Color(0xFFE2C48E);
const _ticketGround = Color(0xFF4A1D14);
const _ticketGlow = Color(0xFF673B2C); // 16% warm light over the ground

/// The line under the Generate button, only when it adds something the
/// [QuotaPill] can't say. Empty = hide it.
String quotaLine(Billing b) {
  if (b.isAdmin || b.remaining == null) return '';
  if (b.isOut) {
    return b.isPro
        ? 'No designs left in this pass.\nRenew your pass to keep designing.'
        : 'No free designs left. ${_more(b)} on ${_d(b.resetsAt)}.';
  }
  if (b.remaining == 1) {
    return b.isPro ? 'Uses your last design in this pass' : 'Uses your last free design this month';
  }
  return '';
}

// AS (runs 9, 17, 18, 23): every reset line gives the date and, where there
// is room, the monthly rule, so "1 Jan" and "the 1st" never read as two rules.
String _more(Billing b) => b.planQuota == null ? 'More' : 'Next ${b.planQuota}';

/// Header pill on the Generate screen: dots for the free plan, a count for Pro.
class QuotaPill extends StatelessWidget {
  const QuotaPill(this.b, {super.key});
  final Billing b;

  @override
  Widget build(BuildContext context) {
    if (b.isAdmin || b.remaining == null || b.quota == null) return const SizedBox.shrink();
    final dots = !b.isPro && b.quota! <= 5;
    final out = b.isOut; // clay edge and count, so 0 left reads as a warning
    return Semantics(
      container: true, // its own node, not merged into the page header
      button: true,
      label: '${b.remaining} ${b.isPro ? 'Pro' : 'free'} design${b.remaining == 1 ? '' : 's'} left. See plans',
      excludeSemantics: true, // drops the InkWell's tap action, so give it here
      onTap: () => showPaywall(context, b),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => showPaywall(context, b),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: ForgeColors.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: out ? ForgeColors.clay : ForgeColors.line, width: out ? 1.5 : 1),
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
            else if (b.isPro)
              Text('PRO · ', style: ForgeType.ui(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: ForgeColors.clay)),
            const SizedBox(width: 3),
            Text('${b.remaining} left',
                style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: out ? ForgeColors.clay : ForgeColors.ink)),
          ]),
        ),
      ),
    );
  }
}

/// Stands in for the [QuotaPill] when the plan could not be loaded.
class QuotaRetryPill extends StatelessWidget {
  const QuotaRetryPill({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: "Couldn't load your plan. Try again",
      excludeSemantics: true,
      onTap: onRetry,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onRetry,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: ForgeColors.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ForgeColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.refresh_rounded, size: 16, color: ForgeColors.inkSoft),
            const SizedBox(width: 6),
            Text('Plan · Retry', style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.inkSoft)),
          ]),
        ),
      ),
    );
  }
}

/// "Pass" card with a perforated tear line between [top] and [footer].
/// Pro is burgundy and gold; [plain] is the quiet paper one for the Free plan.
/// [notchColor] must match whatever is behind the card.
class PassTicket extends StatelessWidget {
  const PassTicket({
    super.key,
    required this.top,
    required this.footer,
    required this.notchColor,
    this.footerEnd,
    this.plain = false,
  });
  final Widget top;
  final String footer;
  final String? footerEnd; // small serif mark at the footer's right
  final Color notchColor;
  final bool plain;

  static Widget eyebrow(String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.star_outline_rounded, size: 15, color: _ticketAccent),
        const SizedBox(width: 5),
        Text(text, style: ForgeType.ui(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 2, color: _ticketAccent)),
      ]);

  static TextStyle soft([double size = 14]) =>
      ForgeType.ui(fontSize: size, height: 1.45, color: ForgeColors.forgeCream.withValues(alpha: 0.88));

  static const accent = _ticketAccent;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ForgeRadius.card);
    final edge = plain ? Border.all(color: ForgeColors.line) : null;
    final dash = plain ? ForgeColors.line : _ticketAccent.withValues(alpha: 0.4);
    final footStyle = plain ? ForgeType.ui(fontSize: 13, height: 1.45, color: ForgeColors.inkSoft) : soft();
    Widget notch() => Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: notchColor, shape: BoxShape.circle, border: edge),
        );
    return Container(
      decoration: BoxDecoration(
        color: plain ? ForgeColors.paper : null,
        gradient: plain
            ? null
            : const RadialGradient(
                center: Alignment(0.7, -1),
                radius: 1.6,
                stops: [0, 0.55],
                colors: [_ticketGlow, _ticketGround],
              ),
        border: edge,
        borderRadius: radius,
        boxShadow: plain ? null : const [BoxShadow(color: Color(0x4D4A1D14), blurRadius: 28, offset: Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: radius,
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
                      (_) => Container(width: 5, height: plain ? 1 : 2, color: dash),
                    ),
                  ),
                ),
              ),
              Transform.translate(offset: const Offset(11, 0), child: notch()),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(footer, style: footStyle)),
              if (footerEnd != null)
                Text(footerEnd!, style: ForgeType.display(fontSize: 14, color: _ticketAccent)),
            ]),
          ),
        ]),
      ),
    );
  }
}

Future<void> showPaywall(BuildContext context, Billing billing) {
  EventLog.add('paywall_open');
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

class _Paywall extends StatefulWidget {
  const _Paywall(this.b);
  final Billing b;

  @override
  State<_Paywall> createState() => _PaywallState();
}

class _PaywallState extends State<_Paywall> {
  bool _busy = false;

  Future<void> _buy() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await context.read<DesignFlowProvider>().startCheckout();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final title = !b.isOut
        ? 'ForgeRoom Pro'
        : b.isPro
            ? "You've used all ${b.quota} designs in this pass"
            : 'No free designs left';
    final left = b.remaining ?? 0;
    final carry = switch (left) {
      0 => '',
      1 => ' Your 1 design left carries over.',
      _ => ' Your $left designs left carry over.',
    };
    final footer = b.isPro
        ? 'Starts today.$carry One payment with FPX, no auto-renew.'
        : 'One payment with FPX, no auto-renew. Buy again before it ends to keep your unused designs.';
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
            if (!b.isPro && b.resetsAt != null) ...[
              const SizedBox(height: 6),
              // Every Free user resets together at KL midnight on the 1st (freeWindow in backend/utils/billing.js).
              Text('${_more(b)} free designs on ${_d(b.resetsAt)}, and on the 1st of every month.',
                  style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.inkSoft)),
            ],
            if (b.isPro && b.proUntil != null) ...[
              const SizedBox(height: 6),
              Text('Your pass ends ${_d(b.proUntil)}', style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.inkSoft)),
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
                    Text('RM ${b.price}', style: ForgeType.display(fontSize: 34, color: ForgeColors.forgeCream)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('30 days', style: PassTicket.soft()),
                  Text('25 designs', style: PassTicket.soft()),
                ]),
              ]),
            ),
            const SizedBox(height: 18),
            if (b.canBuy)
              ForgeButton(label: b.isPro ? 'Buy another pass' : 'Get the pass', loading: _busy, onPressed: _buy),
            if (!b.canBuy)
              Text(
                b.isPro ? "New passes aren't available right now." : 'Pro is coming soon', // end date is in the subtitle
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
