# Budget A: design

## Intent
Students and first-time Malaysian homeowners need a plan they can afford. The user
picks a budget on the input screen. The AI plans to it, the IKEA picker chooses
pieces that fit it, and the report and PDF show whether the design came in on budget,
so an evaluator can see the budget was respected.

## Goals
- A **Budget** section on "Redesign your room", placed after Size, with the chips
  `No limit` (default), `RM500`, `RM1,000`, `RM2,000`, `RM5,000` and `Other`. The
  section is optional.
- `Other` opens a dialog that takes a whole number in RM (100–100,000), the same way
  the Other room dialog works. The typed amount then replaces the "Other" label on its
  chip (e.g. `RM3,500`).
- The prompt gets the real figure. Each furniture item from the AI gets a
  `maxPrice` (RM), and the `maxPrice` values add up to no more than the budget.
- The IKEA picker uses those caps. It takes the candidates that match the product
  type, keeps the ones priced at or under `maxPrice`, and then applies the existing
  finish scoring. If no candidate fits the cap, it takes the cheapest one that matches
  the type.
- The budget is saved with the design as `budgetRm`, which is a number, or null for no
  limit.
- The report shows a line under the stats tiles: `Within your RM 2,000 budget`
  (olive) or `RM 120 over your RM 2,000 budget` (clay). The PDF adds a
  `Budget  RM 2,000` row under Est. total. A design with no limit shows neither.

## Non-goals
- No extra IKEA calls. The picker uses the 8 candidates the backend already returns,
  so the 250 requests a month quota is unchanged.
- No budget editing after the design is made. No budget on History cards or the
  Shopping list.
- No currency other than RM.

## Approaches (picked: 3)
1. Prompt only. Cheap, but the total can still go over and nothing shows it.
2. Prompt plus a per-piece price cap in the picker. This enforces the budget but
   doesn't show the result.
3. **Option 2, plus saving the budget and showing budget against total on the report and
   PDF.** The user picked this so the result is visible to evaluators.

## The how
- `DesignFlowProvider.budgetRm` (int?). Included in `hasUnsavedInput` and `reset`.
- `PromptBuilder.designPrompt(budgetRm:)`: a budget line in USER ROOM CONTEXT, and a
  `maxPrice` field on each `furnitureKeywords` item when a budget is set. With no
  budget, the prompt is unchanged.
- `LlmService` parses `maxPrice` into `furnitureMaxPrices` (a list of double?, in the
  same order as the keywords).
- `FurnitureApiService.searchProducts(..., maxPrices:)` passes the cap to `_bestMatch`.
  Prices are parsed with a shared `parsePrice` helper taken from `price_format.dart`.
- `DesignReport.budgetRm` is added to `fromJson`/`toJson`. The backend `Design` schema
  gets `budgetRm: { type: Number, min: 0 }`. The create route already spreads
  `req.body`, so the schema change is enough to save it.
- The over or within check sums the priced pieces only. Unpriced search-link pieces
  already show as `+` on Est. total.

## Left to the builder
The dialog copy and the exact spacing of the section. Follow the patterns already used
in `input_screen.dart` and `report_screen.dart`.
