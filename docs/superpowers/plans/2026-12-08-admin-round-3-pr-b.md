# Admin round 3 · PR B Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a fuller design detail panel (2A), an IKEA cache page (3B), and a sign-up → Pro funnel card on the Overview (4C).

**Architecture:**
- Backend: three IKEA cache routes and one funnel route in `backend/routes/admin.js`. The funnel's counting is a pure function in `backend/utils/admin.js`, so it can be tested without Mongo.
- Flutter admin: one new screen (`ikea_cache_screen.dart`) and one new self-loading card (`funnel_card.dart`) placed on the Overview.
- The Designs side panel grows in place, reusing the app's `lib/utils/price_format.dart`.

**Tech Stack:** Node/Express + Mongoose (`node --test`, models stubbed); Flutter web admin (`flutter test`, `MockClient`).

**Spec:** `docs/superpowers/specs/2026-12-08-admin-round-3-design.md` (section PR B)

## Global Constraints

- Admin console and backend only; the user app doesn't change.
- Room photos stay owner-only. Add no admin image route. The panel only says "Room photo: saved, only the owner can see it".
- No AI tokens and no production writes in tests.
- Fixed copy:
  - "IKEA cache"
  - "Saved searches"
  - "Clear all"
  - "No saved searches. Each IKEA search is saved here for 24 hours."
  - "No IKEA results; the app shows a search link instead."
  - "The next search for each word calls IKEA again and uses 1 of the N searches left this month."
  - "Sign-up → Pro"
  - "+ N more got Pro as a gift from an admin (not counted)"
  - "Sign-up → Pro %, last 6 months"
- Bought Pro: `status: 'paid'` and `source` in `fpx`, `direct_debit`. Gifted: a paid `source: 'admin'` payment, and not bought.
- A user's design count is `max(Design rows, Generation rows with status 'counted' and kind ≠ 'rerender')`.
- Admin accounts are left out of the funnel.
- Branch `admin-round-3b` (exists, holds the spec commit); one PR.

## Review Focus

- **A search word with spaces** ("coffee table") must clear when sent as an encoded path. → Task 1 test plus Task 3 (`Uri.encodeComponent`).
- **A cache row past 24 h** that Mongo's TTL sweep hasn't removed yet shows "expiring", never a negative time. → Task 3 test.
- **A sign-up at 11:30 PM KL on 31 Oct** (15:30 UTC) belongs to October, not November. → Task 2 test.
- **The trend across a year end:** the 6 months up to `2026-02` are `2025-09` … `2026-02`. → Task 2 test.
- **Furniture with unparseable prices** ("See price") or no budget: the heading shows only what parses, and no bar without a budget. A partial size such as length only shows `4.2 m`. → Task 5 test.

---

### Task 1: IKEA cache routes (backend)

**Files:**
- Modify: `backend/routes/admin.js` (new section after `/usage`; `IkeaCache` is already required)
- Modify: `lib/admin/screens/activity_screen.dart` (`auditActions` map), so `test/admin/audit_actions_test.dart` keeps passing
- Test: `backend/test/admin.test.js`

**Interfaces:**
- Produces:
  - `GET /api/admin/ikea-cache` → `{ items: [{ keyword, products, productCount, cachedAt, expiresAt }] }`, newest `cachedAt` first. `expiresAt` = `cachedAt` + 24 h, as an ISO string.
  - `DELETE /api/admin/ikea-cache/:keyword` → `{ ok: true }`, or 404 `{ error: 'Saved search not found' }`.
  - `DELETE /api/admin/ikea-cache` → `{ ok: true, cleared: n }`.

- [ ] **Step 1: Write failing tests.** Stub `IkeaCache.find` (chain `sort → lean`), `IkeaCache.deleteOne` and `IkeaCache.deleteMany`.
  - `ikea cache lists rows with product count and expiry`: a row `{keyword:'sofa', products:[{name:'A'},{name:'B'}], cachedAt: new Date('2026-12-08T06:00:00Z')}`. Expect `productCount` 2 and `expiresAt` `'2026-12-09T06:00:00.000Z'`. Assert the sort argument was `{ cachedAt: -1 }`.
  - `ikea cache clears one word by its encoded path and audits it`: `DELETE /api/admin/ikea-cache/coffee%20table`. Expect `deleteOne` called with `{ keyword: 'coffee table' }`, and an audit with action `ikea.clear` and summary containing `coffee table`. When `deletedCount` is 0, expect 404.
  - `ikea cache clear all audits the count`: `deleteMany` resolves `{ deletedCount: 3 }`. Expect `{ ok: true, cleared: 3 }` and the audit action `ikea.clear_all`.
