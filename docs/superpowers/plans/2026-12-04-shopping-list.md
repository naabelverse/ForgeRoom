# Shopping list (B) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One "All my shopping" screen listing every piece across a user's saved designs, with To buy / Bought tabs and a server-saved bought flag per piece.

**Architecture:** Backend gets `bought` on each furniture item plus one toggle route. The app builds the list from `DesignFlowProvider.history` (already loaded with full furniture by `GET /api/designs`) through a pure function, and toggles optimistically through the provider. Entry points are a History header button and a link on a design's Shop tab.

**Tech Stack:** Node/Express + Mongoose (`node --test`), Flutter + provider + http.

**Spec:** `docs/superpowers/specs/2026-12-04-shopping-list-design.md`

## Global Constraints

- Route: `PATCH /api/designs/:id/furniture/:index/bought`, body `{ bought: bool }`, owner only (404 otherwise), 400 for a bad index or non-boolean `bought`, returns `{ design }`.
- Schema: `furnitureItemSchema.bought: { type: Boolean, default: false }`.
- Copy: app bar "Shopping"; h1 "All my shopping"; tabs "To buy · n" / "Bought · n"; buttons "Bought" / "Undo"; footer "Left to spend"; empty states "Nothing left to buy" (+ "Start a design" button) and "Nothing bought yet"; History button "Shopping · n" (just "Shopping" at 0); Shop tab link "See all my shopping →"; failure SnackBar "Couldn't save. Try again."
- Totals use `formatEstimatedTotal` from `lib/utils/price_format.dart`; "+" suffix when any counted piece has `price == null` (same rule as `lib/services/design_pdf.dart`).
- Only designs with a server `id` and ≥1 piece appear. Bottom nav unchanged. No plan gating.
- Styling: linen & clay (`ForgeColors`, `ForgeSpace`, `ForgeButton`), as the rest of the app.

## Review Focus

