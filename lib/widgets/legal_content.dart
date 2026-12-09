import 'package:flutter/material.dart';
import '../utils/theme.dart';

/// Single source of truth for ForgeRoom's Terms of Service and Privacy Policy.
///
/// Both the registration acceptance dialog and the read-only viewer opened from
/// the Profile screen render from the constants and widgets below, so the two
/// surfaces can never drift out of sync.

/// Which legal section a viewer should scroll to first.
enum LegalSection { terms, privacy }

/// When the legal copy was last revised. Shown as a quiet footer line.
const String legalLastUpdated = 'December 2026';

class LegalClause {
  const LegalClause({required this.lead, required this.body});
  final String lead;
  final String body;
}

const List<LegalClause> termsClauses = [
  LegalClause(
    lead: 'Lawful Use & Account Security',
    body:
        'You agree to use ForgeRoom only for lawful interior-design purposes and to keep your login credentials confidential. You are responsible for all activity that happens under your account.',
  ),
  LegalClause(
    lead: 'AI Suggestions, Not Advice',
    body:
        'AI renders are inspiration, not professional engineering. We do not warrant that suggestions are structurally feasible or compliant with local building codes. Consult a licensed designer or contractor before construction.',
  ),
  LegalClause(
    lead: 'Your Content & Licensing',
    body:
        'You confirm that you own the rights to any photo or text you upload, and grant ForgeRoom a non-exclusive license to process that content through third-party AI providers (such as OpenAI and Anthropic) for the service you requested.',
  ),
  LegalClause(
    lead: 'ForgeRoom Pro',
    body:
        'ForgeRoom Pro costs RM 9.90 for 30 days and gives you 25 designs. You pay once by FPX and it does not renew by itself. If you buy again before your pass ends, the new 30-day pass starts that day and your unused designs carry over. Free accounts get 2 designs each calendar month (Malaysia time). Refunds: a pass cannot be refunded once you have made a design with it. We refund the full RM 9.90 if you were charged twice, if you paid but Pro did not turn on, or if a fault on our side stopped you using an unused pass. Ask within 7 days of paying, from Profile › Request a refund or support@naabel.com, with your order number. If you agree, we can give extra designs instead. Refunds go back to the bank account you paid from within 14 working days.',
  ),
  LegalClause(
    lead: 'Subscriptions & Termination',
    body:
        'Free accounts get a monthly allowance of designs, and ForgeRoom Pro is a paid pass (see above). We may suspend or terminate accounts that violate these terms, attempt to reverse-engineer the service, or abuse its usage limits.',
  ),
  LegalClause(
    lead: 'Liability Limits',
    body:
        'ForgeRoom is provided on an "as is" basis. To the maximum extent permitted by law, we are not liable for indirect or consequential losses, and our total liability for any claim arising from your use is limited to the amount you paid us in the 12 months before the claim (if any).',
  ),
];

const List<LegalClause> privacyClauses = [
  LegalClause(
    lead: 'What We Collect',
    body:
        'Account info (name, email, a hashed password if you set one, and your Google profile photo if you sign in with Google), the design details you enter, the plans and room images we generate for you, any ratings, feedback and support messages you send us, and basic usage data needed to keep the service reliable. If you save a design, your original room photo is stored with it so you can compare before and after. Only you can see it, and it is deleted when you delete the design or your account. We also record app activity: which features you use (such as PDF downloads, shares and shop links), your device type and app version, and error reports. We keep it for 90 days to support and improve the app.',
  ),
  LegalClause(
    lead: 'How We Use It',
    body:
        'To operate the service, secure your account, and improve quality. We do not sell your personal information. Aggregate, anonymized usage may be used to evaluate model performance.',
  ),
  LegalClause(
    lead: 'Sharing with Service Providers',
    body:
        'Your photo and design details are sent to our AI providers, Anthropic (room analysis and plan) and OpenAI (room render), only to fulfil your request. They process it under their own API terms, which do not use it to train their models by default. We also rely on Google (sign-in), Resend (account and support emails), and Railway and MongoDB Atlas (hosting and storage) to run the service.',
  ),
  LegalClause(
    lead: 'Payments',
    body:
        'Payments are handled by Bayarcash. We send it your name and email for FPX payments. Bayarcash handles your bank details, and ForgeRoom never sees them.',
  ),
  LegalClause(
    lead: 'Your Controls',
    body:
        'You can delete individual designs from your History at any time, or delete your account together with all its designs, images, feedback and support messages from Profile → Delete account. Payment records are kept after deletion, unlinked from your account. Basic usage logs (no photos or design content) may be kept for cost and reliability tracking. To get a copy of your data, email us.',
  ),
  LegalClause(
    lead: 'Contact',
    body:
        'For privacy questions or data requests, email support@naabel.com. By creating an account or continuing with Google, you confirm you have read and agree to both sections.',
  ),
];