- [ ] **Step 2: Run** `cd backend && node --test test/admin.test.js`. Expected: the 3 new tests FAIL with 404.
- [ ] **Step 3: Implement** the three routes. The audits are `audit(req, 'ikea.clear', 'ikea', keyword, \`Cleared saved IKEA search "${keyword}"\`)` and `audit(req, 'ikea.clear_all', 'ikea', 'all', \`Cleared ${n} saved IKEA searches\`)`.
- [ ] **Step 4: Add labels** `'ikea.clear': 'Cleared a saved IKEA search'` and `'ikea.clear_all': 'Cleared all saved IKEA searches'` to `auditActions`.
- [ ] **Step 5: Run** `node --test test/admin.test.js` (all PASS) and `flutter test test/admin/audit_actions_test.dart` (PASS).
- [ ] **Step 6: Commit** `Admin: IKEA cache list and clear routes`.

### Task 2: Funnel (backend)

**Files:**
- Modify: `backend/utils/admin.js` (add and export `lastMonths`, `buildFunnel`)
- Modify: `backend/routes/admin.js` (`GET /funnel`; require `Generation` and `Payment` if not already)
- Test: `backend/test/admin-utils.test.js`, `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `klMonth(date)` and `monthRange(month)` from `utils/admin.js`.
- Produces:
  - `lastMonths(month: 'YYYY-MM', n: number) → string[]`, oldest first, ending at `month`.
  - `buildFunnel({ month, users, designCounts, genCounts, payments })` → `{ month, steps: { signedUp, firstDesign, secondDesign, pro }, gifted, trend: [{ month, signedUp, pro }] }`. Its inputs:
    - `users`: `[{ _id, createdAt }]`
    - `designCounts` / `genCounts`: `[{ _id: userId, n }]`
    - `payments`: `[{ userId, source }]`, paid only
  - `steps` and `gifted` cover the users whose `klMonth(createdAt) === month`.
  - The trend has 6 entries, from `lastMonths(month, 6)`.
  - Route: `GET /api/admin/funnel?month=YYYY-MM`. The month defaults to this KL month; a bad month returns 400 `{ error: 'month must be YYYY-MM' }`.

- [ ] **Step 1: Write failing unit tests** in `admin-utils.test.js`:
  - `lastMonths crosses a year end`: `lastMonths('2026-02', 6)` deepEquals `['2025-09','2025-10','2025-11','2025-12','2026-01','2026-02']`.
  - `buildFunnel counts steps, the larger design source, paid vs gift`. Users, all created in 2026-11:
    - u1: Design n 1, Generation n 2 → counts as 2 designs; pays fpx
    - u2: Design n 1, no generations
    - u3: no designs; has an admin payment
    - u4: no designs and no payments

    Also u5, created `2026-10-31T15:30:00Z` (11:30 PM KL, 31 Oct), with an fpx payment.

    Expect, for `month: '2026-11'`: steps `{ signedUp: 4, firstDesign: 2, secondDesign: 1, pro: 1 }`, `gifted` 1. Expect the trend's `2026-10` entry to be `{ month: '2026-10', signedUp: 1, pro: 1 }` and its length 6.
  - `buildFunnel does not count a gift for a user who also paid`: one user with both an `admin` and an `fpx` payment → `pro` 1, `gifted` 0.
- [ ] **Step 2: Run** `node --test test/admin-utils.test.js`. Expected: FAIL (not a function).
- [ ] **Step 3: Implement** `lastMonths` and `buildFunnel` (Maps keyed by `String(userId)`).
- [ ] **Step 4: Write a failing route test** `funnel route: 400 on a bad month; leaves out admins and reads paid payments only`. Stub:
  - `User.find` (chain `select → lean`): capture its filter.
  - `Design.aggregate` and `Generation.aggregate`: return `[]`.
  - `Payment.find` (chain `select → lean`): capture its filter.

  Assert:
  - `?month=2026-13` returns 400.
  - The `User.find` filter has `role: { $ne: 'admin' }`, and `createdAt.$gte` equals `monthRange('2026-06').start` for `?month=2026-11`.
  - The `Payment.find` filter has `status: 'paid'`.
  - The JSON has `steps`, `gifted` and a 6-entry `trend`.
- [ ] **Step 5: Implement the route.**
  - Users created from the start of `lastMonths(month, 6)[0]` to the end of `month`.
  - `Design.aggregate` grouped by `userId` over their ids.
  - `Generation.aggregate` with `{ status: 'counted', kind: { $ne: 'rerender' } }`.
  - `Payment.find({ userId: { $in: ids }, status: 'paid' }).select('userId source')`.
  - Then call `buildFunnel`.
- [ ] **Step 6: Run** `npm test` in `backend`. Expected: all PASS; use `tail` to see the summary.
- [ ] **Step 7: Commit** `Admin: sign-up to Pro funnel route`.

### Task 3: IKEA cache page (Flutter)

**Files:**
- Create: `lib/admin/screens/ikea_cache_screen.dart` (`IkeaCacheScreen({super.key, this.now})`)
- Modify: `lib/admin/widgets/admin_shell.dart`:
  - add `AdminSection.ikeaCache` after `usage`
  - label `'IKEA cache'`
  - icon `Icons.inventory_2_outlined`
  - in `_groups`, put it after `usage`
- Modify: `lib/admin_main.dart` (`_screen` switch)
- Test: `test/admin/ikea_cache_screen_test.dart`, `test/admin/admin_shell_test.dart`

**Interfaces:**
- Consumes:
  - Task 1's `GET` and `DELETE` routes.
  - `GET /api/admin/usage`'s `ikea: { used, cached, quota }` for this month.
  - `confirmDestructive`, `AdminPage`, `AdminPageHeader`, `AdminCard`, `PillButton`, `EmptyPanel`.
  - `showPrice` from `package:forgeroom/utils/price_format.dart`.
- Produces: `String expiresText(DateTime expiresAt, DateTime now)`, a top-level function, public for the test. It returns `'in 21 h'`, `'in 40 min'` under an hour, and `'expiring'` once past.

- [ ] **Step 1: Write failing tests.** The `MockClient` answers by path.
  - `ikea cache page shows tiles, rows and products`:
    - `/usage` returns `ikea {used:38, cached:61, quota:250}`.
    - `/ikea-cache` returns 2 items: `sofa` with 2 products (`price:'RM1299'`), and `rug` with 0.
    - Expect the text `38 / 250`, `61`, and `2` (saved words).
    - Tapping `sofa` shows `RM 1,299`. Tapping `rug` shows the no-results copy.
  - `ikea cache page shows the empty state`: no items → the empty copy.
  - `clearing a word asks first and sends its encoded path`: tap the Clear on `coffee table`, then confirm. Expect a request to `DELETE /api/admin/ikea-cache/coffee%20table`. The dialog body contains `uses 1 of the 212 searches left this month`.
  - `expiresText`:
    - `(now + 21 h 10 min)` → `'in 21 h'`
    - `(now + 40 min)` → `'in 40 min'`
    - `(now − 5 min)` → `'expiring'`
  - In `admin_shell_test.dart`: `the menu lists IKEA cache after API usage`.
- [ ] **Step 2: Run** `flutter test test/admin/ikea_cache_screen_test.dart test/admin/admin_shell_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement the screen** per spec 3B and the mockup:
  - three tiles
  - the "Saved searches" card with "Clear all" in its header
  - rows that open on tap to show a wrap of product tiles (picture 70 px tall, name, `showPrice`)
  - after any clear, reload both requests
