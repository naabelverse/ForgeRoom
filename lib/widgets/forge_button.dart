import 'package:flutter/material.dart';

import '../utils/forge_animations.dart';
import '../utils/theme.dart';

enum ForgeButtonStyle { filled, outline, ghost }

/// The one button family: solid ink (primary), paper with a hairline
/// (secondary), green text (tertiary). Presses scale to 0.97.
class ForgeButton extends StatelessWidget {
  const ForgeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = ForgeButtonStyle.filled,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final ForgeButtonStyle style;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || loading;
    final fg = style == ForgeButtonStyle.filled ? ForgeColors.forgeCream : ForgeColors.ink;
    final child = AnimatedSwitcher(
      duration: ForgeMotion.fast,
      child: loading
          ? SizedBox(
              key: const ValueKey('loading'),
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          : Row(
              key: const ValueKey('label'),
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ],
            ),
    );
    final action = isDisabled ? null : onPressed;

    final Widget button = switch (style) {
      ForgeButtonStyle.filled => FilledButton(onPressed: action, child: child),
      ForgeButtonStyle.outline => OutlinedButton(onPressed: action, child: child),
      ForgeButtonStyle.ghost => TextButton(onPressed: action, child: child),
    };

    return Pressable(
      enabled: !isDisabled,
      child: SizedBox(width: expand && style != ForgeButtonStyle.ghost ? double.infinity : null, child: button),
    );
  }
}
