# Shopping list (B) — short design

**Intent.** One list of every piece across all of a user's designs, so they can track what they still have to buy and what they've already bought. Picked from the mockup canvas as "Shopping list B" (To buy / Bought tabs).

**Goals**
- Screen "All my shopping": tabs **To buy · n** and **Bought · n**.
- One card per design (with ≥1 piece in that tab): render thumbnail, title, "x of n bought · RM… to go".
- Each piece: image, name, price; To buy tab has a **Bought** button, Bought tab has **Undo**.
- Footer **Left to spend**: sum of unbought prices; "+" suffix when any unbought piece has no price (same rule as the PDF total).
- "Bought" is saved on the server, so web and phone agree.

**Non-goals:** adding your own items, quantities, real spent amounts, sharing the list, a bottom-nav tab.

**Approaches**
- A. `bought` flag on each furniture item inside the design + one toggle endpoint; list built from the designs the app already loads. **Picked**: smallest, nothing to keep in sync.
- B. Separate shopping collection: duplicates design data, needs cleanup on delete, 2–3 endpoints.
- C. Local only (SharedPreferences): no sync between devices, lost on browser clear.

**Decided**
- Backend: `furnitureItemSchema.bought: { type: Boolean, default: false }`; `PATCH /api/designs/:id/furniture/:index/bought` with body `{ bought: bool }`, owner only (404 otherwise), 400 for a bad index; returns `{ design }`. Pieces are identified by index (pieces never reorder; Edit A's swap will reset that slot to not bought, which is correct).
- Entry points: History screen header button "Shopping · n" (n = pieces left to buy; no count at 0), and a "See all my shopping →" link under the piece list on a design's Shop tab.
- Bottom nav stays at 5 tabs.

**My calls (builder may adjust)**
- Toggle is optimistic; on failure it reverts and shows a SnackBar.
- Only saved designs (with a server id) appear; designs with no pieces are skipped.
- Empty To buy tab: "Nothing left to buy" + a "Start a design" button; empty Bought tab: "Nothing bought yet".
- Uses existing price parsing (`formatEstimatedTotal` in `lib/utils/price_format.dart`) and the linen & clay styling from the mockup.
- No plan gating (Free and Pro both get it).

**Left to the builder:** where the screen reads designs from (reuse whatever History uses), widget structure, tests (backend route test + list-building unit test + a widget test of the tabs).
