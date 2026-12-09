import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/design_report.dart';
import '../../utils/forge_animations.dart';
import '../../utils/theme.dart';

/// A decoded JSON object from the admin API.
typedef Json = Map<String, dynamic>;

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

enum PillStyle { primary, outline, danger, destructive }

/// The console's button: a 44 px pill, clay for the primary action.
class PillButton extends StatefulWidget {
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
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _focusRing = false;

  @override
  Widget build(BuildContext context) {
    final PillButton(:label, :onPressed, :style, :icon, :busy, :expand) = widget;
    final enabled = onPressed != null && !busy;
    // ring: keyboard focus only (never after a mouse click); ink on filled pills, clay on outline ones.
    final (bg, fg, border, ring) = switch (style) {
      PillStyle.primary => (ForgeColors.clay, ForgeColors.forgeCream, ForgeColors.clay, ForgeColors.ink),
      PillStyle.outline => (ForgeColors.paper, ForgeColors.ink, ForgeColors.line, ForgeColors.clay),
      PillStyle.danger => (ForgeColors.paper, AdminTones.criticalFg, AdminTones.criticalBg, ForgeColors.clay),
      PillStyle.destructive => (AdminTones.criticalFg, ForgeColors.forgeCream, AdminTones.criticalFg, ForgeColors.ink),
    };
    void press() => onPressed?.call();
    // A min-size Row in both states: it loosens the 44 px height for the spinner and
    // keeps the pill as wide as its label unless [expand].
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: busy
          ? [SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))]
          : [
              if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 8)],
              Text(label, style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: fg)),
            ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (v) => setState(() => _focusRing = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => press()),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => press()),
        },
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
              // An aligned Container fills loose width, so a plain pill grew full-width in a
              // dialog's OverflowBar (Cancel then stacked above Grant) and in header Wraps.
              alignment: expand ? Alignment.center : null,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: border),
                // A crisp 2 px ring (no blur), so focus doesn't shift the layout.
                boxShadow: _focusRing && enabled ? [BoxShadow(color: ring, spreadRadius: 2)] : null,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

enum ChipTone { ok, warning, critical, neutral }

/// A small rounded status label (Critical, Rendered, Suspended, ...).
class StateChip extends StatelessWidget {
  const StateChip(this.label, this.tone, {super.key});
  final String label;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      ChipTone.ok => (AdminTones.okBg, AdminTones.okFg),
      ChipTone.warning => (AdminTones.warningBg, AdminTones.warningFg),
      ChipTone.critical => (AdminTones.criticalBg, AdminTones.criticalFg),
      ChipTone.neutral => (ForgeColors.chalk, ForgeColors.inkSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: ForgeType.ui(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// A design's real colour palette as a strip of chips.
class PaletteStrip extends StatelessWidget {
  const PaletteStrip(this.colors, {super.key, this.width = 90, this.height = 18});
  final List<Color> colors;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: ForgeColors.line),
        color: ForgeColors.chalk,
      ),
      clipBehavior: Clip.antiAlias,
      // stretch: a childless ColoredBox is 0 px tall under a Row's loose height, so nothing showed.
      child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final c in colors.take(5)) Expanded(child: ColoredBox(color: c))]),
    );
  }
}

/// `colorPalette: [{ name, hex }]` from the API -> colours.
List<Color> paletteColors(Object? palette) => [
      if (palette is List)
        for (final p in palette)
          if (p is Map<String, dynamic>) ColorSwatchEntry.fromJson(p).color,
    ];

/// A paper surface with a hairline border, for page sections.
class AdminCard extends StatelessWidget {
  const AdminCard({super.key, required this.child, this.title, this.trailing, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(title!, style: ForgeType.display(fontSize: 20, color: ForgeColors.ink)),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    );
  }
}

class LoadingPanel extends StatelessWidget {
  const LoadingPanel({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: ForgeColors.clay),
          ),
        ),
      );
}

/// A failed load: the server's message and a Retry button.
class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AdminTones.criticalBg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AdminTones.criticalFg, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: ForgeType.ui(fontSize: 14, color: AdminTones.criticalFg)),
          ),
          PillButton(label: 'Retry', style: PillStyle.outline, onPressed: onRetry),
        ],
      ),
    );
  }
}

/// A list with nothing in it.
class EmptyPanel extends StatelessWidget {
  const EmptyPanel(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text(message, style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft))),
      );
}

/// Small uppercase label above a value.
Text eyebrowText(String text) => Text(
      text.toUpperCase(),
      style: ForgeType.ui(fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: ForgeColors.inkSoft),
    );

/// '1 design', '2 designs'.
String plural(int n, String one) => '$n $one${n == 1 ? '' : 's'}';

/// ISO timestamp from the API -> '29 Nov 2026' (local time), '' when absent.
String fmtDate(Object? iso, {String pattern = 'd MMM yyyy'}) {
  final d = iso is String ? DateTime.tryParse(iso) : null;
  return d == null ? '' : DateFormat(pattern).format(d.toLocal());
}

/// ISO timestamp -> '5 min ago', '3 h ago', '2 d ago', or a date after a week.
String timeAgo(Object? iso, DateTime now) {
  final d = iso is String ? DateTime.tryParse(iso) : null;
  if (d == null) return '';
  final diff = now.difference(d.toLocal());
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes} min ago';
  if (diff.inDays < 1) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  return fmtDate(iso, pattern: 'd MMM');
}

/// A populated `userId: { name, email }` -> its name. Null once the account is
/// deleted (populate finds nothing, or the id was cleared), so say so.
String ownerName(Object? owner) => owner is Map ? (owner['name']?.toString() ?? '') : 'Deleted user';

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
    this.suffix,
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
  final Widget? suffix;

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
        suffixIcon: suffix,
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

/// The ‹ Month yyyy › pill. Next is disabled once [month] reaches [latest].
class MonthStepper extends StatelessWidget {
  const MonthStepper({super.key, required this.month, required this.latest, required this.onChanged});
  final DateTime month;
  final DateTime latest;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: ForgeColors.chalk,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: 'Previous month',
            onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
            icon: const Icon(Icons.chevron_left)),
        Text(DateFormat('MMMM yyyy').format(month),
            style: ForgeType.ui(fontSize: 13.5, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
        IconButton(
          tooltip: 'Next month',
          onPressed: month.isBefore(latest) ? () => onChanged(DateTime(month.year, month.month + 1)) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ]),
    );
  }
}
