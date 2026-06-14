# Measurement Unit Preference — Design Spec

**Date:** 2026-06-15
**Status:** Approved (design)

## Problem

The profile screen's *Preferences → Measurement unit* item currently shows a
hardcoded `cm` trailing label and a "coming soon" snackbar (`_comingSoon`). We
need a real preference that lets the user choose how room dimensions are
expressed throughout ForgeRoom, and that **persists** across closing the screen,
navigating away, and app restarts.

## Scope (decided in brainstorming)

- **Surface:** a bottom sheet, consistent with every other ForgeRoom preference
  (Notifications, Change Password) — *not* a pushed page, despite the spec's
  "page" wording.
- **Reach:** persist the preference and reflect it on the profile row's trailing
  label only. The input screen is **not** rewired to convert units in this pass —
  the same staged approach as the Notifications sheet, which saves preferences but
  notes downstream behavior is "coming in a future update." Wiring the unit into
  `input_screen.dart` (m↔cm↔ft↔in conversion + prompt building) is a deliberate
  follow-up.

## Options

- **Centimetres** — code `cm`
- **Metres** — code `m`
- **Feet** — code `ft`
- **Inches** — code `in`

**Default:** Centimetres (`cm`).

## Architecture

### `lib/utils/measurement_unit.dart` (new) — single source of truth

```dart
enum MeasurementUnit {
  centimetres,
  metres,
  feet,
  inches;
}
```

Each value exposes:
- `label` — display name: "Centimetres", "Metres", "Feet", "Inches".
- `code` — short trailing code: `cm`, `m`, `ft`, `in`.
- `storageValue` — a stable string persisted to SharedPreferences
  (`centimetres` / `metres` / `feet` / `inches`), decoupled from enum index so
  reordering the enum can never silently remap a saved value.

`MeasurementUnitPreference` — a small static helper wrapping the one namespaced
key `forge_measurement_unit` (matching the app's `forge_*` key convention):

```dart
class MeasurementUnitPreference {
  static const _key = 'forge_measurement_unit';
  static const defaultUnit = MeasurementUnit.centimetres;

  static Future<MeasurementUnit> load();      // saved unit, or defaultUnit
  static Future<void> save(MeasurementUnit);  // persist storageValue
}
```

Isolating load/save here makes it unit-testable and ready to reuse when the
input screen is wired up later, rather than burying the key inside a widget.

### `lib/widgets/measurement_unit_sheet.dart` (new) — the sheet

Top-level entry point, mirroring `showNotificationsSheet`'s shape:

```dart
void showMeasurementUnitSheet(
  BuildContext context, {
  required ValueChanged<MeasurementUnit> onChanged,
});
```

Presented via `showModalBottomSheet` (white background, `isScrollControlled:
true`, 24px rounded top) — identical chrome to the other preference sheets.

Contents:
- Drag handle.
- Header row: branded amber icon chip (`Icons.straighten_rounded`) + title
  **"Measurement unit"** (`GoogleFonts.dmSerifDisplay`, 22) + slate subtitle
  **"Choose how room dimensions are displayed and entered in ForgeRoom."**
- Four `_UnitCard`s (see below), 12px apart.

State (a private `StatefulWidget`, lifecycle identical to
`_NotificationPreferencesSheet`):
- `initState` → `MeasurementUnitPreference.load()` → `setState` selected unit
  (defaults to centimetres until the async load resolves).
- Tap a card → `setState` selection **immediately** → `await
  MeasurementUnitPreference.save(unit)` → call `onChanged(unit)` so the profile
  row updates live.

### `_UnitCard` (private, in the sheet file)

A rounded `forgeSurface` card per unit:
- Amber ruler icon chip (`Icons.straighten_rounded`, `forgeRust` glyph on a
  `forgeAmber @12%` circle).
- `label` (inter 14, w600) with the `code` shown as a quiet muted suffix.
- Trailing indicator: **selected** → filled amber→rust gradient circle with a
  cream check (`Icons.check_rounded`), the brand's gradient language from the
  profile Save button and `input_screen`'s selectable tile; **unselected** →
  hollow `forgeBorder` circle.
- Selected card border: 1.5px `forgeRust`/`forgeAmber`; unselected: 1px
  `forgeBorder`.
- Accessibility: wrapped in `Semantics(button: true, inMutuallyExclusiveGroup:
  true, selected: …)` so it reads as a radio-group option — satisfying "Material
  3 radio buttons or selection cards."

### `lib/screens/profile_screen.dart` — row wiring

Replace the static `_MenuItem(trailing: 'cm', onTap: _comingSoon)` for
*Measurement unit* with a small stateful `_MeasurementUnitRow`:
- Holds the current `MeasurementUnit`; loads it in `initState` via
  `MeasurementUnitPreference.load()` so the trailing code (`cm`/`m`/`ft`/`in`) is
  correct on screen entry.
- Builds the existing `_MenuItem` look with `trailing: unit.code`.
- `onTap` → `showMeasurementUnitSheet(context, onChanged: (u) =>
  setState(() => _unit = u))`, so the row's label updates live as the user picks.

`ProfileScreen` stays a `StatelessWidget`; only this one row gains state, keeping
the change contained and the already-large file from growing further.

## Data flow

```
Profile feed
  → _MeasurementUnitRow.initState → MeasurementUnitPreference.load()  [trailing = unit.code]
  → tap row → showMeasurementUnitSheet(onChanged: …)
      → sheet initState → load() → highlight saved unit
      → tap a _UnitCard
          → setState(selected)                       [check moves immediately]
          → MeasurementUnitPreference.save(unit)      [persist forge_measurement_unit]
          → onChanged(unit) → row setState            [profile trailing updates live]
  → reopen sheet → load() → saved unit pre-selected
```

## Acceptance criteria mapping

1. User selects a unit → tap on a `_UnitCard`.
2. Saved automatically → `save()` fires on tap, no confirm button.
3. User closes the page → dismiss the sheet.
4. User reopens the page → `showMeasurementUnitSheet` again.
5. Previously selected unit remains selected → `load()` reads
   `forge_measurement_unit` and pre-selects it.

## Error handling

| Condition                       | Behavior |
|---------------------------------|----------|
| No value ever saved             | `load()` returns `defaultUnit` (centimetres) |
| Unrecognized stored string      | `load()` falls back to `defaultUnit` |
| `SharedPreferences` read failure| falls back to `defaultUnit`; UI still usable |
| `save()` write hiccup           | optimistic UI already reflects the tap; no error surfaced (matches Notifications precedent) |

## Verification

- `MeasurementUnitPreference` unit test (via `SharedPreferences.setMockInitialValues`):
  default is centimetres; `save` → `load` round-trips each unit; unknown stored
  string falls back to default.
- Widget test for the sheet: default shows centimetres checked → tapping Feet
  persists `forge_measurement_unit=feet` and moves the check → reopening with the
  saved value shows Feet pre-selected.
- `flutter analyze` clean.
- Manual walkthrough: select each unit, confirm the profile row's trailing code
  updates live and survives an app restart.

(The Flutter side currently has minimal test infrastructure; the plan will
confirm `flutter_test` + `shared_preferences` test setup before relying on it,
and fall back to manual verification if absent.)

## Out of scope (YAGNI)

- Converting/entering dimensions in the chosen unit on `input_screen.dart`
  (the planned follow-up).
- Feeding the unit into prompt building, the report, or product suggestions.
- Per-design unit overrides; locale-based default detection.
- Migrating the existing hardcoded "In meters" copy on the input screen.