- [ ] **Step 4: Wire** the section into the shell and into `admin_main.dart`.
- [ ] **Step 5: Run** the same tests. Expected: PASS.
- [ ] **Step 6: Commit** `Admin: IKEA cache page`.

### Task 4: Funnel card on the Overview (Flutter)

**Files:**
- Create: `lib/admin/widgets/funnel_card.dart` (`FunnelCard({super.key, this.now})`, `StatefulWidget`)
- Modify: `lib/admin/widgets/admin_widgets.dart`: extract the month ‹ › pill from `usage_screen.dart` into `MonthStepper({required DateTime month, required DateTime latest, required ValueChanged<DateTime> onChanged})`. It keeps the tooltips "Previous month" / "Next month" and `MMMM yyyy`, and Next is disabled at `latest`.
- Modify: `lib/admin/screens/usage_screen.dart` (use `MonthStepper`), `lib/admin/screens/overview_screen.dart` (full-width `FunnelCard(now: _now)` after the Top styles row)
- Test: `test/admin/funnel_card_test.dart`, `test/admin/system_screen_test.dart` (the usage test must still pass)

**Interfaces:**
- Consumes: Task 2's `GET /api/admin/funnel?month=`, `Sparkline(values, color:)`, `AdminCard`.

- [ ] **Step 1: Write failing tests.**
  - `funnel card shows four bars, the gift line and the trend`:
    - The response is `steps {42,31,18,3}`, `gifted 2`, and a 6-month trend where only Nov has sign-ups.
    - Expect the texts `Sign-up → Pro`, `42`, `31`, `18`, `3`, `+ 2 more got Pro as a gift from an admin (not counted)`, and `Sign-up → Pro %, last 6 months`.
    - Expect `find.byType(Sparkline)` to find one.
  - `funnel card hides the gift line at 0`.
  - `funnel card asks for the previous month`: tap "Previous month". Expect the last request's `month` query to be `2026-11` with `now` = 2026-12-08.
