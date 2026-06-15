import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/measurement_unit.dart';
import '../utils/theme.dart';

/// Opens the Measurement unit bottom sheet (Profile → Preferences). The chosen
/// unit is persisted immediately on tap; [onChanged] fires on every selection
/// so the caller (the profile row) can update its trailing label live.
void showMeasurementUnitSheet(
  BuildContext context, {
  required ValueChanged<MeasurementUnit> onChanged,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _MeasurementUnitSheet(onChanged: onChanged),
  );
}

class _MeasurementUnitSheet extends StatefulWidget {
  const _MeasurementUnitSheet({required this.onChanged});

  final ValueChanged<MeasurementUnit> onChanged;

  @override
  State<_MeasurementUnitSheet> createState() => _MeasurementUnitSheetState();
}

class _MeasurementUnitSheetState extends State<_MeasurementUnitSheet> {
  // Starts on the default; overwritten by the saved value once load resolves.
  MeasurementUnit _selected = MeasurementUnitPreference.defaultUnit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final unit = await MeasurementUnitPreference.load();
    if (!mounted) return;
    setState(() => _selected = unit);
  }

  /// Reflects the choice immediately, persists it, then notifies the caller.
  Future<void> _select(MeasurementUnit unit) async {
    setState(() => _selected = unit);
    await MeasurementUnitPreference.save(unit);
    widget.onChanged(unit);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
                    Icons.straighten_rounded,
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
                        'Measurement unit',
                        style: GoogleFonts.dmSerifDisplay(
                          color: ForgeColors.forgeBlack,
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Choose how room dimensions are displayed and entered '
                        'in ForgeRoom.',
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
            for (var i = 0; i < MeasurementUnit.values.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _UnitCard(
                unit: MeasurementUnit.values[i],
                selected: MeasurementUnit.values[i] == _selected,
                onTap: () => _select(MeasurementUnit.values[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One selectable unit card: amber ruler chip, label + short code, and a
/// trailing indicator that fills with the brand amber→rust gradient + check
/// when selected.
class _UnitCard extends StatelessWidget {
  const _UnitCard({
    required this.unit,
    required this.selected,
    required this.onTap,
  });

  final MeasurementUnit unit;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: '${unit.label} (${unit.code})',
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
                  child: const Icon(
                    Icons.straighten_rounded,
                    color: ForgeColors.forgeRust,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        unit.label,
                        style: GoogleFonts.inter(
                          color: ForgeColors.forgeBlack,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        unit.code,
                        style: GoogleFonts.fraunces(
                          color: ForgeColors.forgeSlate,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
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
