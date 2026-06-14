# Measurement Unit Preference Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the user pick a room-dimension unit (cm / m / ft / in) from a bottom sheet opened from Profile → Preferences → Measurement unit, persist it with SharedPreferences, and reflect it live on the profile row.

**Architecture:** A `MeasurementUnit` enum + `MeasurementUnitPreference` helper own the value and its single `forge_measurement_unit` SharedPreferences key. A new `showMeasurementUnitSheet` (mirroring the existing `showNotificationsSheet`) presents four selection cards that save on tap. The profile row becomes a small stateful `_MeasurementUnitRow` so only that one row gains state; `ProfileScreen` stays stateless.

**Tech Stack:** Flutter, Dart, `shared_preferences ^2.3.2`, `provider`, `google_fonts`, `flutter_test`.

---

## File Structure

- **Create** `lib/utils/measurement_unit.dart` — the `MeasurementUnit` enum (label/code/storageValue) and `MeasurementUnitPreference` (load/save, default = centimetres). Single source of truth.
- **Create** `lib/widgets/measurement_unit_sheet.dart` — `showMeasurementUnitSheet(...)`, the private sheet, `_UnitCard`, `_SelectIndicator`. Mirrors `lib/widgets/notifications_sheet.dart`.
- **Create** `test/measurement_unit_test.dart` — unit tests for the enum + preference.
- **Create** `test/measurement_unit_sheet_test.dart` — widget tests for the sheet.
- **Modify** `lib/screens/profile_screen.dart` — add two imports; widen `_MenuSection.items` to `List<Widget>`; add `_MeasurementUnitRow`; replace the static Measurement-unit `_MenuItem`.

No existing file is restructured beyond the one-line `_MenuSection` type widen, which all current `_MenuItem` callers satisfy (a `_MenuItem` is a `Widget`).

---

## Task 1: MeasurementUnit enum + preference helper

**Files:**
- Create: `lib/utils/measurement_unit.dart`
- Test: `test/measurement_unit_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/measurement_unit_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:forgeroom/utils/measurement_unit.dart';

void main() {
  // SharedPreferences' mock uses a platform channel, which needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MeasurementUnit', () {
    test('exposes the expected short codes', () {
      expect(MeasurementUnit.centimetres.code, 'cm');
      expect(MeasurementUnit.metres.code, 'm');
      expect(MeasurementUnit.feet.code, 'ft');
      expect(MeasurementUnit.inches.code, 'in');
    });

    test('exposes human labels', () {
      expect(MeasurementUnit.centimetres.label, 'Centimetres');
      expect(MeasurementUnit.inches.label, 'Inches');
    });
  });

  group('MeasurementUnitPreference', () {
    test('defaults to centimetres when nothing is saved', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await MeasurementUnitPreference.load(), MeasurementUnit.centimetres);
    });

    test('round-trips every unit through save then load', () async {
      for (final unit in MeasurementUnit.values) {
        SharedPreferences.setMockInitialValues({});
        await MeasurementUnitPreference.save(unit);
        expect(await MeasurementUnitPreference.load(), unit);
      }
    });

    test('falls back to default for an unrecognized stored value', () async {
      SharedPreferences.setMockInitialValues(
        {'forge_measurement_unit': 'furlongs'},
      );
      expect(await MeasurementUnitPreference.load(), MeasurementUnit.centimetres);
    });
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/measurement_unit_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:forgeroom/utils/measurement_unit.dart'` (file not created yet).

- [ ] **Step 3: Write the minimal implementation**

Create `lib/utils/measurement_unit.dart`:

```dart
import 'package:shared_preferences/shared_preferences.dart';

/// A room-dimension unit the user can choose in Profile → Measurement unit.
///
/// [storageValue] is the stable string persisted to SharedPreferences; it is
/// intentionally decoupled from the enum's index so reordering the values can
/// never silently remap a previously saved choice.
enum MeasurementUnit {
  centimetres('centimetres', 'Centimetres', 'cm'),
  metres('metres', 'Metres', 'm'),
  feet('feet', 'Feet', 'ft'),
  inches('inches', 'Inches', 'in');

  const MeasurementUnit(this.storageValue, this.label, this.code);

  /// Persisted token (e.g. `centimetres`).
  final String storageValue;

  /// Display name (e.g. `Centimetres`).
  final String label;

  /// Short trailing code (e.g. `cm`).
  final String code;

  /// Resolves a stored token back to a unit, defaulting to centimetres for a
  /// null or unrecognized value.
  static MeasurementUnit fromStorage(String? value) {
    for (final unit in MeasurementUnit.values) {
      if (unit.storageValue == value) return unit;
    }
    return MeasurementUnit.centimetres;
  }
}

/// Reads and writes the user's chosen [MeasurementUnit] under one namespaced
/// key, matching the app's `forge_*` SharedPreferences convention.
class MeasurementUnitPreference {
  MeasurementUnitPreference._();

  static const String _key = 'forge_measurement_unit';

  /// The unit a fresh install starts on.
  static const MeasurementUnit defaultUnit = MeasurementUnit.centimetres;

  /// Returns the saved unit, or [defaultUnit] if none is saved or the read
  /// fails for any reason.
  static Future<MeasurementUnit> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return MeasurementUnit.fromStorage(prefs.getString(_key));
    } catch (_) {
      return defaultUnit;
    }
  }

  /// Persists [unit] so the choice survives navigation and app restarts.
  static Future<void> save(MeasurementUnit unit) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, unit.storageValue);
  }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/measurement_unit_test.dart`
