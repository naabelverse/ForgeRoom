# Explore "Surprise me" Wheel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A "Surprise me" pill on Explore opens a bottom sheet that spins a 6-vibe wheel, then flips a card to a random style from that vibe, one tap from Start design.

**Architecture:** Pure helpers (wheel angle math, no-repeat pick) plus the sheet widget live in one new widget file. Explore keeps owning the vibe/style data, passes plain value objects in, and handles the sheet's returned action (start design / open details).

**Tech Stack:** Flutter (Material, `CustomPainter`, `AnimationController`), `cached_network_image` (already a dep), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-11-30-surprise-wheel-design.md`

## Global Constraints

- No new packages.
- Work on branch `surprise-wheel` (not `main`).
- The pick is chosen first with an injectable `Random`, then the animation runs to it.
- Styles for a vibe come only from `StyleCatalog.moodSuggestions[vibe]`.
- Whole flow ≈5 s: spin 4200 ms `Curves.easeOutQuart`, pause 900 ms, shuffle 9 frames × 105 ms, flip 700 ms.
- `MediaQuery.disableAnimationsOf(context)` true → no spin/shuffle/flip; result shown directly.
- Copy (exact): pill `Surprise me`; header `Spin for a vibe` / `Land on a feeling, then we deal you a style from it.`; button `Spin the wheel` (disabled label `Spinning…`); after landing `You landed on <vibe>`; preselected `Shuffling <vibe>`; actions `Start design with this`, `Spin again` (preselected: `Shuffle again`), `View details`.
- Start design seeds `style`, `mood: vibe.name`, `description: '${vibe.name} — ${vibe.description}'` (same format as `_openStyle`).

## Review Focus

1. Sheet dismissed mid-spin (swipe down / tap barrier) → no `setState` after dispose, no exception. Test in Task 2.
2. Double-tapping **Spin the wheel** → only one spin runs (button disabled while spinning). Test in Task 2.
3. Search query active while a vibe is selected → pill spins the full wheel, not the hidden vibe. Test in Task 2.
4. Reduced motion → result appears without waiting for animations. Test in Task 2.
5. Photo fails to load → placeholder fill (`ForgeColors.clayTint`), no crash; small screens (height ~600) → sheet body scrolls, no overflow. Covered by `errorWidget` + a 360×600 test surface in the reduced-motion test.

---

### Task 1: Wheel math and no-repeat pick

**Files:**
- Create: `lib/widgets/surprise_wheel_sheet.dart` (helpers only in this task)
- Test: `test/surprise_wheel_test.dart`

**Interfaces:**
- Produces (top-level public helpers):
  - `int sliceAtPointer(double degrees)` — index (0–5) of the slice under the top pointer when the wheel is rotated `degrees` clockwise. Slice `i` spans `[i*60, i*60+60)` clockwise from top.
  - `double wheelTarget({required double current, required int slice, required double jitter})` — final rotation landing on `slice`, `jitter` in `[-20, 20]` degrees, at least 4 full turns past `current`.
  - `String pickSurprise(List<String> pool, {String? last, required Random random})` — random element, never `last` when `pool.length > 1`.

- [ ] **Step 0: Branch and commit the spec**

```bash
git checkout -b surprise-wheel
git add docs/superpowers/specs/2026-11-30-surprise-wheel-design.md docs/superpowers/plans/2026-11-30-surprise-wheel.md
git commit -m "docs: surprise wheel design and plan"
```

- [ ] **Step 1: Write failing tests**

```dart
test('wheelTarget lands on the requested slice', () {
  for (final current in [0.0, 37.5, 2000.0]) {
    for (var slice = 0; slice < 6; slice++) {
      for (final jitter in [-20.0, 0.0, 20.0]) {
        final to = wheelTarget(current: current, slice: slice, jitter: jitter);
        expect(sliceAtPointer(to), slice);
        expect(to, greaterThanOrEqualTo(current + 1440));
      }
    }
  }
});

