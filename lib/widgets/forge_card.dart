import 'package:flutter/material.dart';

import '../utils/forge_animations.dart';
import '../utils/theme.dart';

/// Paper on chalk with one hairline. No shadow: depth comes from the ground
/// change, so cards never nest inside cards.
class ForgeCard extends StatelessWidget {
  const ForgeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ForgeSpace.lg),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return card;
    return Semantics(button: true, child: Pressable(onTap: onTap, scale: 0.985, child: card));
  }
}