- [ ] **Step 2: Run** `flutter test test/admin/funnel_card_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `MonthStepper` and switch `usage_screen.dart` to it.
- [ ] **Step 4: Implement** `FunnelCard`:
  - Four vertical bars, with heights proportional to `signedUp`. The Pro bar is `ForgeColors.clay` and the rest are olive.
  - A label under each bar: Signed up, 1st design, 2nd design, Pro.
  - The gift line when `gifted > 0`.
  - The `Sparkline` of `pro / signedUp * 100` per trend month, 0 when `signedUp` is 0.
  - Then place the card on the Overview.
- [ ] **Step 5: Run** `flutter test test/admin`. Expected: all PASS. The Overview tests must stub `/funnel`, so add a branch to their `MockClient` if needed.
- [ ] **Step 6: Commit** `Admin: sign-up to Pro funnel card on the Overview`.

### Task 5: Fuller design detail panel (Flutter)

**Files:**
- Modify: `lib/admin/screens/designs_screen.dart` (`_detailPanel`)
- Test: `test/admin/designs_screen_test.dart` (new)

**Interfaces:**
- Consumes: `showPrice`, `formatEstimatedTotal`, `checkBudget`, `formatRm` from `package:forgeroom/utils/price_format.dart`; `StateChip`, `ChipTone`.
- Produces: `String? sizeText(Map? dimensions)`, top-level and public for the test. Examples:
  - `{lengthM:4.2,widthM:3.6,heightM:2.8}` → `'4.2 × 3.6 × 2.8 m'`
  - `{lengthM:4.2}` → `'4.2 m'`
  - `null` or `{}` → `null`

- [ ] **Step 1: Write failing tests.** Pump `DesignsScreen`; the list returns one row and `/designs/:id` returns the full design. Tap the row.
  - `design panel shows photo-private line, chips, rating and budget heading`. The design has:
    - `roomPhotoUrl`
    - `dimensions {4.2,3.6,2.8}`
    - `budgetRm 3000`, `isFavourite true`
    - `rating {value:'down', reasons:['Too dark'], comment:'Needs light'}`
    - furniture: `{name:'Sofa', price:'RM1,299', retailer:'IKEA', bought:true, alternatives:[]}` and `{name:'Lamp', price:'RM392', alternatives:[{},{}]}`

    Expect:
    - `Room photo: saved, only the owner can see it`
    - `4.2 × 3.6 × 2.8 m`
    - `Budget RM 3,000`
    - `Favourite`
    - a text containing `Rated down` and `Too dark`
    - `Needs light`
    - a text containing `RM 1,691` and `RM 3,000`
    - `Bought`
    - `2 alternatives`
  - `design panel hides what is missing`: no photo, no dimensions, budget, rating or favourite; furniture `[{name:'Rug', price:'See price'}]`. Expect no `Room photo` text, no `Budget`, no `Rated`, and no `LinearProgressIndicator` (or whatever bar widget is used).
  - `sizeText` cases as listed under Interfaces.
- [ ] **Step 2: Run** `flutter test test/admin/designs_screen_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** per spec 2A:
  - The chips go in a `Wrap` under the subtitle.
  - The rating chip uses `ChipTone.ok` / `ChipTone.warning` (or the nearest existing tones).
  - The furniture heading reads `Furniture · <total> of <budget>` with a thin bar when there is a budget and a parsed total, `Furniture · <total>` with only a total, and plain `Furniture` otherwise.
  - Rows get a 34 px `Image.network` thumbnail with a blank-box `errorBuilder`.
- [ ] **Step 4: Run** the same test. Expected: PASS.
- [ ] **Step 5: Commit** `Admin: fuller design detail panel`.

### Task 6: Whole-branch check

- [ ] **Step 1:** `cd backend && npm test 2>&1 | tail -8`. Expected: all pass (134 + new).
- [ ] **Step 2:** `flutter analyze` (no issues), then `flutter test` (all pass).
- [ ] **Step 3:** Fix anything that fails, then commit `PR B: test and analyze fixes` (only if there was something to fix).
