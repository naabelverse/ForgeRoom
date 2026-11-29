import 'package:flutter/material.dart';

import '../../utils/forge_animations.dart';
import '../../utils/theme.dart';

/// State colours, used only where they mean something.
class AdminTones {
  AdminTones._();
  static const warningBg = Color(0xFFFBEBD3);
  static const warningFg = Color(0xFF7A4E08);
  static const criticalBg = Color(0xFFF6DCD8);
  static const criticalFg = Color(0xFF8F1C12);
  static const okBg = Color(0xFFE4E8D6);
  static const okFg = Color(0xFF3F4A26);
}

/// Admin press feedback: 0.97 over 160 ms (the app's own buttons use 120 ms).
const adminPress = Duration(milliseconds: 160);

enum PillStyle { primary, outline, danger }

/// The console's button: a 44 px pill, clay for the primary action.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = PillStyle.primary,
    this.icon,
    this.busy = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillStyle style;
  final IconData? icon;
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final (bg, fg, border) = switch (style) {
      PillStyle.primary => (ForgeColors.clay, ForgeColors.forgeCream, ForgeColors.clay),
      PillStyle.outline => (ForgeColors.paper, ForgeColors.ink, ForgeColors.line),
      PillStyle.danger => (ForgeColors.paper, AdminTones.criticalFg, AdminTones.criticalBg),
    };
    final content = busy
        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 8)],
              Text(label, style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: fg)),
            ],
          );
    return Semantics(
      button: true,
      enabled: enabled,
      child: Pressable(
        enabled: enabled,
        duration: adminPress,
        onTap: enabled ? onPressed : null,
        child: Opacity(
          opacity: enabled || busy ? 1 : 0.45,
          child: Container(
            height: 44,
            width: expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// A labelled text field on paper with a hairline border.
class AdminField extends StatelessWidget {
  const AdminField({
    super.key,
    required this.controller,
    required this.label,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.maxLines = 1,
    this.maxLength,
    this.hint,
    this.prefixIcon,
  });

  final TextEditingController controller;
  final String label;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final int? maxLength;
  final String? hint;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(ForgeRadius.control), borderSide: BorderSide(color: c));
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      maxLines: maxLines,
      maxLength: maxLength,
      style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.ink),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 18, color: ForgeColors.inkSoft),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.55),
        labelStyle: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        enabledBorder: border(ForgeColors.line),
        focusedBorder: border(ForgeColors.clay),
      ),
    );
  }
}
