# Edit A (swap one piece) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** On a saved design, swap one furniture piece for a saved IKEA alternative. The swap is free; swap and re-render uses 1 design.

**Architecture:** At design time the IKEA picker keeps up to 5 alternatives per piece, which are saved on the furniture item. A swap is a backend PATCH that exchanges the piece with one of its alternatives. A re-render uses a new `rerender` Generation ticket, which may only call `/image` and is counted on success. It edits the old render image with the new product photo.

**Tech Stack:** Flutter/Dart (provider, http), Node/Express + Mongoose, `flutter test`, `node --test`.

**Spec:** `docs/superpowers/specs/2026-12-04-swap-piece-design.md`

**Branch:** `swap-piece` (from `main`).

## Global Constraints
- No extra IKEA requests. Alternatives come only from the candidates already fetched.
- Design tickets keep working exactly as they do today, and every existing backend test still passes.
- A re-render is counted only if `/image` returns 200; any other result releases its ticket.
- The Swap button shows only when `report.id != null && piece.alternatives.isNotEmpty`.
- Copy:
  - Button: `Swap`
  - Sheet title: `Swap the <piece type>`; use the product name if no type is known.
  - Actions: `Swap only · free` and `Swap and re-render · uses 1 design`
  - Success snackbars: `Swapped.` and `Swapped and re-rendered.`
  - Render failure snackbar: `Swapped. The new render failed, so no design was used.`

## Review Focus
1. A rerender ticket calling vlm, llm or ikea gets a 403. A design ticket calling `/image` while still `reserved` gets a 403, as it does today.
2. Swap with a bad index, a bad alternative, a non-integer value, another user's design, or a malformed id returns 400/404 and never saves.
3. Swapping twice (A→B, then B→A) gets back to the original piece, with the alternatives list the same length.
4. The quota is used up when the user picks "re-render". The paywall opens, and no swap is made.
5. The old render can't be downloaded, or `/image` fails. The swap stays, the user sees the failure snackbar, and the ticket is released (download failure: it expires as reserved, which is accepted).

---

### Task 1: Backend rerender tickets
**Files:** `backend/models/Generation.js`, `backend/routes/ai.js` (`STEP_ORDER`, `ticket`, `/image`, `/generations`), `backend/test/billing.test.js`, and possibly `backend/test/helpers/generationStub.js`.

**Interfaces / rules:**
- Add `kind: { type: String, enum: ['design', 'rerender'], default: 'design' }` to the Generation schema.
- `POST /generations`: when the body has `rerender: true`, create the Generation with `kind: 'rerender'`. Everything else is unchanged.
- Ticket filters:
  - `vlm`, `llm` and `ikea` also require `kind: { $ne: 'rerender' }`.
  - `image` requires `$or: [{ status: 'counted', kind: { $ne: 'rerender' } }, { status: 'reserved', kind: 'rerender' }]`.
- `/image` outcome, for rerender tickets only: after the upstream reply, `setTicket(req, { status: upstream 200 ? 'counted' : 'released' })`. This covers the relay path and the edits path, and a thrown error also releases. Design tickets are not touched.
- If `generationStub` can't evaluate `$ne` or `$or`, extend it minimally.

- [ ] **Step 1:** Write failing tests in billing.test.js:
  - `generations with rerender: true creates a rerender ticket`: `created[0].kind === 'rerender'`, and a plain `{}` gives no kind or `'design'`.
  - `a rerender ticket may call image while reserved, and nothing else`: stub row `{ kind: 'rerender' }`. vlm, llm and ikea give 403. image gives 503 (no key) and the row becomes `released`.
  - `a rerender image 200 counts the ticket`: stub `global.fetch` for api.openai.com only, returning 200 `{data:[{b64_json:'x'}]}`. Send the body `{ prompt:'x', image:'/9j/', refs: [] }` so it takes the edits path, and the row becomes `counted`. Restore fetch in `finally`.
  - `a counted rerender ticket can't call image again`: expect 403.
- [ ] **Step 2:** Run `cd backend && node --test test/billing.test.js`. Expected: the new tests FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `cd backend && npm test`. Expected: all pass.
- [ ] **Step 5:** Commit: `Add rerender tickets that only unlock one render`