- A non-ObjectId `:id` must give 404, not 500 (`server.js` maps CastError → 404; Task 1's test pins it).
- `:index` of `-1`, `1.5`, `abc` or ≥ length must give 400 and save nothing (Task 1).
- A failed toggle (offline, or 404 because the design was deleted on another device) must revert the row and show the SnackBar, not leave a fake "bought" (Tasks 2 and 3).
- Pieces whose price is null or unparseable ("Search on IKEA") are left out of sums; with no parseable unbought price the footer is hidden and a card drops its "· RM… to go" part (Task 2).
- Opening the screen right after a new design (history not loaded yet) must still show that design: the screen calls `loadHistory()` on open (Task 3, the GET-backed widget tests).

---

### Task 1: Backend bought flag and toggle route

**Files:**
- Modify: `backend/models/Design.js` (furnitureItemSchema)
- Modify: `backend/routes/designs.js` (new route after `/:id/favourite`)
- Test: `backend/test/api.test.js`

**Interfaces:**
- Produces: `PATCH /api/designs/:id/furniture/:index/bought` → `200 { design }` with `design.furniture[index].bought` set; `400 { error }`; `404 { error }`.

- [ ] **Step 1: Write the failing test** in `backend/test/api.test.js` (stub `Design.findOne`, restore in `finally`, like the `PATCH /api/auth/me` test does with `User.findById`):

```js
test('PATCH /api/designs/:id/furniture/:index/bought validates, checks the owner and saves', async () => {
  const Design = require('../models/Design');
  const realFindOne = Design.findOne;
  const ID = '64b0000000000000000000d1';
  let saves = 0;
  let lastQuery;
  Design.findOne = async (q) => {
    lastQuery = q;
    if (q._id === 'not-an-id') throw Object.assign(new Error('cast'), { name: 'CastError' });
    if (q._id !== ID || q.userId !== USER_ID) return null;
    const d = new Design({ _id: ID, userId: USER_ID, furniture: [{ name: 'Sofa' }, { name: 'Rug' }] });
    d.save = async () => { saves++; return d; };
    return d;
  };
  const patch = (id, index, body) =>
    fetch(`${base}/api/designs/${id}/furniture/${index}/bought`, {
      method: 'PATCH', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body),
    });
  try {
    for (const bad of ['-1', '1.5', 'abc', '2']) assert.equal((await patch(ID, bad, { bought: true })).status, 400, bad);
    assert.equal((await patch(ID, 0, { bought: 'yes' })).status, 400);
    assert.equal((await patch(ID, 0, {})).status, 400);
    assert.equal(saves, 0);
    assert.equal((await patch('64b0000000000000000000ff', 0, { bought: true })).status, 404);
    assert.equal((await patch('not-an-id', 0, { bought: true })).status, 404);
    assert.equal(lastQuery.userId, USER_ID); // owner scoped
    const res = await patch(ID, 1, { bought: true });
    assert.equal(res.status, 200);
    const { design } = await res.json();
    assert.equal(design.furniture[1].bought, true);
    assert.equal(design.furniture[0].bought, false);
    assert.equal(saves, 1);
  } finally {
    Design.findOne = realFindOne;
  }
});
```

- [ ] **Step 2: Run** `cd backend && npm test` — Expected: the new test FAILS (404s: route missing).

- [ ] **Step 3: Implement.** Add `bought: { type: Boolean, default: false }` to `furnitureItemSchema`. Route order: `typeof req.body.bought !== 'boolean'` → 400; `:index` not matching `/^\d+$/` → 400; `Design.findOne({ _id: req.params.id, userId: req.userId })` null → 404 `Design not found`; `index >= design.furniture.length` → 400; set, `await design.save()`, `res.json({ design: design.toObject() })`; errors → `next(err)`.

- [ ] **Step 4: Run** `cd backend && npm test` — Expected: all PASS.

- [ ] **Step 5: Commit** `git add backend/models/Design.js backend/routes/designs.js backend/test/api.test.js && git commit -m "Save a bought flag per design piece"`

---

### Task 2: App data — model, service, provider, list builder

**Files:**
- Modify: `lib/models/furniture_product.dart`, `lib/models/design_report.dart` (copyWith), `lib/services/storage_service.dart`, `lib/providers/design_flow_provider.dart`
- Create: `lib/utils/shopping_list.dart`
- Test: `test/shopping_list_test.dart`

**Interfaces:**
- Consumes: Task 1's route.
- Produces:
  - `FurnitureProduct.bought` (`bool`, default `false`; `fromJson` reads `json['bought'] == true`; `toJson` writes `'bought'`) and `FurnitureProduct copyWith({bool? bought})`.
  - `DesignReport.copyWith(..., List<FurnitureProduct>? furniture)` (new optional parameter, others unchanged).
  - `Future<void> StorageService.setBought(String designId, int index, bool bought)` — `PATCH /api/designs/$designId/furniture/$index/bought` with `_auth.authHeaders()` and `jsonEncode({'bought': bought})`; throws `_err(res)` on non-200.
  - `Future<bool> DesignFlowProvider.setBought(DesignReport report, int index, bool bought)` — mirrors `toggleFavourite`: no-op `false` when `report.id == null`; optimistic update of `history` (and of the provider's current report field if it has the same id), `notifyListeners()`; on error restore previous, set `error`, notify, return `false`; `true` on success.
  - In `lib/utils/shopping_list.dart`:
    ```dart
    class ShoppingPiece { final DesignReport design; final int index; FurnitureProduct get product => design.furniture[index]; }
    class ShoppingGroup { final DesignReport design; final List<ShoppingPiece> pieces; final int boughtCount; final int total; final String? toGo; }
    class ShoppingList { final List<ShoppingGroup> toBuy; final List<ShoppingGroup> bought; final int toBuyCount; final int boughtCount; final String? leftToSpend; }
    ShoppingList buildShoppingList(List<DesignReport> designs);
    ```
    `toBuy` groups hold only unbought pieces, `bought` groups only bought ones; a group with no pieces for that tab is omitted; designs with `id == null` or no furniture skipped; order follows `designs`. `boughtCount`/`total` count the whole design. `toGo` = `formatEstimatedTotal` of that design's unbought prices + "+" if any unbought price is null; null when nothing parses. `leftToSpend` = same over all unbought pieces.

- [ ] **Step 1: Write failing tests** in `test/shopping_list_test.dart` (helper `d(String? id, List<(String, String?, bool)> pieces)` builds a `DesignReport` with title `'Design $id'`):

```dart
test('splits pieces into to buy and bought per design, skipping unsaved and empty designs', () {
  final l = buildShoppingList([
    d('a', [('Sofa', 'RM 499', false), ('Rug', 'RM 149', true)]),
    d(null, [('X', 'RM 1', false)]),
    d('b', []),
    d('c', [('Shelf', 'RM 199', true)]),
  ]);
  expect(l.toBuyCount, 1);
  expect(l.boughtCount, 2);
  expect(l.toBuy.map((g) => g.design.id), ['a']);
  expect(l.bought.map((g) => g.design.id), ['a', 'c']);
  expect(l.toBuy.single.pieces.single.index, 0);
  expect(l.bought.first.pieces.single.index, 1);
  expect(l.toBuy.single.boughtCount, 1);
  expect(l.toBuy.single.total, 2);
  expect(l.toBuy.single.toGo, 'RM 499');
  expect(l.leftToSpend, 'RM 499');
});

test('an unpriced unbought piece adds "+"; nothing parseable gives null', () {
  expect(buildShoppingList([d('a', [('Sofa', 'RM 499', false), ('Lamp', null, false)])]).leftToSpend, 'RM 499+');
  final none = buildShoppingList([d('a', [('Lamp', null, false), ('Rug', 'Search on IKEA', false)])]);
  expect(none.leftToSpend, isNull);
  expect(none.toBuy.single.toGo, isNull);
});

test('FurnitureProduct bought round-trips through JSON and defaults to false', () {
  expect(FurnitureProduct.fromJson({'name': 'Sofa', 'retailer': 'IKEA'}).bought, isFalse);
  final p = FurnitureProduct.fromJson({'name': 'Sofa', 'retailer': 'IKEA', 'bought': true});
  expect(p.bought, isTrue);
  expect(p.toJson()['bought'], isTrue);
});

test('setBought reverts and returns false when the server fails', () async {
  // provider with history = [d('a', [('Sofa', 'RM 499', false)])]
  // inside http.runWithClient(..., () => MockClient((_) async => http.Response('{"error":"Design not found"}', 404))):
  expect(await provider.setBought(provider.history.first, 0, true), isFalse);
  expect(provider.history.first.furniture.first.bought, isFalse);
});

test('setBought keeps the change when the server answers 200', () async {
  // same, MockClient answers 200 with {"design": <design a with bought true>}
  expect(await provider.setBought(provider.history.first, 0, true), isTrue);
  expect(provider.history.first.furniture.first.bought, isTrue);
});
```

Build `DesignFlowProvider` as `test/profile_plan_test.dart` does (`dotenv.testLoad`, `SharedPreferences.setMockInitialValues`, `AuthNotifier`), then assign `history` directly.

- [ ] **Step 2: Run** `flutter test test/shopping_list_test.dart` — Expected: FAIL (names undefined).

- [ ] **Step 3: Implement** the Produces list.

- [ ] **Step 4: Run** `flutter test` and `flutter analyze` — Expected: all PASS, no issues.

- [ ] **Step 5: Commit** `git add lib/models lib/services/storage_service.dart lib/providers/design_flow_provider.dart lib/utils/shopping_list.dart test/shopping_list_test.dart && git commit -m "Build a shopping list across designs and save bought pieces"`

---

### Task 3: Shopping screen and entry points

**Files:**
- Create: `lib/screens/shopping_list_screen.dart`
- Modify: `lib/screens/history_screen.dart` (`EditorialPageHeader.trailing`), `lib/screens/report_screen.dart` (Shop tab, after the piece list)
- Test: `test/shopping_list_screen_test.dart`, `test/report_screen_test.dart`

**Interfaces:**
- Consumes: `buildShoppingList`, `DesignFlowProvider.setBought`, `.loadHistory()`, `.history`.
- Produces: `class ShoppingListScreen extends StatefulWidget { const ShoppingListScreen({super.key}); }`, pushed with `MaterialPageRoute`.

Layout follows mockup artboard ListB on https://claude.ai/artifact/2kQ7jCvy7sW2Wjhnm9YdEV: app bar "Shopping" with back; serif h1 "All my shopping"; two-segment tab control (real buttons, selected one filled); one card per group — 44px render thumbnail from `generatedImageUrl` (`CachedNetworkImage`, plain tile when null), title, subtitle `'${g.boughtCount} of ${g.total} bought · ${g.toGo} to go'` (drop `' · … to go'` when `toGo` is null; `'All bought'` when `boughtCount == total`); piece rows: 40px product image, name, price or "Search on IKEA", button "Bought" (To buy) / "Undo" (Bought) calling `setBought(piece.design, piece.index, !piece.product.bought)`; on `false` show SnackBar "Couldn't save. Try again."; footer "Left to spend" + `leftToSpend`, hidden when null (To buy tab only). Empty To buy: "Nothing left to buy" + ForgeButton "Start a design" (`Navigator.popUntil(context, (r) => r.isFirst)`). Empty Bought: "Nothing bought yet". `initState` calls `loadHistory()` in a post-frame callback (as `HistoryScreen` does), spinner until done.

History: `EditorialPageHeader(title: 'History', trailing: ForgeButton(label: n > 0 ? 'Shopping · $n' : 'Shopping', icon: Icons.shopping_bag_outlined, style: ForgeButtonStyle.outline, expand: false, onPressed: push))` with `n = buildShoppingList(history).toBuyCount`.

Report Shop tab: when `r.furniture.isNotEmpty`, append ghost `ForgeButton(label: 'See all my shopping →', expand: false)` pushing `ShoppingListScreen`.

- [ ] **Step 1: Write failing widget tests** in `test/shopping_list_screen_test.dart` — providers as in `test/profile_plan_test.dart`; `http.runWithClient` + `MockClient` serving `GET /api/designs` with design a ("Living room": Sofa RM 499 unbought, Rug RM 149 bought) and b ("Office": Shelf RM 199 unbought), and `PATCH …/bought` per test:
  - `'shows counts, groups and Left to spend'` — expects `To buy · 2`, `Bought · 1`, `Living room`, `Office`, `1 of 2 bought · RM 499 to go`, `Left to spend`, `RM 698`.
  - `'Bought moves a piece to the Bought tab'` — PATCH 200; tap the Sofa row's "Bought"; expect `To buy · 1`, `Bought · 2`.
  - `'a failed save reverts and shows a SnackBar'` — PATCH 500; tap "Bought"; pump; expect `To buy · 2` and `Couldn't save. Try again.`.
  - `'empty list shows Nothing left to buy'` — GET `{"designs": []}`; expect `Nothing left to buy`, `Start a design`.
  - `'tabs and buttons are real controls for screen readers'` — `ensureSemantics`; `To buy · 2`, `Bought · 1` and a "Bought" button have tap actions (pattern in `test/pdf_preview_screen_test.dart`).
  - In `test/report_screen_test.dart`: `'Shop tab links to all my shopping'` — expects `See all my shopping →` for a report with furniture.

- [ ] **Step 2: Run** `flutter test test/shopping_list_screen_test.dart test/report_screen_test.dart` — Expected: FAIL (screen undefined).

- [ ] **Step 3: Implement** the screen and both entry points.

- [ ] **Step 4: Run** `flutter test` and `flutter analyze` — Expected: all PASS, no issues.

- [ ] **Step 5: Commit** `git add lib/screens test && git commit -m "Add the All my shopping screen with History and Shop tab entry points"`

---

### Task 4 (controller): real check

- [ ] Browser check with a temp no-backend harness (`lib/_preview_shopping.dart`, `WidgetsFlutterBinding.ensureInitialized()` first, MockClient serving the Task 3 designs): screenshot both tabs and History at 390×844, toggle a piece, confirm counts and total; delete the harness after.
- [ ] After deploy (backend first, then web): free live check of the route with an `@example.com` test user (register, POST a design with 2 pieces, PATCH bought, GET shows it, self-delete the account).
