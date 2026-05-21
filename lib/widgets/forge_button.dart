import 'package:flutter/material.dart';
import '../utils/theme.dart';

enum ForgeButtonStyle { filled, outline, ghost }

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
    final child = loading
        ? const SizedBox(
            width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: ForgeColors.forgeCream),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
              Text(label),
            ],
          );

    switch (style) {
      case ForgeButtonStyle.filled:
        return SizedBox(
          width: expand ? double.infinity : null,
          child: ElevatedButton(onPressed: isDisabled ? null : onPressed, child: child),
        );
      case ForgeButtonStyle.outline:
        return SizedBox(
          width: expand ? double.infinity : null,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ForgeColors.forgeBlack,
              side: const BorderSide(color: ForgeColors.forgeBlack),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: isDisabled ? null : onPressed,
            child: child,
          ),
        );
      case ForgeButtonStyle.ghost:
        return TextButton(
          style: TextButton.styleFrom(foregroundColor: ForgeColors.forgeBlack),
          onPressed: isDisabled ? null : onPressed,
          child: child,
        );
    }
  }
}