### Task 2: Backend swap and render routes
**Files:** `backend/models/Design.js`, `backend/routes/designs.js`, `backend/test/api.test.js`.

**Interfaces / rules:**
- Add `alternativeSchema = { name, imageUrl, price, retailerLink, retailer }` (`_id: false`) and put `alternatives: [alternativeSchema]` on `furnitureItemSchema`.
- `PATCH /:id/furniture/:index/swap { alternative }`:
  - `index` must match `/^\d+$/` and be in range, and `alternative` must be a non-negative integer in range. Otherwise return 400 before saving.
  - A missing design or a CastError returns 404, matching the bought route.
  - The swap: `const piece = design.furniture[index]; const alt = piece.alternatives[a];`. The new item is `{ ...alt fields, bought: false, alternatives: piece.alternatives with slot a replaced by the old piece's fields (name, imageUrl, price, retailerLink, retailer) }`.
  - Save and return `{ design }`.
- `PATCH /:id/render { generatedImageUrl }`: the value must be a string that starts with `https://` and is at most 500 characters, or return 400. Owner-scoped; set it, save, and return `{ design }`.

- [ ] **Step 1:** Write failing tests in the style of the existing `PATCH ... bought` test:
  - `PATCH swap validates, checks the owner, swaps and swaps back`. Cover every bad input in Review Focus 2. After A→B the piece is B, `alternatives[0]` is A and `bought` is false. B→A restores the original and the alternatives keep the same length.
  - `PATCH render validates and saves`: `http://x` gives 400, a 501-character URL gives 400, `https://…` gives 200 and is saved.
- [ ] **Step 2:** Run `node --test test/api.test.js`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `npm test`. Expected: all pass.
- [ ] **Step 5:** Commit: `Add swap and render routes for saved designs`

### Task 3: Client data and services
**Files:**
- `lib/models/furniture_product.dart`
- `lib/services/furniture_api_service.dart`
- `lib/services/storage_service.dart`
- `lib/services/billing_service.dart`
- `lib/services/image_gen_service.dart`
- Tests: `test/furniture_api_service_test.dart`, `test/swap_services_test.dart` (create)

**Interfaces:**
- `FurnitureProduct.alternatives: List<FurnitureProduct>` (default `const []`).
  - `fromJson` reads `json['alternatives']`, and `toJson` writes it.
  - `copyWith` keeps it.
  - Alternatives use `retailer: 'IKEA Malaysia'`.
- `FurnitureApiService`: every real IKEA match carries alternatives.
  - Take the type-matched candidates, the same list `_bestMatch` builds before the cap and finish steps.
  - Drop the chosen item and any name the accessory regexp matches. Move that regexp into one `static final _accessory` shared with the cap step.
  - Keep IKEA order and take at most 5.
  - Search-link fallbacks have none.
  - Refactor `_bestMatch` only as far as needed. One way is to return the chosen item together with the type-matched list.
- `StorageService.swapPiece(String designId, int index, int alternative) → Future<DesignReport>`: PATCH swap, and parse `design` with `DesignReport.fromJson`.
- `StorageService.setRender(String designId, String url) → Future<DesignReport>`: PATCH render.
- Both throw on a non-200, the same way `setBought` does.
- `BillingService.startGeneration({bool rerender = false})`: sends `{"rerender": true}` when set. Otherwise the body is unchanged.
- `ImageGenService.swapInRender({required Uint8List render, required FurnitureProduct oldPiece, required FurnitureProduct newPiece}) → Future<Uint8List?>`:
  - POST `/api/ai/image` with `image: base64(render)` and `refs: [newPiece.imageUrl]` (only if it is an ikea.com URL).
  - Prompt: `'Edit the first image: replace the ${oldPiece.name} with the product in the second image, matching its shape, colour and material, at a realistic size in the same place. Keep everything else exactly the same: walls, floor, windows, other furniture, decor, lighting and camera angle. No text or watermarks.'`
  - It returns null on any failure, the same way `generateRoomImage` does.

