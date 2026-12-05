import 'package:flutter/material.dart';

import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// First screen for signed-out visitors. The visual is the product's own
/// mechanism as a paint sample card: a real room, and the palette ForgeRoom
/// pulls out of it.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.lg, ForgeSpace.gutter, ForgeSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ForgeRoom', style: ForgeType.display(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: ForgeColors.ink)),
              const SizedBox(height: ForgeSpace.xl),
              Text('Photograph a room.\nShop the redesign.', style: text.displayMedium),
              const SizedBox(height: ForgeSpace.md),
              Text(
                'ForgeRoom reads your photo, suggests a style that suits it, and lists real IKEA pieces to make it happen.',
                style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft),
              ),
              // The card takes the room left over; on a small phone with large
              // text there is too little for a useful photo, so it and its
              // spacing step aside and the buttons stay on screen.
              // ponytail: text + buttons alone taller than the screen (font ≥ ~1.6 on 568 dp) still overflow; make the column scroll then.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => box.maxHeight < 200
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.symmetric(vertical: ForgeSpace.xl),
                          child: ForgeAnimations.fadeInUp(const _SampleCard()),
                        ),
                ),
              ),
              ForgeButton(
                label: 'Create an account',
                onPressed: () => Navigator.push(context, ForgeAnimations.fadeThrough(const RegisterScreen())),
              ),
              const SizedBox(height: ForgeSpace.sm),
              ForgeButton(
                label: 'Log in',
                style: ForgeButtonStyle.outline,
                onPressed: () => Navigator.push(context, ForgeAnimations.fadeThrough(const LoginScreen())),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A room photo mounted on a paper card with the colours sampled from it,
/// the way a paint chip card pairs a swatch with its name.
class _SampleCard extends StatelessWidget {
  const _SampleCard();

  static const _chips = [
    (Color(0xFFE7DED2), 'Plaster'),
    (Color(0xFFC9A04A), 'Rattan'),
    (Color(0xFFD0642E), 'Rust'),
    (Color(0xFF2F5A3B), 'Banana leaf'),
    (Color(0xFF2B2B2A), 'Rug ink'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ForgeSpace.sm),
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ForgeRadius.control - 2),
              child: Image.asset(
                'assets/images/hero_collage_2.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.35),
                semanticLabel: 'A living room with an orange armchair, rattan sideboard and plants',
              ),
            ),
          ),
          const SizedBox(height: ForgeSpace.sm),
          SizedBox(
            height: 30,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, c) in _chips.indexed) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Tooltip(
                      message: c.$2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: c.$1, borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ForgeSpace.xs, ForgeSpace.sm + 2, ForgeSpace.xs, ForgeSpace.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text('Mid-Century Modern', style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
                ),
                Text('5 colours from this room', style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
