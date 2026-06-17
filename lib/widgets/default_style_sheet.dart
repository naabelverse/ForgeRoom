import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/default_style.dart';
import '../utils/style_icons.dart';
import '../utils/theme.dart';

/// Opens the Default style bottom sheet (Profile → Preferences). The chosen
/// value is persisted immediately on tap; [onChanged] fires on every selection
/// so the caller (the profile row) can update its trailing label live.
void showDefaultStyleSheet(
  BuildContext context, {
  required ValueChanged<String> onChanged,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _DefaultStyleSheet(onChanged: onChanged),
  );
}

class _DefaultStyleSheet extends StatefulWidget {
  const _DefaultStyleSheet({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_DefaultStyleSheet> createState() => _DefaultStyleSheetState();
}

class _DefaultStyleSheetState extends State<_DefaultStyleSheet> {
  // Starts on the default; overwritten by the saved value once load resolves.
  String _selected = DefaultStylePreference.defaultValue;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final value = await DefaultStylePreference.load();
    if (!mounted) return;
    setState(() => _selected = value);
  }

  /// Reflects the choice immediately, persists it, then notifies the caller.
  Future<void> _select(String value) async {
    setState(() => _selected = value);
    await DefaultStylePreference.save(value);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        // Scrolls when the seven options plus header exceed the sheet height
        // (small screens or large system text scales).
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ForgeColors.forgeBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.palette_outlined,
                      color: ForgeColors.forgeRust,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Default style',
                          style: GoogleFonts.dmSerifDisplay(
                            color: ForgeColors.forgeBlack,
                            fontSize: 22,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Pick the style new designs start with — you can still '
                          'change it per design.',
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeSlate,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              for (var i = 0;
                  i < DefaultStylePreference.options.length;
                  i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _StyleOptionCard(
                  value: DefaultStylePreference.options[i],
                  selected: DefaultStylePreference.options[i] == _selected,
                  onTap: () => _select(DefaultStylePreference.options[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One selectable option card: an amber icon chip, the style name (with a short
/// caption for Auto), and a trailing indicator that fills with the brand
/// amber→rust gradient + check when selected. Mirrors the Measurement unit
/// sheet's card so the two preferences read as one product.
class _StyleOptionCard extends StatelessWidget {
  const _StyleOptionCard({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String value;
  final bool selected;
  final VoidCallback onTap;

  bool get _isAuto => value == DefaultStylePreference.auto;

  @override
  Widget build(BuildContext context) {
    final icon = _isAuto ? Icons.auto_awesome : styleIcon(value);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: value,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected
                  ? ForgeColors.forgeAmber.withValues(alpha: 0.08)
                  : ForgeColors.forgeSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color:
                    selected ? ForgeColors.forgeRust : ForgeColors.forgeBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    color: ForgeColors.forgeRust,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        value,
                        style: GoogleFonts.inter(
                          color: ForgeColors.forgeBlack,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_isAuto) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Starts on ${DefaultStylePreference.fallbackStyle} '
                          '— pick per design',
                          style: GoogleFonts.fraunces(
                            color: ForgeColors.forgeSlate,
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _SelectIndicator(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Trailing selection dot: a filled amber→rust circle with a cream check when
/// selected, a hollow bordered circle when not.
class _SelectIndicator extends StatelessWidget {
  const _SelectIndicator({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: selected
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ForgeColors.forgeAmber, ForgeColors.forgeRust],
              )
            : null,
        border: selected
            ? null
            : Border.all(color: ForgeColors.forgeBorder, width: 1.5),
      ),
      child: selected
          ? const Icon(
              Icons.check_rounded,
              color: ForgeColors.forgeCream,
              size: 14,
            )
          : null,
    );
  }
}