- [ ] **Step 1:** Write failing tests:
  - `furniture_api_service_test`: `a match keeps up to 5 same-type alternatives, no accessories, not itself`. Use a response with 8 sofa candidates, including one 'Sofa cover' and one 'Armchair'. Check the alternatives' names and order, and that there are 5 at most.
  - `swap_services_test` (MockClient):
    - `swapPiece` hits `PATCH /api/designs/d1/furniture/2/swap` with body `{"alternative":1}` and parses the design.
    - `setRender` hits `PATCH /api/designs/d1/render`.
    - `startGeneration(rerender: true)` sends `rerender: true`.
    - `swapInRender` sends `image` and the ikea `refs` and returns decoded bytes.
    - `FurnitureProduct` round-trips its alternatives through JSON.
- [ ] **Step 2:** Run the two test files. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test` and `flutter analyze`. Expected: all pass, no issues.
- [ ] **Step 5:** Commit: `Save piece alternatives and add swap and re-render services`

### Task 4: Swap flow in the provider and the Swap sheet
**Files:**
- `lib/providers/design_flow_provider.dart`
- `lib/widgets/product_card.dart` (optional `VoidCallback? onSwap`, which shows a `Swap` button)
- `lib/widgets/swap_sheet.dart` (create)
- `lib/screens/report_screen.dart` (Shop tab passes `onSwap`)
- Tests: `test/swap_flow_test.dart` (create)

**Interfaces:**
- `enum SwapResult { swapped, rerendered, renderFailed, quotaExceeded, failed }`
- `DesignFlowProvider.swapPiece(DesignReport report, int index, int alternative, {bool rerender = false}) → Future<SwapResult>`:
  1. If `rerender`, first call `billing.startGeneration(rerender: true)`.
     - On `QuotaExceeded`: set `billingState` and return `quotaExceeded`, with no swap.
     - Otherwise set `auth.generationId`.
  2. `storage.swapPiece`. On an exception return `failed`, and clear `generationId` in `finally`.
  3. Replace the design in `history` and in `this.report` (when the id matches) with the returned design, then `notifyListeners`.
  4. If `rerender`:
     - Download `report.generatedImageUrl` with `http.get`. Then call `imageGen.swapInRender(oldPiece: the piece before the swap, newPiece: the alternative)`.
     - With bytes: `storage.uploadImage` → `storage.setRender` → replace the design again, and return `rerendered`.
     - With no render URL, a failed download, or null bytes: return `renderFailed`.
  5. In `finally`, set `auth.generationId = null` and call `unawaited(refreshBilling())` when `rerender`.
- `showSwapSheet(BuildContext, {required DesignReport report, required int index})` in swap_sheet.dart:
  - Lists `piece.alternatives`, each with its photo, name, price and the price difference against the current piece (`+RM350` or `−RM50` with `formatRm`, and nothing if either price is missing).
  - Tapping one shows the two actions from Global Constraints.
  - While working it shows a progress row: `Re-rendering… about 40 seconds` for a re-render, or a spinner for a plain swap.
  - On a result it closes and shows the matching snackbar. For `quotaExceeded` it opens the existing paywall (`showPaywallSheet` or whatever paywall_sheet.dart exposes). For `failed` it shows `Could not swap. Try again.`
- Report Shop tab: `ProductCard(product: p, onSwap: r.id != null && p.alternatives.isNotEmpty ? () => showSwapSheet(context, report: r, index: i) : null)`.

- [ ] **Step 1:** Write failing tests (provider with fake services, plus one widget test):
  - `swap only replaces the piece in history and report, no ticket`
  - `re-render: ticket, swap, render, upload, setRender; result rerendered`
  - `re-render with no designs left returns quotaExceeded and does not swap`
  - `re-render failure keeps the swap and returns renderFailed`
  - Widget: `Swap shows only for a saved design with alternatives`, plus tapping Swap opens the sheet that lists the alternatives.
- [ ] **Step 2:** Run `flutter test test/swap_flow_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `flutter test` and `flutter analyze`. Expected: all pass, no issues.
- [ ] **Step 5:** Commit: `Add the Swap sheet with optional re-render`