/// The Terms + Privacy section cards plus a "last updated" line, with no
/// surrounding scroll view of its own. Callers wrap this in their own
/// scrollable so they can own the scroll controller (registration gates the
/// "I Agree" button on reaching the bottom; the profile viewer scrolls to a
/// focused section).
///
/// [termsKey] / [privacyKey] mark each section so callers can scroll one into
/// view with [Scrollable.ensureVisible].
class LegalContent extends StatelessWidget {
  const LegalContent({super.key, this.termsKey, this.privacyKey});

  final Key? termsKey;
  final Key? privacyKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox.shrink(key: termsKey),
        const LegalSectionCard(
          icon: Icons.gavel_rounded,
          title: 'Terms of Service',
          tagline: 'How you and ForgeRoom agree to interact.',
          items: termsClauses,
        ),
        const SizedBox(height: 18),
        const _OrnamentDivider(),
        const SizedBox(height: 18),
        SizedBox.shrink(key: privacyKey),
        const LegalSectionCard(
          icon: Icons.lock_outline_rounded,
          title: 'Privacy Policy',
          tagline: 'What we collect and how we protect it.',
          items: privacyClauses,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Icon(
              Icons.history_toggle_off_rounded,
              size: 13,
              color: ForgeColors.forgeSlate.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 6),
            Text(
              'Last updated · $legalLastUpdated',
              style: ForgeType.ui(
                color: ForgeColors.forgeSlate.withValues(alpha: 0.75),
                fontSize: 11,

              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Opens the Terms of Service and Privacy Policy as a read-only dialog,
/// scrolled to the requested [focus] section. Used from the Profile screen,
/// where the user has already accepted and just wants to re-read the terms.
Future<void> showLegalViewer(
  BuildContext context, {
  LegalSection focus = LegalSection.terms,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _LegalViewerDialog(focus: focus),
  );
}

class _LegalViewerDialog extends StatefulWidget {
  const _LegalViewerDialog({required this.focus});
  final LegalSection focus;

  @override
  State<_LegalViewerDialog> createState() => _LegalViewerDialogState();
}

class _LegalViewerDialogState extends State<_LegalViewerDialog> {
  final _scroll = ScrollController();
  final _termsKey = GlobalKey();
  final _privacyKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key =
          widget.focus == LegalSection.privacy ? _privacyKey : _termsKey;
      final ctx = key.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 280),
          alignment: 0.0,
        );
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final maxWidth = size.width > 560 ? 520.0 : size.width - 32;
    final maxHeight = size.height * 0.85;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ForgeRadius.card)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            const Divider(height: 1),
            Flexible(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                  child: LegalContent(
                    termsKey: _termsKey,
                    privacyKey: _privacyKey,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 18, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: ForgeColors.forgeAmber,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Terms & Privacy',
                  style: ForgeType.display(
                    color: ForgeColors.forgeBlack,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'The terms and privacy policy you agreed to when you joined.',
                  style: ForgeType.ui(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: ForgeColors.forgeAmber,
            foregroundColor: ForgeColors.forgeCream,
            padding: const EdgeInsets.symmetric(vertical: 14),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'Done',
            style: ForgeType.ui(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }
}

/// One legal section ("Terms of Service" / "Privacy Policy") rendered as a warm
/// card: an icon header with a tagline, then numbered clauses.
class LegalSectionCard extends StatelessWidget {
  const LegalSectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.tagline,
    required this.items,
  });

  final IconData icon;
  final String title;
  final String tagline;
  final List<LegalClause> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ForgeColors.chalk,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(
          color: ForgeColors.forgeBorder.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: ForgeColors.forgeRust,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: ForgeType.display(
                          color: ForgeColors.forgeBlack,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tagline,
                        style: ForgeType.display(
                          color: ForgeColors.forgeSlate,
                          fontSize: 11.5,

                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            height: 1,
            color: ForgeColors.forgeBorder.withValues(alpha: 0.45),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  _ClauseItem(index: i + 1, clause: items[i]),
                  if (i != items.length - 1) const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClauseItem extends StatelessWidget {
  const _ClauseItem({required this.index, required this.clause});
  final int index;
  final LegalClause clause;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.55),
              width: 1.2,
            ),
          ),
          child: Text(
            '$index',
            style: ForgeType.ui(
              color: ForgeColors.forgeRust,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  clause.lead,
                  style: ForgeType.ui(
                    color: ForgeColors.forgeBlack,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                clause.body,
                style: ForgeType.ui(
                  color: ForgeColors.forgeBlack.withValues(alpha: 0.78),
                  fontSize: 12.5,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrnamentDivider extends StatelessWidget {
  const _OrnamentDivider();
  @override
  Widget build(BuildContext context) {
    return const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider());
  }
}