test('pickSurprise never repeats the last pick', () {
  final r = Random(1);
  const pool = ['Industrial', 'Dark Academia', 'Art Deco'];
  for (var n = 0; n < 50; n++) {
    expect(pickSurprise(pool, last: 'Art Deco', random: r), isNot('Art Deco'));
  }
  expect(pickSurprise(['Rustic'], last: 'Rustic', random: r), 'Rustic');
});
```

- [ ] **Step 2: Run, expect FAIL** — `flutter test test/surprise_wheel_test.dart` → compile error, functions undefined.

- [ ] **Step 3: Implement the three helpers**

```dart
int sliceAtPointer(double degrees) => (((-degrees % 360) + 360) % 360 ~/ 60) % 6;

double wheelTarget({required double current, required int slice, required double jitter}) {
  final base = -(slice * 60 + 30 + jitter);
  return base + 360 * ((current + 1440 - base) / 360).ceil();
}
```
`pickSurprise`: filter out `last` when `pool.length > 1`, then `random.nextInt`.

- [ ] **Step 4: Run, expect PASS** — `flutter test test/surprise_wheel_test.dart`

- [ ] **Step 5: Commit** — `git add lib/widgets/surprise_wheel_sheet.dart test/surprise_wheel_test.dart && git commit -m "feat: surprise wheel math and no-repeat pick"`

---

### Task 2: Surprise sheet + Explore wiring

**Files:**
- Modify: `lib/widgets/surprise_wheel_sheet.dart` (add sheet)
- Modify: `lib/screens/explore_screen.dart` (header pill, state, action handling)
- Test: `test/surprise_wheel_test.dart`

**Interfaces:**
- Consumes: `sliceAtPointer`, `wheelTarget`, `pickSurprise` (Task 1).
- Produces (in `surprise_wheel_sheet.dart`):
  - `class SurpriseVibe { const SurpriseVibe({required String name, required IconData icon}); }`
  - `class SurpriseStyle { const SurpriseStyle({required String name, required String vibe, required String description, required String imageUrl}); }`
  - `enum SurpriseAction { startDesign, viewDetails }`
  - `typedef SurpriseResult = ({String style, String vibe, SurpriseAction action});`
  - `Future<SurpriseResult?> showSurpriseWheel(BuildContext context, {required List<SurpriseVibe> vibes, required List<SurpriseStyle> styles, String? fixedVibe, String? lastPick, required Random random, required ValueChanged<String> onPicked})` — `showModalBottomSheet(isScrollControlled: true)`; `onPicked` fires on each reveal so Explore's no-repeat memory survives a dismissed sheet.
- `ExploreScreen` gains `this.random` (`final Random? random;`, defaults to `Random()` in state) for tests.
- Keys: `Key('surprise-me')` (pill), `Key('surprise-spin')` (spin button), `Key('surprise-result')` (revealed card front).

- [ ] **Step 1: Write failing widget tests** (reuse the `pumpExplore` pattern from `test/explore_vibes_test.dart`, passing `random: Random(7)` and a recording `onStartDesign`)

```dart
testWidgets('spin lands on a vibe and reveals one of its styles', (t) async {
  await pumpExplore(t);
  await t.tap(find.byKey(const Key('surprise-me')));
  await t.pumpAndSettle();
  expect(find.text('Spin the wheel'), findsOneWidget);
  await t.tap(find.byKey(const Key('surprise-spin')));
  await t.tap(find.byKey(const Key('surprise-spin')), warnIfMissed: false); // double tap
  await t.pumpAndSettle();
  final vibe = landedVibe(t); // reads the 'You landed on <vibe>' text
  expect(StyleCatalog.moodSuggestions[vibe], contains(resultStyle(t))); // style name inside Key('surprise-result')
});

testWidgets('a selected vibe skips the wheel', (t) async {
  await pumpExplore(t);
  await t.tap(find.text('Moody & Bold').first);
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('surprise-me')));
  await t.pumpAndSettle();
  expect(find.text('Spin the wheel'), findsNothing);
  expect(find.text('Shuffling Moody & Bold'), findsOneWidget);
  expect(StyleCatalog.moodSuggestions['Moody & Bold'], contains(resultStyle(t)));
});

testWidgets('search active ignores the selected vibe', (t) async {
  // select 'Moody & Bold', enterText(find.byType(TextField), 'a'), pumpAndSettle, tap pill
  // expect find.text('Spin the wheel'), findsOneWidget
});

