# Explore "Surprise me" wheel — design

**Date:** 2026-11-30 · **Size:** small change · **Mockup:** https://claude.ai/artifact/2ga96nUkaWDBqX3RziVVok (concept A)

## Why
Some users open Explore and don't know which of the 20 styles to pick. A playful
random pick gets them to a style (and into a design) without browsing everything.

## Goals
- One tap from Explore to a random style, with a fun, short animation.
- Teach the vibe system along the way: the wheel picks a vibe, then a style in it.
- Land the user one tap away from **Start a design** with that style.

## Non-goals
- The "This or That" quiz (concept D) — separate feature if wanted later.
- Saving pick history, analytics, sound, sharing.

## Anti-goals
- Feels slow or traps the user: whole flow stays ≈5 s, and the sheet closes any time.
- Lands on a style that contradicts the vibe it shows (impossible by construction:
  styles come from `StyleCatalog.moodSuggestions[vibe]`).

## Approaches considered
- **A. Wheel of Vibes → card flip (picked).** 6 readable slices, reuses vibes, matches the user's "spin the wheel" idea.
- B. Slot-machine photo reel — photo-rich, but not a wheel.
- C. Roulette lights on the grid — cheapest, least of an "event".
- D. This-or-That quiz — not random; biggest build.

## Behaviour
1. **Entry:** a small clay pill **Surprise me** (dice icon) on the right of the
   "Explore" title, via `EditorialPageHeader.trailing`. Always visible. (Not on the
   label row: it would collide with the vibe's **Clear** button.) While a search
   query is active the vibe filter isn't applied, so the pill behaves as if no vibe
   is selected.
2. **No vibe selected:** a bottom sheet opens with a 6-slice wheel (one per Explore
   vibe, vibe icon + name, palette from `ForgeColors`). **Spin the wheel** spins it
   ~4 s with ease-out; the pointer ticks (`HapticFeedback.selectionClick`) on each
   slice boundary; it lands on a random vibe (uniform over the 6), dims the others.
3. **Reveal:** after a short pause the wheel gives way to a face-down card that
   shuffles through the vibe's photos (~1 s), then flips to the picked style:
   photo, vibe chip, name, description.
4. **Vibe already selected:** skip the wheel; go straight to the shuffle + flip
   within that vibe.
5. **Actions under the card:**
   - **Start design with this** — closes the sheet and calls `onStartDesign` with
     the style, plus the vibe as `mood` and the vibe's seeded description (same
     seeding the detail page does when a vibe is selected). *My call:* the landed
     vibe counts as chosen, so it seeds the mood.
   - **Spin again** (or **Shuffle again** when the vibe was preselected).
   - **View details** — closes the sheet and opens the existing detail page.
6. **No repeats:** a new pick never equals the previous pick in this Explore session
   (in-memory only).
7. **Reduced motion:** when `MediaQuery.disableAnimationsOf(context)` is true, skip
   the spin and flip and show the result directly.

## Constraints
- No new packages: `CustomPainter` + `AnimationController`.
- The pick is chosen first (injectable `Random`), then the animation runs to it —
  so tests are deterministic and the wheel can't "miss".
- Vibe/style data stays owned by `explore_screen.dart`; the sheet receives what it needs.

## Left to the builder
- File split (new `lib/widgets/` file vs. inside `explore_screen.dart`) and the exact
  data handed to the sheet.
- Exact durations/curves, slice colours within the theme palette.

## Tests
One widget test file: sheet opens; seeded spin lands on the expected vibe and shows a
style from it; preselected vibe skips the wheel; Start design passes style + mood;
two consecutive picks differ.
