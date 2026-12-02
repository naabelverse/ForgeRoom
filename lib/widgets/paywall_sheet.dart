import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/billing.dart';
import '../utils/theme.dart';
import 'forge_button.dart';

String _d(DateTime? d) => d == null ? '' : DateFormat('d MMM').format(d);

/// The one-line quota status under the Generate button. Empty = hide it.
String quotaLine(Billing b) {
  if (b.isAdmin || b.remaining == null) return '';
  if (b.isPro) {
    return b.isOut
        ? 'No designs left in this pass. Pro until ${_d(b.proUntil)}'
        : '${b.remaining} of ${b.quota} designs left · Pro until ${_d(b.proUntil)}';
  }
  return b.isOut
      ? 'No free designs left. Resets ${_d(b.resetsAt)}'
      : '${b.remaining} of ${b.quota} free designs left this month';
}

Future<void> showPaywall(BuildContext context, Billing billing) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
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
            : "You've used your ${b.quota} free designs this month";
    final line = ForgeType.ui(fontSize: 14.5, height: 1.4, color: ForgeColors.inkSoft);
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
            const SizedBox(height: 16),
            Text('ForgeRoom Pro', style: ForgeType.ui(fontSize: 16, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
            const SizedBox(height: 4),
            Text('RM${b.price} / 30 days', style: line),
            Text('· 25 designs', style: line),
            Text('· Pay once with FPX, no auto-renew', style: line),
            if (b.isPro) ...[
              const SizedBox(height: 8),
              Text('Starts today · your ${b.remaining} designs left carry over', style: line),
            ],
            const SizedBox(height: 18),
            if (!b.canBuy)
              Text(
                b.isPro ? "New passes aren't available right now. Your pass ends on ${_d(b.proUntil)}." : 'Pro is coming soon',
                style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w600, color: ForgeColors.ink),
              ),
            if (!b.isPro) ...[
              const SizedBox(height: 4),
              Text('Free designs reset ${_d(b.resetsAt)}', style: line),
            ],
            const SizedBox(height: 12),
            ForgeButton(label: 'Maybe later', style: ForgeButtonStyle.ghost, onPressed: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}