testWidgets('Start design seeds style, mood and description', (t) async {
  // spin, settle, tap 'Start design with this'
  // expect recorded style == resultStyle, mood == vibe,
  // description startsWith('$vibe — ')
});

testWidgets('dismissing mid-spin does not throw', (t) async {
  // tap pill, tap spin, pump(Duration(seconds: 1)), tapAt(Offset(10, 10)) on barrier, pumpAndSettle
  // expect t.takeException(), isNull
});

testWidgets('reduced motion shows the result without animating', (t) async {
  // 360x600 surface, wrap in MediaQuery(data: ...copyWith(disableAnimations: true))
  // tap pill, pumpAndSettle, tap spin, pump() once
  // expect find.byKey(Key('surprise-result')), findsOneWidget; takeException isNull (no overflow)
});
```

- [ ] **Step 2: Run, expect FAIL** — `flutter test test/surprise_wheel_test.dart` → `surprise-me` key not found.

- [ ] **Step 3: Build the sheet in `surprise_wheel_sheet.dart`**
  - Stateful sheet, `TickerProviderStateMixin`; controllers for spin (4200 ms) and flip (700 ms), disposed in `dispose`; every `await` followed by `if (!mounted) return;`.
  - Wheel: `CustomPainter` draws 6 slices (slice `i` from top, clockwise), icon + two-line name (`split(' & ')`) per slice, ink rim, paper hub; a clay pointer above it. Slice fills: Calm `#DCDDD2`, Warm `#E8C7A2`, Natural `#A9AE84`, Moody `ForgeColors.forgeCharcoal`, Bright `#E2A852`, Luxe `ForgeColors.clayDeep`; text `ForgeColors.ink`, or `ForgeColors.forgeCream` on the two dark slices. After landing, non-winning slices draw at 32% opacity.
  - Spin: vibe index `random.nextInt(6)`, jitter `random.nextDouble() * 40 - 20`, animate rotation from current to `wheelTarget(...)`; on each change of `sliceAtPointer` call `HapticFeedback.selectionClick()`.
  - Reveal: style via `pickSurprise(StyleCatalog.moodSuggestions[vibe]!, last: lastPick, random: random)`, call `onPicked`; `precacheImage(CachedNetworkImageProvider(url), context)` for the vibe's photos before the shuffle; card back (clay, `?`) cycles the vibe's photos, then a `Transform` with `Matrix4.rotationY` flip to the front (photo via `CachedNetworkImage` with `errorWidget` = `ForgeColors.clayTint` box, vibe chip, name in `ForgeType.display`, description).
  - Actions: `Start design with this` → `Navigator.pop(context, (style:…, vibe:…, action: SurpriseAction.startDesign))`; `View details` → same with `viewDetails`; `Spin again`/`Shuffle again` resets in place.
  - Body inside `SingleChildScrollView` so a 600-px-tall screen doesn't overflow.

- [ ] **Step 4: Wire Explore** (`explore_screen.dart`)
  - `EditorialPageHeader(..., trailing: _SurprisePill(onTap: _surprise))` (pill: clay fill, `forgeCream` text, `Icons.casino_outlined`, `Key('surprise-me')`). Header is no longer `const`.
  - State: `String? _lastSurprise;` `late final Random _random = widget.random ?? Random();`
  - `_surprise()`: `fixedVibe` = `_vibe?.name` only when `_query.trim().isEmpty`; map `_vibes`/`_styles` to `SurpriseVibe`/`SurpriseStyle`; await `showSurpriseWheel` (`onPicked: (s) => _lastSurprise = s`); on `startDesign` call `widget.onStartDesign(style:, mood: vibe.name, description: '${vibe.name} — ${vibe.description}')`; on `viewDetails` call `_openStyle(_styleByName(style))`.

- [ ] **Step 5: Run, expect PASS** — `flutter test` (whole suite, so `explore_vibes_test.dart` still passes) and `flutter analyze` → no issues.

- [ ] **Step 6: Look at it** — build local web per the usual recipe (`build/web_local`), open Explore, spin once with and once without a vibe selected; screenshot the wheel and the revealed card.

- [ ] **Step 7: Commit** — `git add lib/widgets/surprise_wheel_sheet.dart lib/screens/explore_screen.dart test/surprise_wheel_test.dart && git commit -m "feat: Surprise me wheel on Explore"`