Expected: PASS (all 5 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/utils/measurement_unit.dart test/measurement_unit_test.dart
git commit -m "Add MeasurementUnit enum and SharedPreferences-backed preference"
```

---

## Task 2: Measurement unit bottom sheet

**Files:**
- Create: `lib/widgets/measurement_unit_sheet.dart`
- Test: `test/measurement_unit_sheet_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/measurement_unit_sheet_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/utils/measurement_unit.dart';
import 'package:forgeroom/widgets/measurement_unit_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pumps a screen with one button that opens the sheet, then opens it.
  Future<void> openSheet(
    WidgetTester tester, {
    required ValueChanged<MeasurementUnit> onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  showMeasurementUnitSheet(context, onChanged: onChanged),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('renders all four options with Centimetres selected by default',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openSheet(tester, onChanged: (_) {});

    expect(find.text('Centimetres'), findsOneWidget);
    expect(find.text('Metres'), findsOneWidget);
    expect(find.text('Feet'), findsOneWidget);
    expect(find.text('Inches'), findsOneWidget);

    // Exactly one card shows the check, and it is the Centimetres card.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final cmCard = find.ancestor(
      of: find.text('Centimetres'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: cmCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });

  testWidgets('selecting Feet persists the choice and reports it via onChanged',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    MeasurementUnit? changed;
    await openSheet(tester, onChanged: (u) => changed = u);

    await tester.tap(find.text('Feet'));
    await tester.pumpAndSettle();

    expect(changed, MeasurementUnit.feet);
    expect(await MeasurementUnitPreference.load(), MeasurementUnit.feet);

    // The check moved onto the Feet card.
    final feetCard = find.ancestor(
      of: find.text('Feet'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: feetCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });

  testWidgets('reopening pre-selects the previously saved unit', (tester) async {
    SharedPreferences.setMockInitialValues(
      {'forge_measurement_unit': 'feet'},
    );
    await openSheet(tester, onChanged: (_) {});

    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final feetCard = find.ancestor(
      of: find.text('Feet'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: feetCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/measurement_unit_sheet_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:forgeroom/widgets/measurement_unit_sheet.dart'`.

- [ ] **Step 3: Write the minimal implementation**

Create `lib/widgets/measurement_unit_sheet.dart`:

```dart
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
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/measurement_unit_sheet_test.dart`
Expected: PASS (all 3 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/measurement_unit_sheet.dart test/measurement_unit_sheet_test.dart
git commit -m "Add measurement unit selection bottom sheet"
```

---

## Task 3: Wire the sheet into the profile row

**Files:**
- Modify: `lib/screens/profile_screen.dart`

- [ ] **Step 1: Add the two imports**

In `lib/screens/profile_screen.dart`, alongside the existing `../utils/...` and
`../widgets/...` imports, add:

```dart
import '../utils/measurement_unit.dart';
import '../widgets/measurement_unit_sheet.dart';
```

- [ ] **Step 2: Widen `_MenuSection.items` to accept any widget**

The row needs to be a stateful widget, not a plain `_MenuItem`. Change the field
type so the section can hold it. Find:

```dart
class _MenuSection extends StatelessWidget {
  const _MenuSection({this.title, required this.items});
  final String? title;
  final List<_MenuItem> items;
```

Replace the field line with:

```dart
class _MenuSection extends StatelessWidget {
  const _MenuSection({this.title, required this.items});
  final String? title;
  final List<Widget> items;
```

(The `List.generate(...)` body already treats each entry as a `Widget` via
`child: item`, so no other change is needed. Every existing caller passes
`_MenuItem`s, which are `Widget`s.)

- [ ] **Step 3: Replace the static Measurement-unit menu item**

Find this entry inside the `Preferences` `_MenuSection`:

```dart
                  _MenuItem(
                    icon: Icons.straighten_rounded,
                    label: 'Measurement unit',
                    trailing: 'cm',
                    onTap: () => _comingSoon(context, 'Measurement unit'),
                  ),
```

Replace it with:

```dart
                  const _MeasurementUnitRow(),
```

- [ ] **Step 4: Add the `_MeasurementUnitRow` widget**

Immediately after the `_MenuItem` class (the class that ends around the
`showChevron` row), add:

```dart
/// The Preferences → Measurement unit row. Stateful so its trailing code
/// (cm/m/ft/in) reflects the saved unit on entry and updates live when the
/// user picks a new one in the sheet. Keeps [ProfileScreen] itself stateless.
class _MeasurementUnitRow extends StatefulWidget {
  const _MeasurementUnitRow();

  @override
  State<_MeasurementUnitRow> createState() => _MeasurementUnitRowState();
}

class _MeasurementUnitRowState extends State<_MeasurementUnitRow> {
  MeasurementUnit _unit = MeasurementUnitPreference.defaultUnit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final unit = await MeasurementUnitPreference.load();
    if (!mounted) return;
    setState(() => _unit = unit);
  }

  @override
  Widget build(BuildContext context) {
    return _MenuItem(
      icon: Icons.straighten_rounded,
      label: 'Measurement unit',
      trailing: _unit.code,
      onTap: () => showMeasurementUnitSheet(
        context,
        onChanged: (u) {
          if (!mounted) return;
          setState(() => _unit = u);
        },
      ),
    );
  }
}
```

- [ ] **Step 5: Analyze**

Run: `flutter analyze lib/screens/profile_screen.dart lib/widgets/measurement_unit_sheet.dart lib/utils/measurement_unit.dart`
Expected: `No issues found!` (the previously unused `_comingSoon` is still used by other rows — "Default style", "Help & support", "Rate ForgeRoom" — so no unused-method warning).

- [ ] **Step 6: Commit**

```bash
git add lib/screens/profile_screen.dart
git commit -m "Wire measurement unit sheet into the profile preference row"
```

---

## Task 4: Full verification

**Files:** none (verification only)

- [ ] **Step 1: Run the whole test suite**

Run: `flutter test`
Expected: PASS — the two new test files plus the existing `validators_test.dart`
and `splash_screen_test.dart`.

- [ ] **Step 2: Analyze the whole project**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 3: Manual smoke (if a device/emulator is available)**

Run: `flutter run`
Check, in order (covers the five acceptance criteria):
1. Profile → Preferences → Measurement unit row shows `cm`.
2. Tap it → sheet opens with Centimetres checked.
3. Tap Feet → check moves to Feet, sheet stays open, row behind now reads `ft`.
4. Close the sheet, fully restart the app, reopen the sheet → Feet still checked
   and the row still reads `ft`.

- [ ] **Step 4: Final commit (if any manual-fix tweaks were needed)**

```bash
git add -A
git commit -m "Polish measurement unit preference after manual verification"
```

(Skip if Step 3 required no changes.)

---

## Self-Review

**Spec coverage:**
- Four options (cm/m/ft/in) → Task 1 enum + Task 2 cards. ✓
- Material 3 selection cards w/ check indicator → Task 2 `_UnitCard` + `_SelectIndicator`. ✓
- Single selection at a time → `selected == _selected` comparison; `Semantics(inMutuallyExclusiveGroup: true)`. ✓
- Beige/cream/brown palette, rounded cards, consistent spacing → `ForgeColors`, 16px radii, 12px gaps. ✓
- Persist via SharedPreferences → Task 1 `MeasurementUnitPreference`. ✓
- Load saved unit on reopen → Task 2 `_load()` in `initState`; verified by the reopen test. ✓
- Update immediately on selection → Task 2 `_select` saves on tap (no confirm). ✓
- Default centimetres → `MeasurementUnit.fromStorage` fallback + `defaultUnit`. ✓
- All five acceptance criteria → Task 4 Step 3 walkthrough + sheet tests. ✓
- Profile row reflects the unit → Task 3 `_MeasurementUnitRow`. ✓

**Placeholder scan:** No TBD/TODO; every code step shows full code. ✓

**Type consistency:** `MeasurementUnit` (`label`/`code`/`storageValue`/`fromStorage`), `MeasurementUnitPreference` (`load`/`save`/`defaultUnit`/`_key`), and `showMeasurementUnitSheet(context, {onChanged})` are used identically across Tasks 1–3. `_MenuSection.items` is `List<Widget>` in both its declaration and the `_MeasurementUnitRow` insertion. ✓

**Out of scope (carried from spec):** no input-screen unit conversion, no prompt/report wiring, no locale default detection — deliberate follow-ups.
